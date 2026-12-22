#import "SyncStore.h"

NSNotificationName const SyncStoreDidChangeNotification = @"SyncStoreDidChangeNotification";

static NSString * const kRecordingPrefix = @"rec:";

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
    NSDictionary *payload = @{
        @"version": @3,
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
