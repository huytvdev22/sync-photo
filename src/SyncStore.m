#import "SyncStore.h"

NSNotificationName const SyncStoreDidChangeNotification = @"SyncStoreDidChangeNotification";

static NSString * const kRecordingPrefix = @"rec:";
static NSString * const kDefaultFaceTimePresetID = @"preset-facetime";

@implementation SyncRecorderPreset

- (instancetype)init {
    self = [super init];
    if (self) {
        _presetID = [[NSUUID UUID] UUIDString];
        _name = @"";
        _appName = @"";
        _titleKeyword = @"";
        _requireMultipleWindows = NO;
        _autoSuggestEnabled = YES;
    }
    return self;
}

+ (instancetype)defaultFaceTimePreset {
    SyncRecorderPreset *p = [[SyncRecorderPreset alloc] init];
    p.presetID = kDefaultFaceTimePresetID;
    p.name = @"FaceTime";
    p.bundleIdentifier = @"com.apple.FaceTime";
    p.appName = @"FaceTime";
    p.titleKeyword = @"";
    p.requireMultipleWindows = YES;
    p.autoSuggestEnabled = YES;
    return p;
}

+ (nullable instancetype)fromDictionary:(NSDictionary *)dict {
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    id nameObj = dict[@"name"];
    if (![nameObj isKindOfClass:[NSString class]]) return nil;
    NSString *name = [(NSString *)nameObj stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (name.length == 0) return nil;

    SyncRecorderPreset *p = [[SyncRecorderPreset alloc] init];
    id idObj = dict[@"presetID"];
    if ([idObj isKindOfClass:[NSString class]] && ((NSString *)idObj).length > 0) {
        p.presetID = idObj;
    }
    p.name = name;

    id bundleObj = dict[@"bundleIdentifier"];
    if ([bundleObj isKindOfClass:[NSString class]] && ((NSString *)bundleObj).length > 0) {
        p.bundleIdentifier = [(NSString *)bundleObj stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }

    id appNameObj = dict[@"appName"];
    if ([appNameObj isKindOfClass:[NSString class]]) {
        p.appName = [(NSString *)appNameObj stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    if (p.appName.length == 0 && p.bundleIdentifier.length == 0) {
        return nil;
    }

    id kwObj = dict[@"titleKeyword"];
    if ([kwObj isKindOfClass:[NSString class]]) {
        p.titleKeyword = [(NSString *)kwObj stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }

    id multiObj = dict[@"requireMultipleWindows"];
    if ([multiObj isKindOfClass:[NSNumber class]]) {
        p.requireMultipleWindows = ((NSNumber *)multiObj).boolValue;
    }

    id suggestObj = dict[@"autoSuggestEnabled"];
    if ([suggestObj isKindOfClass:[NSNumber class]]) {
        p.autoSuggestEnabled = ((NSNumber *)suggestObj).boolValue;
    }

    return p;
}

- (NSDictionary *)toDictionary {
    return @{
        @"presetID": self.presetID ?: [[NSUUID UUID] UUIDString],
        @"name": self.name ?: @"",
        @"bundleIdentifier": self.bundleIdentifier ?: @"",
        @"appName": self.appName ?: @"",
        @"titleKeyword": self.titleKeyword ?: @"",
        @"requireMultipleWindows": @(self.requireMultipleWindows),
        @"autoSuggestEnabled": @(self.autoSuggestEnabled),
    };
}

- (id)copyWithZone:(NSZone *)zone {
    SyncRecorderPreset *copy = [[[self class] allocWithZone:zone] init];
    copy.presetID = self.presetID;
    copy.name = self.name;
    copy.bundleIdentifier = self.bundleIdentifier;
    copy.appName = self.appName;
    copy.titleKeyword = self.titleKeyword;
    copy.requireMultipleWindows = self.requireMultipleWindows;
    copy.autoSuggestEnabled = self.autoSuggestEnabled;
    return copy;
}

- (BOOL)matchesBundleID:(nullable NSString *)bundleID
                appName:(nullable NSString *)appName
                  title:(nullable NSString *)title {
    BOOL appMatches = NO;
    if (self.bundleIdentifier.length > 0 && bundleID.length > 0) {
        appMatches = ([self.bundleIdentifier caseInsensitiveCompare:bundleID] == NSOrderedSame);
    } else if (self.appName.length > 0 && appName.length > 0) {
        NSStringCompareOptions opts = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
        appMatches = ([appName rangeOfString:self.appName options:opts].location != NSNotFound);
    }
    if (!appMatches) return NO;

    NSString *kw = [self.titleKeyword stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    if (kw.length == 0) return YES;
    if (title.length == 0) return NO;

    NSStringCompareOptions opts = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
    return ([title rangeOfString:kw options:opts].location != NSNotFound);
}

@end

@interface SyncStore ()
@property (nonatomic, strong) NSMutableSet<NSString *> *mutableSyncedIDs;
@property (nonatomic, strong) NSMutableSet<NSString *> *mutableSkippedIDs;
@property (nonatomic, strong) NSURL *appSupportDirURL;
@property (nonatomic, strong) NSURL *stateFileURL;
@property (nonatomic, assign) BOOL didFinishInit;
@end

@implementation SyncStore

+ (instancetype)sharedStore {
    static SyncStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SyncStore alloc] initPrivate];
    });
    return instance;
}

+ (BOOL)isRecordingItemID:(NSString *)itemID {
    return [itemID hasPrefix:kRecordingPrefix];
}

+ (NSString *)recordingItemIDForFilename:(NSString *)filename {
    return [kRecordingPrefix stringByAppendingString:(filename ?: @"")];
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _mutableSyncedIDs = [NSMutableSet set];
        _mutableSkippedIDs = [NSMutableSet set];
        _pendingConfirmationAssetIDs = @[];
        _excludeScreenshots = YES;
        _includeVideos = YES;
        _showSkippedAssets = NO;
        _appThemeMode = 0;
        _recEnableMic = YES;
        _recAutoDucking = NO;
        _recResolution1080p = NO;
        _recFrameMode = 0;
        _recSysVolume = 1.0f;
        _recMicVolume = 1.0f;
        _recAutoStopOnWindowClose = YES;
        _recAutoStopOnSilence = NO;
        _recSilenceTimeoutSeconds = 20;
        _recPresets = @[[SyncRecorderPreset defaultFaceTimePreset]];
        _syncSinceDate = [NSDate date];
        _appSupportDirURL = [self resolveAppSupportDirURL];
        _stateFileURL = [_appSupportDirURL URLByAppendingPathComponent:@"state.json"];
        [self load];
        _didFinishInit = YES;
    }
    return self;
}

- (NSURL *)appSupportDirectoryURL {
    return self.appSupportDirURL;
}

- (NSURL *)stateFileURL {
    return _stateFileURL;
}

- (NSURL *)resolveAppSupportDirURL {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSURL *> *urls = [fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask];
    NSURL *appSupport = urls.firstObject ?: [NSURL fileURLWithPath:NSTemporaryDirectory()];
    NSURL *dirURL = [appSupport URLByAppendingPathComponent:@"SyncPhoto" isDirectory:YES];
    [fm createDirectoryAtURL:dirURL withIntermediateDirectories:YES attributes:nil error:nil];
    return dirURL;
}

- (NSURL *)recordingsDirectoryURL {
    NSURL *recDir = [self.appSupportDirURL URLByAppendingPathComponent:@"Recordings" isDirectory:YES];
    [[NSFileManager defaultManager] createDirectoryAtURL:recDir withIntermediateDirectories:YES attributes:nil error:nil];
    return recDir;
}

- (nullable NSURL *)recordingFileURLForItemID:(NSString *)itemID {
    if (![SyncStore isRecordingItemID:itemID]) return nil;
    NSString *filename = [itemID substringFromIndex:kRecordingPrefix.length];
    if (filename.length == 0) return nil;
    return [[self recordingsDirectoryURL] URLByAppendingPathComponent:filename];
}

- (void)deleteRecordingFilesForItemIDs:(NSArray<NSString *> *)itemIDs {
    if (itemIDs.count == 0) return;
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *itemID in itemIDs) {
        NSURL *url = [self recordingFileURLForItemID:itemID];
        if (url) {
            [fm removeItemAtURL:url error:nil];
        }
        [self.mutableSyncedIDs removeObject:itemID];
        [self.mutableSkippedIDs removeObject:itemID];
    }
    if (self.pendingConfirmationAssetIDs.count > 0) {
        NSSet *removed = [NSSet setWithArray:itemIDs];
        NSMutableArray *remaining = [NSMutableArray array];
        for (NSString *aid in self.pendingConfirmationAssetIDs) {
            if (![removed containsObject:aid]) {
                [remaining addObject:aid];
            }
        }
        self.pendingConfirmationAssetIDs = remaining;
    }
    [self save];
}

- (NSSet<NSString *> *)syncedAssetIDs {
    return [self.mutableSyncedIDs copy];
}

- (NSSet<NSString *> *)skippedAssetIDs {
    return [self.mutableSkippedIDs copy];
}

- (BOOL)isAssetSynced:(NSString *)localIdentifier {
    if (localIdentifier.length == 0) return NO;
    return [self.mutableSyncedIDs containsObject:localIdentifier];
}

- (BOOL)isAssetSkipped:(NSString *)localIdentifier {
    if (localIdentifier.length == 0) return NO;
    return [self.mutableSkippedIDs containsObject:localIdentifier];
}

- (void)markAssetsAsSynced:(NSArray<NSString *> *)localIdentifiers {
    if (localIdentifiers.count == 0) return;
    [self.mutableSyncedIDs addObjectsFromArray:localIdentifiers];
    for (NSString *aid in localIdentifiers) {
        [self.mutableSkippedIDs removeObject:aid];
    }

    if (self.pendingConfirmationAssetIDs.count > 0) {
        NSSet *doneSet = [NSSet setWithArray:localIdentifiers];
        NSMutableArray *remaining = [NSMutableArray array];
        for (NSString *aid in self.pendingConfirmationAssetIDs) {
            if (![doneSet containsObject:aid]) {
                [remaining addObject:aid];
            }
        }
        self.pendingConfirmationAssetIDs = remaining;
    }
    [self save];
}

- (void)markAssetsAsSkipped:(NSArray<NSString *> *)localIdentifiers {
    if (localIdentifiers.count == 0) return;
    for (NSString *aid in localIdentifiers) {
        if (![self.mutableSyncedIDs containsObject:aid]) {
            [self.mutableSkippedIDs addObject:aid];
        }
    }
    [self save];
}

- (void)restoreSkippedAssets:(NSArray<NSString *> *)localIdentifiers {
    if (localIdentifiers.count == 0) return;
    for (NSString *aid in localIdentifiers) {
        [self.mutableSkippedIDs removeObject:aid];
    }
    [self save];
}

- (void)resetSyncSinceDate:(nullable NSDate *)date clearPending:(BOOL)clearPending {
    self.syncSinceDate = date;
    if (clearPending) {
        self.pendingConfirmationAssetIDs = @[];
    }
    [self save];
}

- (void)addOrUpdateRecorderPreset:(SyncRecorderPreset *)preset {
    if (!preset || preset.name.length == 0) return;
    NSMutableArray<SyncRecorderPreset *> *next = [NSMutableArray arrayWithArray:self.recPresets ?: @[]];
    NSUInteger foundIdx = NSNotFound;
    for (NSUInteger i = 0; i < next.count; i++) {
        if ([next[i].presetID isEqualToString:preset.presetID]) {
            foundIdx = i;
            break;
        }
    }
    if (foundIdx != NSNotFound) {
        next[foundIdx] = [preset copy];
    } else {
        [next addObject:[preset copy]];
    }
    self.recPresets = next;
    [self save];
}

- (void)removeRecorderPresetWithID:(NSString *)presetID {
    if (presetID.length == 0) return;
    NSMutableArray<SyncRecorderPreset *> *next = [NSMutableArray array];
    for (SyncRecorderPreset *p in self.recPresets) {
        if (![p.presetID isEqualToString:presetID]) {
            [next addObject:p];
        }
    }
    self.recPresets = next;
    [self save];
}

- (nullable SyncRecorderPreset *)recorderPresetWithID:(NSString *)presetID {
    if (presetID.length == 0) return nil;
    for (SyncRecorderPreset *p in self.recPresets) {
        if ([p.presetID isEqualToString:presetID]) {
            return p;
        }
    }
    return nil;
}

- (void)load {
    NSData *data = [NSData dataWithContentsOfURL:self.stateFileURL];
    if (!data) {
        [self save];
        return;
    }

    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    if (err || ![obj isKindOfClass:[NSDictionary class]]) {
        return;
    }

    NSDictionary *dict = (NSDictionary *)obj;
    id ts = dict[@"syncSinceTimestamp"];
    if ([ts isKindOfClass:[NSNumber class]]) {
        self.syncSinceDate = [NSDate dateWithTimeIntervalSince1970:((NSNumber *)ts).doubleValue];
    } else if (ts == [NSNull null]) {
        self.syncSinceDate = nil;
    }

    NSNumber *exclShot = dict[@"excludeScreenshots"];
    if ([exclShot isKindOfClass:[NSNumber class]]) self.excludeScreenshots = exclShot.boolValue;

    NSNumber *incVid = dict[@"includeVideos"];
    if ([incVid isKindOfClass:[NSNumber class]]) self.includeVideos = incVid.boolValue;

    NSNumber *showSkipped = dict[@"showSkippedAssets"];
    if ([showSkipped isKindOfClass:[NSNumber class]]) self.showSkippedAssets = showSkipped.boolValue;

    NSNumber *themeMode = dict[@"appThemeMode"];
    if ([themeMode isKindOfClass:[NSNumber class]]) self.appThemeMode = MAX(0, MIN(1, themeMode.integerValue));

    NSNumber *recMic = dict[@"recEnableMic"];
    if ([recMic isKindOfClass:[NSNumber class]]) self.recEnableMic = recMic.boolValue;

    NSNumber *recDuck = dict[@"recAutoDucking"];
    if ([recDuck isKindOfClass:[NSNumber class]]) self.recAutoDucking = recDuck.boolValue;

    NSNumber *rec1080 = dict[@"recResolution1080p"];
    if ([rec1080 isKindOfClass:[NSNumber class]]) self.recResolution1080p = rec1080.boolValue;

    NSNumber *recMode = dict[@"recFrameMode"];
    if ([recMode isKindOfClass:[NSNumber class]]) {
        self.recFrameMode = MAX(0, MIN(3, recMode.integerValue));
    } else if (self.recResolution1080p) {
        self.recFrameMode = 1;
    }

    NSNumber *recSysVol = dict[@"recSysVolume"];
    if ([recSysVol isKindOfClass:[NSNumber class]]) self.recSysVolume = MAX(0.0f, MIN(2.0f, recSysVol.floatValue));

    NSNumber *recMicVol = dict[@"recMicVolume"];
    if ([recMicVol isKindOfClass:[NSNumber class]]) self.recMicVolume = MAX(0.0f, MIN(2.0f, recMicVol.floatValue));

    id prefMic = dict[@"recPreferredMicID"];
    if ([prefMic isKindOfClass:[NSString class]]) self.recPreferredMicID = prefMic;

    NSNumber *autoStopClose = dict[@"recAutoStopOnWindowClose"];
    if ([autoStopClose isKindOfClass:[NSNumber class]]) self.recAutoStopOnWindowClose = autoStopClose.boolValue;

    NSNumber *autoStopSilence = dict[@"recAutoStopOnSilence"];
    if ([autoStopSilence isKindOfClass:[NSNumber class]]) self.recAutoStopOnSilence = autoStopSilence.boolValue;

    NSNumber *silenceSec = dict[@"recSilenceTimeoutSeconds"];
    if ([silenceSec isKindOfClass:[NSNumber class]]) {
        self.recSilenceTimeoutSeconds = MAX(5, MIN(300, silenceSec.integerValue));
    }

    // Tương thích ngược: chỉ ghi đè recPresets nếu state.json đã có key "recPresets"
    id presetsObj = dict[@"recPresets"];
    if ([presetsObj isKindOfClass:[NSArray class]]) {
        NSMutableArray<SyncRecorderPreset *> *parsed = [NSMutableArray array];
        for (id item in (NSArray *)presetsObj) {
            if ([item isKindOfClass:[NSDictionary class]]) {
                SyncRecorderPreset *p = [SyncRecorderPreset fromDictionary:item];
                if (p) [parsed addObject:p];
            }
        }
        self.recPresets = parsed;
    } else {
        self.recPresets = @[[SyncRecorderPreset defaultFaceTimePreset]];
    }

    NSArray *synced = dict[@"syncedAssetIDs"];
    if ([synced isKindOfClass:[NSArray class]]) {
        for (id item in synced) {
            if ([item isKindOfClass:[NSString class]]) [self.mutableSyncedIDs addObject:item];
        }
    }

    NSArray *skipped = dict[@"skippedAssetIDs"];
    if ([skipped isKindOfClass:[NSArray class]]) {
        for (id item in skipped) {
            if ([item isKindOfClass:[NSString class]] && ![self.mutableSyncedIDs containsObject:item]) {
                [self.mutableSkippedIDs addObject:item];
            }
        }
    }

    NSArray *pending = dict[@"pendingConfirmationAssetIDs"];
    if ([pending isKindOfClass:[NSArray class]]) {
        NSMutableArray<NSString *> *validPending = [NSMutableArray array];
        for (id item in pending) {
            if ([item isKindOfClass:[NSString class]] && ![self.mutableSyncedIDs containsObject:item]) {
                [validPending addObject:item];
            }
        }
        self.pendingConfirmationAssetIDs = validPending;
    }
}

- (void)save {
    id tsValue = self.syncSinceDate ? @(self.syncSinceDate.timeIntervalSince1970) : [NSNull null];
    NSMutableArray<NSDictionary *> *presetDicts = [NSMutableArray arrayWithCapacity:self.recPresets.count];
    for (SyncRecorderPreset *p in self.recPresets) {
        [presetDicts addObject:[p toDictionary]];
    }

    NSDictionary *payload = @{
        @"version": @4,
        @"syncSinceTimestamp": tsValue,
        @"excludeScreenshots": @(self.excludeScreenshots),
        @"includeVideos": @(self.includeVideos),
        @"showSkippedAssets": @(self.showSkippedAssets),
        @"appThemeMode": @(self.appThemeMode),
        @"recEnableMic": @(self.recEnableMic),
        @"recAutoDucking": @(self.recAutoDucking),
        @"recResolution1080p": @(self.recResolution1080p),
        @"recFrameMode": @(self.recFrameMode),
        @"recSysVolume": @(self.recSysVolume),
        @"recMicVolume": @(self.recMicVolume),
        @"recPreferredMicID": self.recPreferredMicID ?: [NSNull null],
        @"recAutoStopOnWindowClose": @(self.recAutoStopOnWindowClose),
        @"recAutoStopOnSilence": @(self.recAutoStopOnSilence),
        @"recSilenceTimeoutSeconds": @(self.recSilenceTimeoutSeconds),
        @"recPresets": presetDicts,
        @"syncedAssetIDs": self.mutableSyncedIDs.allObjects ?: @[],
        @"skippedAssetIDs": self.mutableSkippedIDs.allObjects ?: @[],
        @"pendingConfirmationAssetIDs": self.pendingConfirmationAssetIDs ?: @[],
    };

    NSError *err = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload
                                                   options:NSJSONWritingPrettyPrinted
                                                     error:&err];
    if (!err && data) {
        [data writeToURL:self.stateFileURL atomically:YES];
    }
    if (self.didFinishInit) {
        if ([NSThread isMainThread]) {
            [[NSNotificationCenter defaultCenter] postNotificationName:SyncStoreDidChangeNotification object:self];
        } else {
            dispatch_async(dispatch_get_main_queue(), ^{
                [[NSNotificationCenter defaultCenter] postNotificationName:SyncStoreDidChangeNotification object:self];
            });
        }
    }
}

@end
