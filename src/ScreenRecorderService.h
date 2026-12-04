#import <Cocoa/Cocoa.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <AVFoundation/AVFoundation.h>

NS_ASSUME_NONNULL_BEGIN

@protocol ScreenRecorderServiceDelegate <NSObject>
@optional
- (void)recorderDidStart;
- (void)recorderDidUpdateElapsed:(NSTimeInterval)elapsed sysLevel:(double)sysLevel micLevel:(double)micLevel;
- (void)recorderDidUpdatePreviewImage:(NSImage *)image;
- (void)recorderDidFinishWithFileURL:(nullable NSURL *)fileURL error:(nullable NSError *)error;
@end

@interface ScreenRecorderService : NSObject

@property (nonatomic, weak, nullable) id<ScreenRecorderServiceDelegate> delegate;
@property (nonatomic, assign, readonly) BOOL isRecording;
@property (nonatomic, assign, readonly) BOOL isStopping;
@property (nonatomic, assign, readonly) NSTimeInterval elapsedSeconds;

// Điều chỉnh realtime (0.0 -> 2.0)
@property (atomic, assign) float sysGainFactor;
@property (atomic, assign) float micGainFactor;

+ (instancetype)sharedService;

- (void)fetchShareableWindowsWithCompletion:(void (^)(NSArray<SCWindow *> *windows,
                                                      SCDisplay * _Nullable primaryDisplay,
                                                      NSError * _Nullable error))completion;

- (NSArray<AVCaptureDevice *> *)availableMicrophones;

- (void)capturePreviewForWindow:(SCWindow *)window
                           size:(CGSize)size
                     completion:(void (^)(NSImage * _Nullable image))completion;

- (void)startRecordingWindow:(SCWindow *)window
                     display:(nullable SCDisplay *)display
                   micDevice:(nullable AVCaptureDevice *)micDevice
                   enableMic:(BOOL)enableMic
                 autoDucking:(BOOL)autoDucking
             resolution1080p:(BOOL)resolution1080p;

- (void)stopRecording;

@end

NS_ASSUME_NONNULL_END
