#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol RecorderPreviewWindowDelegate <NSObject>
- (void)recorderWindowDidStartRecording;
- (void)recorderWindowDidUpdateElapsed:(NSTimeInterval)elapsed;
- (void)recorderWindowDidFinishWithFileURL:(nullable NSURL *)fileURL error:(nullable NSError *)error;
@end

@interface RecorderPreviewWindowController : NSWindowController

@property (nonatomic, weak, nullable) id<RecorderPreviewWindowDelegate> delegate;

- (void)showAndRefresh;

@end

NS_ASSUME_NONNULL_END
