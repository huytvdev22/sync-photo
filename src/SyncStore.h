#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Lưu trữ bền vững trạng thái đồng bộ của SyncPhoto trong Application Support.
@interface SyncStore : NSObject

@property (nonatomic, strong, nullable) NSDate *syncSinceDate;
@property (nonatomic, assign) BOOL excludeScreenshots;
@property (nonatomic, assign) BOOL includeVideos;
@property (nonatomic, assign) BOOL showSkippedAssets;
@property (nonatomic, copy, readonly) NSSet<NSString *> *syncedAssetIDs;
@property (nonatomic, copy, readonly) NSSet<NSString *> *skippedAssetIDs;
@property (nonatomic, copy) NSArray<NSString *> *pendingConfirmationAssetIDs;

+ (instancetype)sharedStore;

- (BOOL)isAssetSynced:(NSString *)localIdentifier;
- (BOOL)isAssetSkipped:(NSString *)localIdentifier;
- (void)markAssetsAsSynced:(NSArray<NSString *> *)localIdentifiers;
- (void)markAssetsAsSkipped:(NSArray<NSString *> *)localIdentifiers;
- (void)restoreSkippedAssets:(NSArray<NSString *> *)localIdentifiers;
- (void)resetSyncSinceDate:(nullable NSDate *)date clearPending:(BOOL)clearPending;
- (void)save;

@end

NS_ASSUME_NONNULL_END
