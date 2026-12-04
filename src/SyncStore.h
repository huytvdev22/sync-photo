#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Lưu trữ bền vững trạng thái đồng bộ của SyncPhoto trong Application Support.
@interface SyncStore : NSObject

@property (nonatomic, strong) NSDate *syncSinceDate;
@property (nonatomic, assign) BOOL excludeScreenshots;
@property (nonatomic, assign) BOOL includeVideos;
@property (nonatomic, copy, readonly) NSSet<NSString *> *syncedAssetIDs;
@property (nonatomic, copy) NSArray<NSString *> *pendingConfirmationAssetIDs;

+ (instancetype)sharedStore;

- (BOOL)isAssetSynced:(NSString *)localIdentifier;
- (void)markAssetsAsSynced:(NSArray<NSString *> *)localIdentifiers;
- (void)resetSyncSinceDate:(NSDate *)date clearPending:(BOOL)clearPending;
- (void)save;

@end

NS_ASSUME_NONNULL_END
