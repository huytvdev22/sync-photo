#import "SyncLogStore.h"

NSNotificationName const SyncLogStoreDidUpdateNotification = @"SyncLogStoreDidUpdateNotification";

static const NSUInteger kMaxLogEntries = 150;

@interface SyncLogStore ()
@property (nonatomic, strong) NSMutableArray<NSString *> *entries;
@property (nonatomic, strong) NSDateFormatter *timeFormatter;
@property (nonatomic, strong) dispatch_queue_t lockQueue;
@end

@implementation SyncLogStore

+ (instancetype)sharedStore {
    static SyncLogStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SyncLogStore alloc] initPrivate];
    });
    return instance;
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _entries = [NSMutableArray array];
        _timeFormatter = [[NSDateFormatter alloc] init];
        _timeFormatter.dateFormat = @"HH:mm:ss";
        _lockQueue = dispatch_queue_create("com.huytv.syncphoto.logstore", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)logCategory:(NSString *)category message:(NSString *)message {
    if (message.length == 0) return;
    NSString *cat = category.length > 0 ? category : @"APP";
    dispatch_async(self.lockQueue, ^{
        NSString *ts = [self.timeFormatter stringFromDate:[NSDate date]];
        NSString *line = [NSString stringWithFormat:@"[%@] [%@] %@", ts, cat, message];
        [self.entries addObject:line];
        if (self.entries.count > kMaxLogEntries) {
            [self.entries removeObjectAtIndex:0];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:SyncLogStoreDidUpdateNotification object:self];
        });
    });
}

- (NSArray<NSString *> *)recentEntries {
    __block NSArray<NSString *> *snapshot = @[];
    dispatch_sync(self.lockQueue, ^{
        snapshot = [self.entries copy];
    });
    return snapshot;
}

- (NSString *)formattedLogText {
    NSArray<NSString *> *list = [self recentEntries];
    if (list.count == 0) {
        return @"Chưa có sự kiện nào được ghi trong phiên làm việc này.";
    }
    return [list componentsJoinedByString:@"\n"];
}

- (void)clear {
    dispatch_async(self.lockQueue, ^{
        [self.entries removeAllObjects];
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:SyncLogStoreDidUpdateNotification object:self];
        });
    });
}

@end
