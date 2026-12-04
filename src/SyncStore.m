#import "SyncStore.h"

@interface SyncStore ()
@property (nonatomic, strong) NSMutableSet<NSString *> *mutableSyncedIDs;
@property (nonatomic, strong) NSMutableSet<NSString *> *mutableSkippedIDs;
@property (nonatomic, strong) NSURL *stateFileURL;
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

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _mutableSyncedIDs = [NSMutableSet set];
        _mutableSkippedIDs = [NSMutableSet set];
        _pendingConfirmationAssetIDs = @[];
        _excludeScreenshots = YES;
        _includeVideos = YES;
        _showSkippedAssets = NO;
        _syncSinceDate = [NSDate date];
        _stateFileURL = [self resolveStateFileURL];
        [self load];
    }
    return self;
}

- (NSURL *)resolveStateFileURL {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSURL *> *urls = [fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask];
    NSURL *appSupport = urls.firstObject ?: [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"SyncPhoto"]];
    NSURL *dirURL = [appSupport URLByAppendingPathComponent:@"SyncPhoto" isDirectory:YES];
    [fm createDirectoryAtURL:dirURL withIntermediateDirectories:YES attributes:nil error:nil];
    return [dirURL URLByAppendingPathComponent:@"state.json"];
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
    if ([exclShot isKindOfClass:[NSNumber class]]) {
        self.excludeScreenshots = exclShot.boolValue;
    }
    NSNumber *incVid = dict[@"includeVideos"];
    if ([incVid isKindOfClass:[NSNumber class]]) {
        self.includeVideos = incVid.boolValue;
    }
    NSNumber *showSkipped = dict[@"showSkippedAssets"];
    if ([showSkipped isKindOfClass:[NSNumber class]]) {
        self.showSkippedAssets = showSkipped.boolValue;
    }

    NSArray *synced = dict[@"syncedAssetIDs"];
    if ([synced isKindOfClass:[NSArray class]]) {
        for (id item in synced) {
            if ([item isKindOfClass:[NSString class]]) {
                [self.mutableSyncedIDs addObject:item];
            }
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
        @"version": @2,
        @"syncSinceTimestamp": tsValue,
        @"excludeScreenshots": @(self.excludeScreenshots),
        @"includeVideos": @(self.includeVideos),
        @"showSkippedAssets": @(self.showSkippedAssets),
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
}

@end
