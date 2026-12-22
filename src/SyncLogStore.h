#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const SyncLogStoreDidUpdateNotification;

/// Lưu nhật ký sự kiện gần nhất trong RAM để xem nhanh ở tab Chẩn đoán.
@interface SyncLogStore : NSObject

+ (instancetype)sharedStore;

- (void)logCategory:(NSString *)category message:(NSString *)message;
- (NSArray<NSString *> *)recentEntries;
- (NSString *)formattedLogText;
- (void)clear;

@end

NS_ASSUME_NONNULL_END
