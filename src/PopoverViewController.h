#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol PopoverViewControllerDelegate <NSObject>
- (void)popoverDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation;
- (void)popoverWillOpenAirDropSheet;
- (void)popoverDidFinishAirDropInteraction;
@end

@interface PopoverViewController : NSViewController

@property (nonatomic, weak, nullable) id<PopoverViewControllerDelegate> delegate;

- (void)reloadDataAndNotify;

@end

NS_ASSUME_NONNULL_END
