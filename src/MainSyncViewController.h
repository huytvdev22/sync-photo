#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol MainSyncViewControllerDelegate <NSObject>
- (void)mainSyncDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation;
- (void)mainSyncDidRequestOpenRecorderTab;
@end

@interface MainSyncViewController : NSViewController

@property (nonatomic, weak, nullable) id<MainSyncViewControllerDelegate> delegate;

- (void)reloadDataAndNotify;
- (void)refreshTheme;

@end

NS_ASSUME_NONNULL_END
