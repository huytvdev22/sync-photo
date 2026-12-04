#import <Cocoa/Cocoa.h>

@class PendingMediaItem;

NS_ASSUME_NONNULL_BEGIN

@protocol AirDropCoordinatorDelegate <NSObject>
- (nullable NSWindow *)airDropAnchorWindow;
- (void)airDropDidStartExportingCount:(NSUInteger)count;
- (void)airDropDidOpenSheetForCount:(NSUInteger)count;
- (void)airDropDidFinishHandoffWithAssetIDs:(NSArray<NSString *> *)assetIDs;
- (void)airDropDidCancelOrFailWithError:(nullable NSError *)error;
@end

@interface AirDropCoordinator : NSObject

@property (nonatomic, weak, nullable) id<AirDropCoordinatorDelegate> delegate;
@property (nonatomic, assign, readonly) BOOL isBusy;

- (void)sendPendingItemsViaAirDrop:(NSArray<PendingMediaItem *> *)items;
- (void)cleanupAllTemporaryExports;

@end

NS_ASSUME_NONNULL_END
