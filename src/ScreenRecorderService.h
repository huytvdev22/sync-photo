#import <Cocoa/Cocoa.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <AVFoundation/AVFoundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SyncPhotoRecorderFrameMode) {
    SyncPhotoRecorderFrameModeAuto720p = 0,
    SyncPhotoRecorderFrameModeAuto1080p = 1,
    SyncPhotoRecorderFrameModeLandscape720p = 2,
    SyncPhotoRecorderFrameModePortrait720p = 3,
};

extern NSNotificationName const SyncPhotoRecorderDidStartNotification;
extern NSNotificationName const SyncPhotoRecorderDidUpdateNotification;
extern NSNotificationName const SyncPhotoRecorderDidUpdatePreviewNotification;
extern NSNotificationName const SyncPhotoRecorderDidFinishNotification;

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
@property (atomic, assign, readonly) double currentSysLevel;
@property (atomic, assign, readonly) double currentMicLevel;
@property (nonatomic, strong, nullable, readonly) NSURL *lastRecordedFileURL;
@property (nonatomic, copy, nullable, readonly) NSString *lastStopReason;
@property (nonatomic, copy, nullable, readonly) NSString *recordingWindowLabel;
@property (nonatomic, assign, readonly) CGWindowID recordingWindowID;

// Điều chỉnh realtime (0.0 -> 2.0)
@property (atomic, assign) float sysGainFactor;
@property (atomic, assign) float micGainFactor;

+ (instancetype)sharedService;
+ (CGSize)outputSizeForWindow:(SCWindow *)window frameMode:(SyncPhotoRecorderFrameMode)frameMode;

- (void)fetchShareableWindowsWithCompletion:(void (^)(NSArray<SCWindow *> *windows,
                                                      SCDisplay * _Nullable primaryDisplay,
                                                      NSError * _Nullable error))completion;

- (NSArray<AVCaptureDevice *> *)availableMicrophones;
- (nullable AVCaptureDevice *)preferredMicrophoneFromList:(NSArray<AVCaptureDevice *> *)mics;

- (void)capturePreviewForWindow:(SCWindow *)window
                      frameMode:(SyncPhotoRecorderFrameMode)frameMode
                     completion:(void (^)(NSImage * _Nullable image))completion;

- (void)startRecordingWindow:(SCWindow *)window
                     display:(nullable SCDisplay *)display
                   micDevice:(nullable AVCaptureDevice *)micDevice
                   enableMic:(BOOL)enableMic
                 autoDucking:(BOOL)autoDucking
                   frameMode:(SyncPhotoRecorderFrameMode)frameMode;

- (void)startRecordingWindowID:(CGWindowID)windowID
                    completion:(nullable void (^)(NSError * _Nullable error))completion;

- (void)stopRecording;
- (void)stopRecordingWithReason:(nullable NSString *)reason;
- (void)forceStopForTermination;

@end

NS_ASSUME_NONNULL_END
