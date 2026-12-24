#import "ScreenRecorderService.h"
#import "SyncStore.h"
#import "SyncLogStore.h"
#import <CoreGraphics/CoreGraphics.h>
#import <CoreImage/CoreImage.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <os/lock.h>
#import <math.h>

NSNotificationName const SyncPhotoRecorderDidStartNotification = @"SyncPhotoRecorderDidStartNotification";
NSNotificationName const SyncPhotoRecorderDidUpdateNotification = @"SyncPhotoRecorderDidUpdateNotification";
NSNotificationName const SyncPhotoRecorderDidUpdatePreviewNotification = @"SyncPhotoRecorderDidUpdatePreviewNotification";
NSNotificationName const SyncPhotoRecorderDidFinishNotification = @"SyncPhotoRecorderDidFinishNotification";

static const double kSilenceSysRMSThreshold = 0.0045;
static const double kSilenceMicRMSThreshold = 0.0080;

#pragma mark - Ring Buffer

typedef struct {
    float *data;
    size_t capacity;
    size_t readIdx;
    size_t writeIdx;
    size_t count;
    os_unfair_lock lock;
} SPRingBuffer;

static SPRingBuffer *sp_ring_create(size_t capacityFloats) {
    SPRingBuffer *rb = (SPRingBuffer *)calloc(1, sizeof(SPRingBuffer));
    rb->data = (float *)calloc(capacityFloats, sizeof(float));
    rb->capacity = capacityFloats;
    rb->lock = OS_UNFAIR_LOCK_INIT;
    return rb;
}

static void sp_ring_destroy(SPRingBuffer *rb) {
    if (!rb) return;
    free(rb->data);
    free(rb);
}

static void sp_ring_clear(SPRingBuffer *rb) {
    if (!rb) return;
    os_unfair_lock_lock(&rb->lock);
    rb->readIdx = 0;
    rb->writeIdx = 0;
    rb->count = 0;
    os_unfair_lock_unlock(&rb->lock);
}

static void sp_ring_push(SPRingBuffer *rb, const float *samples, size_t n) {
    if (!rb || !samples || n == 0) return;
    os_unfair_lock_lock(&rb->lock);
    if (n >= rb->capacity) {
        samples += (n - rb->capacity);
        n = rb->capacity;
        rb->readIdx = 0;
        rb->writeIdx = 0;
        rb->count = 0;
    }
    if (rb->count + n > rb->capacity) {
        size_t drop = (rb->count + n) - rb->capacity;
        rb->readIdx = (rb->readIdx + drop) % rb->capacity;
        rb->count -= drop;
    }
    size_t first = rb->capacity - rb->writeIdx;
    if (first >= n) {
        memcpy(rb->data + rb->writeIdx, samples, n * sizeof(float));
    } else {
        memcpy(rb->data + rb->writeIdx, samples, first * sizeof(float));
        memcpy(rb->data, samples + first, (n - first) * sizeof(float));
    }
    rb->writeIdx = (rb->writeIdx + n) % rb->capacity;
    rb->count += n;
    os_unfair_lock_unlock(&rb->lock);
}

static size_t sp_ring_pop(SPRingBuffer *rb, float *out, size_t n, size_t maxLatencySamples) {
    if (!rb || !out || n == 0) return 0;
    os_unfair_lock_lock(&rb->lock);
    if (maxLatencySamples > 0 && rb->count > maxLatencySamples) {
        size_t drop = rb->count - maxLatencySamples;
        rb->readIdx = (rb->readIdx + drop) % rb->capacity;
        rb->count -= drop;
    }
    size_t toRead = (rb->count < n) ? rb->count : n;
    if (toRead > 0) {
        size_t first = rb->capacity - rb->readIdx;
        if (first >= toRead) {
            memcpy(out, rb->data + rb->readIdx, toRead * sizeof(float));
        } else {
            memcpy(out, rb->data + rb->readIdx, first * sizeof(float));
            memcpy(out + first, rb->data, (toRead - first) * sizeof(float));
        }
        rb->readIdx = (rb->readIdx + toRead) % rb->capacity;
        rb->count -= toRead;
    }
    if (toRead < n) {
        memset(out + toRead, 0, (n - toRead) * sizeof(float));
    }
    os_unfair_lock_unlock(&rb->lock);
    return toRead;
}

#pragma mark - ScreenRecorderService

@interface ScreenRecorderService () <SCStreamDelegate, SCStreamOutput, AVCaptureAudioDataOutputSampleBufferDelegate>

@property (nonatomic, assign, readwrite) BOOL isRecording;
@property (nonatomic, assign, readwrite) BOOL isStopping;
@property (nonatomic, assign, readwrite) NSTimeInterval elapsedSeconds;
@property (atomic, assign, readwrite) double currentSysLevel;
@property (atomic, assign, readwrite) double currentMicLevel;
@property (nonatomic, strong, nullable, readwrite) NSURL *lastRecordedFileURL;
@property (nonatomic, copy, nullable, readwrite) NSString *lastStopReason;
@property (nonatomic, copy, nullable, readwrite) NSString *recordingWindowLabel;
@property (nonatomic, assign, readwrite) CGWindowID recordingWindowID;

@property (nonatomic, strong, nullable) SCStream *videoStream;
@property (nonatomic, strong, nullable) SCStream *audioStream;
@property (nonatomic, strong, nullable) AVCaptureSession *micSession;
@property (nonatomic, strong, nullable) AVAssetWriter *assetWriter;
@property (nonatomic, strong, nullable) AVAssetWriterInput *videoInput;
@property (nonatomic, strong, nullable) AVAssetWriterInput *audioInput;
@property (nonatomic, strong, nullable) NSURL *outputURL;
@property (nonatomic, strong, nullable) NSTimer *tickTimer;
@property (nonatomic, strong, nullable) NSDate *startDate;
@property (nonatomic, copy, nullable) NSString *pendingStopReason;

@property (nonatomic, strong) dispatch_queue_t captureQueue;
@property (nonatomic, strong) dispatch_queue_t micQueue;
@property (nonatomic, strong) dispatch_queue_t writerQueue;
@property (nonatomic, strong) CIContext *previewCIContext;
@property (nonatomic, strong) NSDateFormatter *filenameFormatter;

@property (nonatomic, assign) BOOL sessionStarted;
@property (atomic, assign) BOOL enableMic;
@property (nonatomic, assign) BOOL autoDucking;
@property (nonatomic, assign) BOOL didFinalizeCurrentRun;
@property (nonatomic, assign) CFAbsoluteTime lastPreviewTime;
@property (atomic, assign) CFAbsoluteTime lastActiveAudioTime;
@property (nonatomic, assign) CFAbsoluteTime lastWindowCheckTime;
@property (nonatomic, assign) NSInteger missingWindowChecks;
@property (nonatomic, assign) SPRingBuffer *micRing;
@property (nonatomic, assign) CMAudioFormatDescriptionRef mixAudioFormatDesc;

@end

@implementation ScreenRecorderService

+ (instancetype)sharedService {
    static ScreenRecorderService *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[ScreenRecorderService alloc] initPrivate];
    });
    return instance;
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        SyncStore *store = [SyncStore sharedStore];
        _sysGainFactor = store.recSysVolume;
        _micGainFactor = store.recMicVolume;
        _recordingWindowID = kCGNullWindowID;

        _previewCIContext = [CIContext contextWithOptions:nil];
        _captureQueue = dispatch_queue_create("com.huytv.syncphoto.rec.capture", DISPATCH_QUEUE_SERIAL);
        _micQueue = dispatch_queue_create("com.huytv.syncphoto.rec.mic", DISPATCH_QUEUE_SERIAL);
        _writerQueue = dispatch_queue_create("com.huytv.syncphoto.rec.writer", DISPATCH_QUEUE_SERIAL);
        _micRing = sp_ring_create(48000 * 2 * 2);

        AudioStreamBasicDescription asbd = {0};
        asbd.mSampleRate = 48000.0;
        asbd.mFormatID = kAudioFormatLinearPCM;
        asbd.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
        asbd.mBitsPerChannel = 32;
        asbd.mChannelsPerFrame = 2;
        asbd.mFramesPerPacket = 1;
        asbd.mBytesPerFrame = 8;
        asbd.mBytesPerPacket = 8;
        CMAudioFormatDescriptionCreate(kCFAllocatorDefault, &asbd, 0, NULL, 0, NULL, NULL, &_mixAudioFormatDesc);

        _filenameFormatter = [[NSDateFormatter alloc] init];
        _filenameFormatter.dateFormat = @"yyyyMMdd_HHmmss";
    }
    return self;
}

- (void)dealloc {
    if (self.mixAudioFormatDesc) {
        CFRelease(self.mixAudioFormatDesc);
        self.mixAudioFormatDesc = NULL;
    }
    sp_ring_destroy(self.micRing);
    self.micRing = NULL;
}

#pragma mark - Discovery & Preview

- (BOOL)window:(SCWindow *)win matchesAnyPresetIn:(NSArray<SyncRecorderPreset *> *)presets {
    NSString *bundleID = win.owningApplication.bundleIdentifier;
    NSString *appName = win.owningApplication.applicationName;
    NSString *title = win.title;
    for (SyncRecorderPreset *p in presets) {
        if ([p matchesBundleID:bundleID appName:appName title:title]) {
            return YES;
        }
    }
    return NO;
}

- (void)fetchShareableWindowsWithCompletion:(void (^)(NSArray<SCWindow *> *windows,
                                                      SCDisplay * _Nullable primaryDisplay,
                                                      NSError * _Nullable error))completion {
    [SCShareableContent getShareableContentExcludingDesktopWindows:YES
                                               onScreenWindowsOnly:YES
                                                 completionHandler:^(SCShareableContent * _Nullable content, NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error || !content) {
                if (completion) completion(@[], nil, error);
                return;
            }

            NSString *selfBundle = [NSBundle mainBundle].bundleIdentifier;
            NSArray<SyncRecorderPreset *> *presets = [SyncStore sharedStore].recPresets ?: @[];
            NSMutableArray<SCWindow *> *filtered = [NSMutableArray array];
            for (SCWindow *w in content.windows) {
                if (!w.owningApplication) continue;
                if (selfBundle && [w.owningApplication.bundleIdentifier isEqualToString:selfBundle]) continue;
                if (w.frame.size.width < 160 || w.frame.size.height < 120) continue;
                if (w.windowLayer != 0) continue;
                [filtered addObject:w];
            }

            // Ưu tiên cửa sổ khớp preset đã lưu hoặc FaceTime lớn nhất lên đầu
            [filtered sortUsingComparator:^NSComparisonResult(SCWindow *a, SCWindow *b) {
                BOOL aPreset = [self window:a matchesAnyPresetIn:presets];
                BOOL bPreset = [self window:b matchesAnyPresetIn:presets];
                if (aPreset != bPreset) return aPreset ? NSOrderedAscending : NSOrderedDescending;

                BOOL aFT = [a.owningApplication.bundleIdentifier isEqualToString:@"com.apple.FaceTime"];
                BOOL bFT = [b.owningApplication.bundleIdentifier isEqualToString:@"com.apple.FaceTime"];
                if (aFT != bFT) return aFT ? NSOrderedAscending : NSOrderedDescending;

                CGFloat areaA = a.frame.size.width * a.frame.size.height;
                CGFloat areaB = b.frame.size.width * b.frame.size.height;
                if (areaA > areaB) return NSOrderedAscending;
                if (areaA < areaB) return NSOrderedDescending;
                return NSOrderedSame;
            }];

            if (completion) completion(filtered, content.displays.firstObject, nil);
        });
    }];
}

- (NSArray<AVCaptureDevice *> *)availableMicrophones {
    AVCaptureDeviceDiscoverySession *disc = [AVCaptureDeviceDiscoverySession
        discoverySessionWithDeviceTypes:@[AVCaptureDeviceTypeMicrophone]
                              mediaType:AVMediaTypeAudio
                               position:AVCaptureDevicePositionUnspecified];
    return disc.devices ?: @[];
}

- (nullable AVCaptureDevice *)preferredMicrophoneFromList:(NSArray<AVCaptureDevice *> *)mics {
    if (mics.count == 0) return nil;
    NSString *savedID = [SyncStore sharedStore].recPreferredMicID;
    if (savedID.length > 0) {
        for (AVCaptureDevice *d in mics) {
            if ([d.uniqueID isEqualToString:savedID]) {
                return d;
            }
        }
    }
    for (AVCaptureDevice *d in mics) {
        if ([d.localizedName containsString:@"MacBook"] || [d.localizedName containsString:@"Built-in"]) {
            return d;
        }
    }
    return mics.firstObject;
}

static size_t sp_round_even4(double value) {
    size_t rounded = (size_t)llround(MAX(320.0, value));
    rounded = (rounded + 2) & ~(size_t)3;
    return MAX((size_t)320, rounded);
}

+ (CGSize)outputSizeForWindow:(SCWindow *)window frameMode:(SyncPhotoRecorderFrameMode)frameMode {
    if (frameMode == SyncPhotoRecorderFrameModeLandscape720p) {
        return CGSizeMake(1280, 720);
    }
    if (frameMode == SyncPhotoRecorderFrameModePortrait720p) {
        return CGSizeMake(720, 1280);
    }

    BOOL is1080 = (frameMode == SyncPhotoRecorderFrameModeAuto1080p);
    double longMax = is1080 ? 1920.0 : 1280.0;
    double shortTarget = is1080 ? 1080.0 : 720.0;

    double winW = MAX(1.0, window ? window.frame.size.width : 1280.0);
    double winH = MAX(1.0, window ? window.frame.size.height : 720.0);

    if (winH > winW) {
        double h = shortTarget * (winH / winW);
        if (h <= longMax) {
            return CGSizeMake(sp_round_even4(shortTarget), sp_round_even4(h));
        }
        double w = longMax * (winW / winH);
        return CGSizeMake(sp_round_even4(w), sp_round_even4(longMax));
    }

    double h = longMax * (winH / winW);
    if (h <= shortTarget) {
        return CGSizeMake(sp_round_even4(longMax), sp_round_even4(h));
    }
    double w = shortTarget * (winW / winH);
    return CGSizeMake(sp_round_even4(w), sp_round_even4(shortTarget));
}

- (void)capturePreviewForWindow:(SCWindow *)window
                      frameMode:(SyncPhotoRecorderFrameMode)frameMode
                     completion:(void (^)(NSImage * _Nullable image))completion {
    if (!window || !completion) return;
    CGSize outSize = [ScreenRecorderService outputSizeForWindow:window frameMode:frameMode];
    double scale = MIN(640.0 / MAX(1.0, outSize.width), 360.0 / MAX(1.0, outSize.height));
    scale = MIN(1.0, MAX(0.25, scale));
    size_t prevW = MAX(120, (size_t)llround(outSize.width * scale));
    size_t prevH = MAX(120, (size_t)llround(outSize.height * scale));

    SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:window];
    SCStreamConfiguration *cfg = [[SCStreamConfiguration alloc] init];
    cfg.width = prevW;
    cfg.height = prevH;
    cfg.scalesToFit = YES;
    cfg.preservesAspectRatio = YES;
    cfg.backgroundColor = CGColorGetConstantColor(kCGColorBlack);
    cfg.ignoreShadowsSingleWindow = YES;
    cfg.ignoreGlobalClipSingleWindow = YES;

    [SCScreenshotManager captureImageWithFilter:filter
                                  configuration:cfg
                              completionHandler:^(CGImageRef _Nullable image, NSError * _Nullable error) {
        (void)error;
        NSImage *nsImg = image ? [[NSImage alloc] initWithCGImage:image size:NSMakeSize(CGImageGetWidth(image), CGImageGetHeight(image))] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(nsImg);
        });
    }];
}

#pragma mark - Start & Stop Recording

- (void)startRecordingWindowID:(CGWindowID)windowID
                    completion:(nullable void (^)(NSError * _Nullable error))completion {
    if (self.isRecording || self.isStopping) {
        if (completion) {
            completion([NSError errorWithDomain:@"SyncPhoto"
                                           code:409
                                       userInfo:@{NSLocalizedDescriptionKey: @"Ứng dụng đang quay một phiên khác."}]);
        }
        return;
    }
    __weak typeof(self) weakSelf = self;
    [self fetchShareableWindowsWithCompletion:^(NSArray<SCWindow *> *windows, SCDisplay * _Nullable primaryDisplay, NSError * _Nullable error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        if (error) {
            if (completion) completion(error);
            return;
        }
        SCWindow *matched = nil;
        for (SCWindow *w in windows) {
            if (w.windowID == windowID) {
                matched = w;
                break;
            }
        }
        if (!matched) {
            NSError *notFound = [NSError errorWithDomain:@"SyncPhoto"
                                                    code:404
                                                userInfo:@{NSLocalizedDescriptionKey: @"Không tìm thấy cửa sổ để quay (có thể cửa sổ đã đóng)."}];
            if (completion) completion(notFound);
            return;
        }
        SyncStore *store = [SyncStore sharedStore];
        strongSelf.sysGainFactor = store.recSysVolume;
        strongSelf.micGainFactor = store.recMicVolume;
        AVCaptureDevice *mic = [strongSelf preferredMicrophoneFromList:[strongSelf availableMicrophones]];
        [strongSelf startRecordingWindow:matched
                                 display:primaryDisplay
                               micDevice:mic
                               enableMic:store.recEnableMic
                             autoDucking:store.recAutoDucking
                               frameMode:(SyncPhotoRecorderFrameMode)MAX(0, MIN(3, store.recFrameMode))];
        if (completion) completion(nil);
    }];
}

- (void)startRecordingWindow:(SCWindow *)window
                     display:(nullable SCDisplay *)display
                   micDevice:(nullable AVCaptureDevice *)micDevice
                   enableMic:(BOOL)enableMic
                 autoDucking:(BOOL)autoDucking
                   frameMode:(SyncPhotoRecorderFrameMode)frameMode {
    if (self.isRecording || self.isStopping || !window) return;

    self.enableMic = enableMic;
    self.autoDucking = autoDucking;
    self.lastStopReason = nil;
    self.pendingStopReason = nil;

    if (enableMic) {
        AVAuthorizationStatus micStatus = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
        if (micStatus == AVAuthorizationStatusNotDetermined) {
            [AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL granted) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    self.enableMic = granted;
                    [self beginCaptureWithWindow:window display:display micDevice:micDevice frameMode:frameMode];
                });
            }];
            return;
        } else if (micStatus != AVAuthorizationStatusAuthorized) {
            self.enableMic = NO;
        }
    }

    [self beginCaptureWithWindow:window display:display micDevice:micDevice frameMode:frameMode];
}

- (NSString *)sanitizedAppPrefix:(SCWindow *)win {
    NSString *appName = win.owningApplication.applicationName ?: @"Record";
    NSCharacterSet *allowed = [NSCharacterSet alphanumericCharacterSet];
    NSMutableString *clean = [NSMutableString string];
    for (NSUInteger i = 0; i < appName.length; i++) {
        unichar ch = [appName characterAtIndex:i];
        if ([allowed characterIsMember:ch]) {
            [clean appendFormat:@"%C", ch];
        }
    }
    return clean.length > 0 ? clean : @"ScreenRecord";
}

- (void)beginCaptureWithWindow:(SCWindow *)win
                       display:(nullable SCDisplay *)display
                     micDevice:(nullable AVCaptureDevice *)micDevice
                     frameMode:(SyncPhotoRecorderFrameMode)frameMode {
    NSURL *recDir = [[SyncStore sharedStore] recordingsDirectoryURL];
    NSString *prefix = [self sanitizedAppPrefix:win];
    NSString *stamp = [self.filenameFormatter stringFromDate:[NSDate date]];
    NSString *fileName = [NSString stringWithFormat:@"%@_%@.mp4", prefix, stamp];
    NSURL *outURL = [recDir URLByAppendingPathComponent:fileName];
    [[NSFileManager defaultManager] removeItemAtURL:outURL error:nil];

    CGSize outSize = [ScreenRecorderService outputSizeForWindow:win frameMode:frameMode];
    size_t outW = (size_t)outSize.width;
    size_t outH = (size_t)outSize.height;
    NSInteger bitrate = (MAX(outW, outH) >= 1600) ? 6000000 : 4000000;

    NSError *writerErr = nil;
    AVAssetWriter *writer = [AVAssetWriter assetWriterWithURL:outURL fileType:AVFileTypeMPEG4 error:&writerErr];
    if (writerErr || !writer) {
        [self notifyFinishWithURL:nil error:writerErr];
        return;
    }

    NSDictionary *videoSettings = @{
        AVVideoCodecKey: AVVideoCodecTypeH264,
        AVVideoWidthKey: @(outW),
        AVVideoHeightKey: @(outH),
        AVVideoCompressionPropertiesKey: @{
            AVVideoAverageBitRateKey: @(bitrate),
            AVVideoExpectedSourceFrameRateKey: @30,
            AVVideoMaxKeyFrameIntervalKey: @60,
        }
    };
    AVAssetWriterInput *vInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:videoSettings];
    vInput.expectsMediaDataInRealTime = YES;

    NSDictionary *audioSettings = @{
        AVFormatIDKey: @(kAudioFormatMPEG4AAC),
        AVSampleRateKey: @48000,
        AVNumberOfChannelsKey: @2,
        AVEncoderBitRateKey: @160000,
    };
    AVAssetWriterInput *aInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:audioSettings];
    aInput.expectsMediaDataInRealTime = YES;

    if (![writer canAddInput:vInput] || ![writer canAddInput:aInput]) {
        NSError *err = [NSError errorWithDomain:@"SyncPhoto"
                                           code:500
                                       userInfo:@{NSLocalizedDescriptionKey: @"Không cấu hình được bộ mã hoá video/audio."}];
        [self notifyFinishWithURL:nil error:err];
        return;
    }
    [writer addInput:vInput];
    [writer addInput:aInput];

    self.assetWriter = writer;
    self.videoInput = vInput;
    self.audioInput = aInput;
    self.outputURL = outURL;
    self.sessionStarted = NO;
    self.didFinalizeCurrentRun = NO;
    self.currentSysLevel = 0.0;
    self.currentMicLevel = 0.0;
    self.recordingWindowID = win.windowID;
    NSString *appName = win.owningApplication.applicationName ?: @"Cửa sổ";
    NSString *winTitle = win.title.length > 0 ? win.title : appName;
    self.recordingWindowLabel = [NSString stringWithFormat:@"[%@] %@", appName, winTitle];
    self.missingWindowChecks = 0;
    sp_ring_clear(self.micRing);

    if (self.enableMic) {
        [self startMicWithDevice:micDevice];
    }

    SCContentFilter *videoFilter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:win];
    SCStreamConfiguration *vCfg = [[SCStreamConfiguration alloc] init];
    vCfg.width = outW;
    vCfg.height = outH;
    vCfg.scalesToFit = YES;
    vCfg.preservesAspectRatio = YES;
    vCfg.backgroundColor = CGColorGetConstantColor(kCGColorBlack);
    vCfg.ignoreShadowsSingleWindow = YES;
    vCfg.ignoreGlobalClipSingleWindow = YES;
    vCfg.pixelFormat = kCVPixelFormatType_32BGRA;
    vCfg.minimumFrameInterval = CMTimeMake(1, 30);
    vCfg.queueDepth = 6;
    vCfg.capturesAudio = NO;

    SCStream *vStream = [[SCStream alloc] initWithFilter:videoFilter configuration:vCfg delegate:self];
    NSError *outErr = nil;
    if (![vStream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:self.captureQueue error:&outErr]) {
        [self stopMicSession];
        [self notifyFinishWithURL:nil error:outErr];
        return;
    }

    SCStream *aStream = nil;
    if (display) {
        SCContentFilter *audioFilter = [[SCContentFilter alloc] initWithDisplay:display excludingWindows:@[]];
        SCStreamConfiguration *aCfg = [[SCStreamConfiguration alloc] init];
        aCfg.width = 128;
        aCfg.height = 128;
        aCfg.minimumFrameInterval = CMTimeMake(1, 1);
        aCfg.capturesAudio = YES;
        aCfg.sampleRate = 48000;
        aCfg.channelCount = 2;
        aCfg.excludesCurrentProcessAudio = YES;

        aStream = [[SCStream alloc] initWithFilter:audioFilter configuration:aCfg delegate:self];
        if (![aStream addStreamOutput:self type:SCStreamOutputTypeAudio sampleHandlerQueue:self.captureQueue error:&outErr]) {
            aStream = nil;
        }
    }

    self.videoStream = vStream;
    self.audioStream = aStream;

    [vStream startCaptureWithCompletionHandler:^(NSError * _Nullable error) {
        if (error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self stopMicSession];
                self.videoStream = nil;
                self.audioStream = nil;
                self.assetWriter = nil;
                [self notifyFinishWithURL:nil error:error];
            });
            return;
        }

        if (aStream) {
            [aStream startCaptureWithCompletionHandler:^(NSError * _Nullable aErr) {
                (void)aErr;
            }];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
            self.isRecording = YES;
            self.isStopping = NO;
            self.elapsedSeconds = 0.0;
            self.startDate = [NSDate date];
            self.lastActiveAudioTime = now;
            self.lastWindowCheckTime = now;
            self.missingWindowChecks = 0;
            self.tickTimer = [NSTimer scheduledTimerWithTimeInterval:0.2
                                                              target:self
                                                            selector:@selector(onTickTimer:)
                                                            userInfo:nil
                                                             repeats:YES];
            if ([self.delegate respondsToSelector:@selector(recorderDidStart)]) {
                [self.delegate recorderDidStart];
            }
            [[SyncLogStore sharedStore] logCategory:@"REC" message:[NSString stringWithFormat:@"Bắt đầu quay: %@ (%lux%lu)", self.recordingWindowLabel ?: @"Cửa sổ", (unsigned long)outW, (unsigned long)outH]];
            [[NSNotificationCenter defaultCenter] postNotificationName:SyncPhotoRecorderDidStartNotification object:self];
            [[NSNotificationCenter defaultCenter] postNotificationName:SyncPhotoRecorderDidUpdateNotification object:self];
        });
    }];
}

- (void)startMicWithDevice:(nullable AVCaptureDevice *)micDev {
    AVCaptureDevice *dev = micDev ?: [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeAudio];
    if (!dev) return;

    NSError *inErr = nil;
    AVCaptureDeviceInput *micIn = [AVCaptureDeviceInput deviceInputWithDevice:dev error:&inErr];
    if (!micIn || inErr) return;

    AVCaptureAudioDataOutput *micOut = [[AVCaptureAudioDataOutput alloc] init];
    micOut.audioSettings = @{
        AVFormatIDKey: @(kAudioFormatLinearPCM),
        AVSampleRateKey: @48000,
        AVNumberOfChannelsKey: @2,
        AVLinearPCMBitDepthKey: @32,
        AVLinearPCMIsFloatKey: @YES,
        AVLinearPCMIsNonInterleaved: @NO,
    };
    [micOut setSampleBufferDelegate:self queue:self.micQueue];

    AVCaptureSession *session = [[AVCaptureSession alloc] init];
    if (![session canAddInput:micIn] || ![session canAddOutput:micOut]) return;
    [session addInput:micIn];
    [session addOutput:micOut];

    self.micSession = session;
    [session startRunning];
}

- (void)stopMicSession {
    AVCaptureSession *session = self.micSession;
    self.micSession = nil;
    self.currentMicLevel = 0.0;
    self.currentSysLevel = 0.0;
    if (session) {
        dispatch_async(self.micQueue, ^{
            if (session.isRunning) {
                [session stopRunning];
            }
        });
    }
}

- (void)stopRecording {
    [self stopRecordingWithReason:nil];
}

- (void)stopRecordingWithReason:(nullable NSString *)reason {
    if (!self.isRecording || self.isStopping) return;
    self.isStopping = YES;
    self.pendingStopReason = reason;
    [self.tickTimer invalidate];
    self.tickTimer = nil;

    [[NSNotificationCenter defaultCenter] postNotificationName:SyncPhotoRecorderDidUpdateNotification object:self];

    [self stopMicSession];

    SCStream *vStream = self.videoStream;
    SCStream *aStream = self.audioStream;
    self.videoStream = nil;
    self.audioStream = nil;

    dispatch_group_t stopGroup = dispatch_group_create();
    if (vStream) {
        dispatch_group_enter(stopGroup);
        [vStream stopCaptureWithCompletionHandler:^(NSError * _Nullable error) {
            (void)error;
            dispatch_group_leave(stopGroup);
        }];
    }
    if (aStream) {
        dispatch_group_enter(stopGroup);
        [aStream stopCaptureWithCompletionHandler:^(NSError * _Nullable error) {
            (void)error;
            dispatch_group_leave(stopGroup);
        }];
    }

    __weak typeof(self) weakSelf = self;
    dispatch_group_notify(stopGroup, dispatch_get_main_queue(), ^{
        [weakSelf triggerFinalizeOnce];
    });

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [weakSelf triggerFinalizeOnce];
    });
}

- (void)triggerFinalizeOnce {
    if (self.didFinalizeCurrentRun) return;
    self.didFinalizeCurrentRun = YES;
    [self finalizeWriter];
}

- (void)forceStopForTermination {
    [self.tickTimer invalidate];
    self.tickTimer = nil;
    self.isRecording = NO;
    self.isStopping = NO;
    self.elapsedSeconds = 0.0;
    self.startDate = nil;
    self.recordingWindowID = kCGNullWindowID;
    self.recordingWindowLabel = nil;
    AVCaptureSession *session = self.micSession;
    self.micSession = nil;
    if (session && session.isRunning) {
        dispatch_async(self.micQueue, ^{
            [session stopRunning];
        });
    }
    SCStream *vStream = self.videoStream;
    SCStream *aStream = self.audioStream;
    self.videoStream = nil;
    self.audioStream = nil;
    if (vStream) [vStream stopCaptureWithCompletionHandler:nil];
    if (aStream) [aStream stopCaptureWithCompletionHandler:nil];
}

- (void)finalizeWriter {
    dispatch_async(self.writerQueue, ^{
        AVAssetWriter *writer = self.assetWriter;
        BOOL started = self.sessionStarted;
        NSURL *outURL = self.outputURL;

        if (!writer || !started || writer.status != AVAssetWriterStatusWriting) {
            NSError *err = writer.error ?: [NSError errorWithDomain:@"SyncPhoto"
                                                               code:501
                                                           userInfo:@{NSLocalizedDescriptionKey: @"Không ghi được khung hình nào từ cửa sổ đã chọn."}];
            if (writer && writer.status == AVAssetWriterStatusWriting) {
                [writer cancelWriting];
            }
            if (outURL) {
                [[NSFileManager defaultManager] removeItemAtURL:outURL error:nil];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [self notifyFinishWithURL:nil error:err];
            });
            return;
        }

        [self.videoInput markAsFinished];
        [self.audioInput markAsFinished];

        __block BOOL didCompleteFinish = NO;
        __weak typeof(self) weakSelf = self;
        [writer finishWritingWithCompletionHandler:^{
            dispatch_async(dispatch_get_main_queue(), ^{
                if (didCompleteFinish) return;
                didCompleteFinish = YES;
                BOOL ok = (writer.status == AVAssetWriterStatusCompleted);
                NSError *err = writer.error;
                if (!ok && outURL) {
                    [[NSFileManager defaultManager] removeItemAtURL:outURL error:nil];
                }
                [weakSelf notifyFinishWithURL:(ok ? outURL : nil) error:(ok ? nil : err)];
            });
        }];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (didCompleteFinish) return;
            didCompleteFinish = YES;
            NSError *timeoutErr = [NSError errorWithDomain:@"SyncPhoto"
                                                      code:504
                                                  userInfo:@{NSLocalizedDescriptionKey: @"Quá thời gian hoàn tất ghi file MP4."}];
            [weakSelf notifyFinishWithURL:nil error:timeoutErr];
        });
    });
}

- (void)notifyFinishWithURL:(nullable NSURL *)fileURL error:(nullable NSError *)error {
    NSString *reason = self.pendingStopReason;
    self.pendingStopReason = nil;
    self.lastStopReason = reason;

    self.assetWriter = nil;
    self.videoInput = nil;
    self.audioInput = nil;
    self.sessionStarted = NO;
    self.isRecording = NO;
    self.isStopping = NO;
    // Reset đồng hồ và trạng thái phiên quay về 00:00 sau khi dừng
    self.elapsedSeconds = 0.0;
    self.startDate = nil;
    self.currentSysLevel = 0.0;
    self.currentMicLevel = 0.0;
    self.recordingWindowID = kCGNullWindowID;
    self.recordingWindowLabel = nil;
    self.missingWindowChecks = 0;

    if (fileURL) {
        self.lastRecordedFileURL = fileURL;
        if (reason.length > 0) {
            [[SyncLogStore sharedStore] logCategory:@"REC" message:[NSString stringWithFormat:@"Đã tự dừng & lưu %@ (%@)", fileURL.lastPathComponent, reason]];
        } else {
            [[SyncLogStore sharedStore] logCategory:@"REC" message:[NSString stringWithFormat:@"Đã lưu video: %@", fileURL.lastPathComponent]];
        }
    } else if (error) {
        [[SyncLogStore sharedStore] logCategory:@"REC" message:[NSString stringWithFormat:@"Lỗi quay: %@", error.localizedDescription]];
    } else {
        NSString *msg = reason.length > 0 ? [NSString stringWithFormat:@"Đã tự dừng quay (%@).", reason] : @"Đã dừng quay.";
        [[SyncLogStore sharedStore] logCategory:@"REC" message:msg];
    }

    if ([self.delegate respondsToSelector:@selector(recorderDidFinishWithFileURL:error:)]) {
        [self.delegate recorderDidFinishWithFileURL:fileURL error:error];
    }

    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    if (fileURL) info[@"fileURL"] = fileURL;
    if (error) info[@"error"] = error;
    if (reason.length > 0) info[@"stopReason"] = reason;
    [[NSNotificationCenter defaultCenter] postNotificationName:SyncPhotoRecorderDidUpdateNotification object:self];
    [[NSNotificationCenter defaultCenter] postNotificationName:SyncPhotoRecorderDidFinishNotification object:self userInfo:info];
}

- (BOOL)isRecordedWindowStillAlive {
    if (self.recordingWindowID == kCGNullWindowID) return YES;
    CFArrayRef raw = CGWindowListCopyWindowInfo(kCGWindowListOptionIncludingWindow, self.recordingWindowID);
    if (!raw) return NO;
    NSArray<NSDictionary *> *list = CFBridgingRelease(raw);
    if (list.count == 0) return NO;

    NSDictionary *info = list.firstObject;
    NSNumber *alphaNum = info[(id)kCGWindowAlpha];
    if ([alphaNum isKindOfClass:[NSNumber class]] && alphaNum.doubleValue <= 0.01) {
        return NO;
    }
    NSDictionary *boundsDict = info[(id)kCGWindowBounds];
    CGRect bounds = CGRectZero;
    if ([boundsDict isKindOfClass:[NSDictionary class]] &&
        CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)boundsDict, &bounds)) {
        if (bounds.size.width < 50.0 || bounds.size.height < 50.0) {
            return NO;
        }
    }
    return YES;
}

- (void)onTickTimer:(NSTimer *)timer {
    (void)timer;
    if (!self.startDate || !self.isRecording || self.isStopping) return;
    self.elapsedSeconds = [[NSDate date] timeIntervalSinceDate:self.startDate];
    if ([self.delegate respondsToSelector:@selector(recorderDidUpdateElapsed:sysLevel:micLevel:)]) {
        [self.delegate recorderDidUpdateElapsed:self.elapsedSeconds
                                       sysLevel:self.currentSysLevel
                                       micLevel:self.currentMicLevel];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:SyncPhotoRecorderDidUpdateNotification object:self];

    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    SyncStore *store = [SyncStore sharedStore];

    // 1. Tự động dừng khi cửa sổ đang quay bị đóng (mặc định bật)
    if (store.recAutoStopOnWindowClose && (now - self.lastWindowCheckTime) >= 1.0) {
        self.lastWindowCheckTime = now;
        if (![self isRecordedWindowStillAlive]) {
            self.missingWindowChecks += 1;
            if (self.missingWindowChecks >= 2) {
                [self stopRecordingWithReason:@"cửa sổ đang quay đã đóng"];
                return;
            }
        } else {
            self.missingWindowChecks = 0;
        }
    }

    // 2. Tự động dừng khi im lặng cả 2 chiều quá X giây (tuỳ chọn, mặc định tắt)
    if (store.recAutoStopOnSilence) {
        NSInteger timeoutSec = MAX(5, MIN(300, store.recSilenceTimeoutSeconds));
        double silentDuration = now - self.lastActiveAudioTime;
        if (silentDuration >= (double)timeoutSec) {
            NSString *reason = [NSString stringWithFormat:@"im lặng cả 2 chiều quá %lds", (long)timeoutSec];
            [self stopRecordingWithReason:reason];
            return;
        }
    }
}

#pragma mark - Mic Capture Delegate

- (void)captureOutput:(AVCaptureOutput *)output
didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer
       fromConnection:(AVCaptureConnection *)connection {
    (void)output; (void)connection;
    if (!sampleBuffer || !CMSampleBufferDataIsReady(sampleBuffer)) return;

    CMFormatDescriptionRef fmt = CMSampleBufferGetFormatDescription(sampleBuffer);
    const AudioStreamBasicDescription *asbd = CMAudioFormatDescriptionGetStreamBasicDescription(fmt);
    if (!asbd || asbd->mFormatID != kAudioFormatLinearPCM) return;

    CMItemCount numFrames = CMSampleBufferGetNumSamples(sampleBuffer);
    if (numFrames <= 0) return;

    size_t ablSize = 0;
    CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(sampleBuffer, &ablSize, NULL, 0, NULL, NULL, 0, NULL);
    if (ablSize == 0) return;

    AudioBufferList *abl = (AudioBufferList *)malloc(ablSize);
    CMBlockBufferRef blockBuf = NULL;
    OSStatus st = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
        sampleBuffer, NULL, abl, ablSize, kCFAllocatorDefault, kCFAllocatorDefault,
        kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment, &blockBuf);

    if (st == noErr && abl->mNumberBuffers >= 1 && abl->mBuffers[0].mData) {
        const float *samples = (const float *)abl->mBuffers[0].mData;
        size_t totalFloats = (size_t)numFrames * 2;
        sp_ring_push(self.micRing, samples, totalFloats);

        double sumSq = 0.0;
        for (size_t i = 0; i < totalFloats; i++) {
            sumSq += samples[i] * samples[i];
        }
        double rms = sqrt(sumSq / MAX(1.0, (double)totalFloats));
        self.currentMicLevel = MIN(1.0, rms * self.micGainFactor * 4.5);
        if (self.enableMic && rms > kSilenceMicRMSThreshold) {
            self.lastActiveAudioTime = CFAbsoluteTimeGetCurrent();
        }
    }

    free(abl);
    if (blockBuf) CFRelease(blockBuf);
}

#pragma mark - SCStreamOutput & SCStreamDelegate

- (void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer ofType:(SCStreamOutputType)type {
    (void)stream;
    if (!sampleBuffer || !CMSampleBufferDataIsReady(sampleBuffer)) return;

    if (type == SCStreamOutputTypeScreen) {
        CVImageBufferRef imgBuf = CMSampleBufferGetImageBuffer(sampleBuffer);
        if (!imgBuf) return;

        CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
        if (now - self.lastPreviewTime >= 0.14) {
            self.lastPreviewTime = now;
            CIImage *ci = [CIImage imageWithCVPixelBuffer:imgBuf];
            CGImageRef cgImg = [self.previewCIContext createCGImage:ci fromRect:ci.extent];
            if (cgImg) {
                NSImage *nsImg = [[NSImage alloc] initWithCGImage:cgImg size:NSMakeSize(CGImageGetWidth(cgImg), CGImageGetHeight(cgImg))];
                CGImageRelease(cgImg);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (self.isRecording) {
                        if ([self.delegate respondsToSelector:@selector(recorderDidUpdatePreviewImage:)]) {
                            [self.delegate recorderDidUpdatePreviewImage:nsImg];
                        }
                        [[NSNotificationCenter defaultCenter] postNotificationName:SyncPhotoRecorderDidUpdatePreviewNotification
                                                                            object:self
                                                                          userInfo:@{@"image": nsImg}];
                    }
                });
            }
        }

        CFRetain(sampleBuffer);
        dispatch_async(self.writerQueue, ^{
            if (self.assetWriter && !self.isStopping) {
                CMTime pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
                if (!self.sessionStarted && self.assetWriter.status == AVAssetWriterStatusUnknown) {
                    if ([self.assetWriter startWriting]) {
                        [self.assetWriter startSessionAtSourceTime:pts];
                        self.sessionStarted = YES;
                    }
                }
                if (self.sessionStarted && self.assetWriter.status == AVAssetWriterStatusWriting && self.videoInput.readyForMoreMediaData) {
                    [self.videoInput appendSampleBuffer:sampleBuffer];
                }
            }
            CFRelease(sampleBuffer);
        });
    } else if (type == SCStreamOutputTypeAudio) {
        CFRetain(sampleBuffer);
        dispatch_async(self.writerQueue, ^{
            if (self.sessionStarted && self.assetWriter && self.assetWriter.status == AVAssetWriterStatusWriting && !self.isStopping) {
                [self processAndAppendSystemAudio:sampleBuffer];
            }
            CFRelease(sampleBuffer);
        });
    }
}

- (void)processAndAppendSystemAudio:(CMSampleBufferRef)sysSample {
    CMFormatDescriptionRef fmt = CMSampleBufferGetFormatDescription(sysSample);
    const AudioStreamBasicDescription *asbd = CMAudioFormatDescriptionGetStreamBasicDescription(fmt);
    if (!asbd || asbd->mFormatID != kAudioFormatLinearPCM || !(asbd->mFormatFlags & kAudioFormatFlagIsFloat)) {
        return;
    }

    CMItemCount numFrames = CMSampleBufferGetNumSamples(sysSample);
    if (numFrames <= 0) return;

    size_t ablSize = 0;
    CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(sysSample, &ablSize, NULL, 0, NULL, NULL, 0, NULL);
    if (ablSize == 0) return;

    AudioBufferList *abl = (AudioBufferList *)malloc(ablSize);
    CMBlockBufferRef blockBuf = NULL;
    OSStatus status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
        sysSample, NULL, abl, ablSize, kCFAllocatorDefault, kCFAllocatorDefault,
        kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment, &blockBuf);

    if (status != noErr) {
        free(abl);
        if (blockBuf) CFRelease(blockBuf);
        return;
    }

    size_t totalFloats = (size_t)numFrames * 2;
    float *sysInterleaved = (float *)calloc(totalFloats, sizeof(float));
    BOOL nonInterleaved = (asbd->mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0;

    if (nonInterleaved && abl->mNumberBuffers >= 2) {
        const float *ch0 = (const float *)abl->mBuffers[0].mData;
        const float *ch1 = (const float *)abl->mBuffers[1].mData;
        if (ch0 && ch1) {
            for (CMItemCount i = 0; i < numFrames; i++) {
                sysInterleaved[i * 2] = ch0[i];
                sysInterleaved[i * 2 + 1] = ch1[i];
            }
        }
    } else if (abl->mNumberBuffers >= 1 && abl->mBuffers[0].mData) {
        const float *src = (const float *)abl->mBuffers[0].mData;
        if (asbd->mChannelsPerFrame >= 2) {
            memcpy(sysInterleaved, src, totalFloats * sizeof(float));
        } else {
            for (CMItemCount i = 0; i < numFrames; i++) {
                sysInterleaved[i * 2] = src[i];
                sysInterleaved[i * 2 + 1] = src[i];
            }
        }
    }

    free(abl);
    if (blockBuf) CFRelease(blockBuf);

    double sysSumSq = 0.0;
    for (size_t i = 0; i < totalFloats; i++) {
        sysSumSq += sysInterleaved[i] * sysInterleaved[i];
    }
    double sysRMS = sqrt(sysSumSq / MAX(1.0, (double)totalFloats));
    self.currentSysLevel = MIN(1.0, sysRMS * self.sysGainFactor * 4.5);
    if (sysRMS > kSilenceSysRMSThreshold) {
        self.lastActiveAudioTime = CFAbsoluteTimeGetCurrent();
    }

    float *micInterleaved = (float *)calloc(totalFloats, sizeof(float));
    if (self.enableMic) {
        sp_ring_pop(self.micRing, micInterleaved, totalFloats, 11520);
    }

    float duckFactor = 1.0f;
    if (self.enableMic && self.autoDucking) {
        double micSumSq = 0.0;
        for (size_t i = 0; i < totalFloats; i++) {
            micSumSq += micInterleaved[i] * micInterleaved[i];
        }
        double micRMS = sqrt(micSumSq / MAX(1.0, (double)totalFloats));
        if (sysRMS > 0.025 && micRMS < sysRMS * 1.35) {
            duckFactor = 0.25f;
        }
    }

    float sysGain = self.sysGainFactor;
    float micGain = self.micGainFactor * duckFactor;
    float *mixed = (float *)malloc(totalFloats * sizeof(float));
    for (size_t i = 0; i < totalFloats; i++) {
        mixed[i] = tanhf(sysInterleaved[i] * sysGain + micInterleaved[i] * micGain);
    }

    free(sysInterleaved);
    free(micInterleaved);

    CMBlockBufferRef outBlock = NULL;
    size_t dataByteSize = totalFloats * sizeof(float);
    OSStatus bbErr = CMBlockBufferCreateWithMemoryBlock(
        kCFAllocatorDefault, mixed, dataByteSize, kCFAllocatorDefault,
        NULL, 0, dataByteSize, 0, &outBlock);

    if (bbErr != kCMBlockBufferNoErr || !outBlock) {
        free(mixed);
        if (outBlock) CFRelease(outBlock);
        return;
    }

    CMTime pts = CMSampleBufferGetPresentationTimeStamp(sysSample);
    CMSampleBufferRef outSample = NULL;
    OSStatus sbErr = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
        kCFAllocatorDefault, outBlock, self.mixAudioFormatDesc, numFrames, pts, NULL, &outSample);
    CFRelease(outBlock);

    if (sbErr == noErr && outSample) {
        if (self.audioInput.readyForMoreMediaData) {
            [self.audioInput appendSampleBuffer:outSample];
        }
        CFRelease(outSample);
    }
}

- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    if (stream == self.videoStream && error && self.isRecording && !self.isStopping) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self stopRecordingWithReason:@"cửa sổ đang quay đã đóng"];
        });
    }
}

@end
