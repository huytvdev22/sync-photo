#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

@protocol PopoverViewControllerDelegate <NSObject>
- (void)popoverDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation;
- (void)popoverWillOpenAirDropSheet;
- (void)popoverDidFinishAirDropInteraction;
- (void)popoverDidRequestOpenMainWindow;
- (void)popoverDidRequestOpenRecorderWindow;
- (void)popoverDidRequestOpenRecorderWithWindowID:(CGWindowID)windowID;
- (void)popoverDidRequestQuickRecordWindowID:(CGWindowID)windowID;
- (void)popoverDidUpdateRecordingState:(BOOL)isRecording elapsed:(NSTimeInterval)elapsed;
@end

@interface PopoverViewController : NSViewController

@property (nonatomic, weak, nullable) id<PopoverViewControllerDelegate> delegate;

- (void)reloadDataAndNotify;
- (void)updateRecordingBannerWithState:(BOOL)isRecording elapsed:(NSTimeInterval)elapsed;

@end

NS_ASSUME_NONNULL_END
