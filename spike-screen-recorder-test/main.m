#import <Cocoa/Cocoa.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <AVFoundation/AVFoundation.h>
#import <AVFAudio/AVFAudio.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <os/lock.h>
#import <math.h>

#pragma mark - Simple Thread-Safe Float Ring Buffer

typedef struct {
    float *data;
    size_t capacity;
    size_t readIdx;
    size_t writeIdx;
    size_t count;
    os_unfair_lock lock;
} FloatRingBuffer;

static FloatRingBuffer *ring_create(size_t capacityFloats) {
    FloatRingBuffer *rb = (FloatRingBuffer *)calloc(1, sizeof(FloatRingBuffer));
    rb->data = (float *)calloc(capacityFloats, sizeof(float));
    rb->capacity = capacityFloats;
    rb->lock = OS_UNFAIR_LOCK_INIT;
    return rb;
}

static void ring_destroy(FloatRingBuffer *rb) {
    if (!rb) return;
    free(rb->data);
    free(rb);
}

static void ring_clear(FloatRingBuffer *rb) {
    if (!rb) return;
    os_unfair_lock_lock(&rb->lock);
    rb->readIdx = 0;
    rb->writeIdx = 0;
    rb->count = 0;
    os_unfair_lock_unlock(&rb->lock);
}

static void ring_push(FloatRingBuffer *rb, const float *samples, size_t n) {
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

static size_t ring_pop(FloatRingBuffer *rb, float *out, size_t n, size_t maxLatencySamples) {
    if (!rb || !out || n == 0) return 0;
    os_unfair_lock_lock(&rb->lock);
    // Nếu mic bị tích trễ quá ngưỡng, cắt bớt phần cũ để luôn bám sát thời gian thực.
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

#pragma mark - AppDelegate

@interface AppDelegate : NSObject <NSApplicationDelegate, SCStreamDelegate, SCStreamOutput, AVCaptureAudioDataOutputSampleBufferDelegate, NSSharingServiceDelegate>

@property (strong) NSWindow *window;
@property (strong) NSPopUpButton *windowPopup;
@property (strong) NSImageView *previewImageView;
@property (strong) NSPopUpButton *resolutionPopup;
@property (strong) NSButton *micCheckbox;
@property (strong) NSPopUpButton *micDevicePopup;
@property (strong) NSButton *duckCheckbox;
@property (strong) NSLevelIndicator *sysMeter;
@property (strong) NSLevelIndicator *micMeter;
@property (strong) NSSlider *sysVolumeSlider;
@property (strong) NSTextField *sysVolumeValueLabel;
@property (strong) NSSlider *micVolumeSlider;
@property (strong) NSTextField *micVolumeValueLabel;
@property (strong) NSButton *recordButton;
@property (strong) NSTextField *timerLabel;
@property (strong) NSButton *openVideoButton;
@property (strong) NSButton *openFolderButton;
@property (strong) NSButton *airDropButton;
@property (strong) NSTextView *logTextView;

@property (strong) NSArray<SCWindow *> *availableWindows;
@property (strong, nullable) SCDisplay *primaryDisplay;
@property (strong) NSArray<AVCaptureDevice *> *availableMics;
@property (strong) NSTimer *previewTimer;
@property (strong) NSTimer *recordTimer;
@property (strong) NSDate *recordStartDate;
@property (strong) NSDateFormatter *dateFormatter;

// Capture & Writing
@property (strong, nullable) SCStream *scStream;
@property (strong, nullable) SCStream *audioStream;
@property (strong, nullable) AVCaptureSession *micSession;
@property (strong, nullable) AVAssetWriter *assetWriter;
@property (strong, nullable) AVAssetWriterInput *videoInput;
@property (strong, nullable) AVAssetWriterInput *audioInput;
@property (strong) dispatch_queue_t captureQueue;
@property (strong) dispatch_queue_t micQueue;
@property (strong) dispatch_queue_t writerQueue;
@property (strong, nullable) NSURL *lastOutputURL;

@property (assign) BOOL isRecording;
@property (assign) BOOL isStopping;
@property (assign) BOOL sessionStarted;
@property (assign) BOOL enableMicCapture;
@property (assign) BOOL enableAutoDucking;
@property (assign) NSUInteger videoFrameCount;
@property (assign) NSUInteger audioBufferCount;
@property (assign) NSUInteger micCallbackCount;
@property (assign) double maxSysRMS;
@property (assign) double maxMicRMS;
@property (atomic, assign) float sysGainFactor;
@property (atomic, assign) float micGainFactor;
@property (assign) BOOL loggedStartWritingFailure;
@property (assign) BOOL loggedFirstVideoFrame;
@property (assign) BOOL loggedFirstAudioFrame;
@property (assign) BOOL loggedFirstMicFrame;
@property (assign) CFAbsoluteTime lastPreviewUpdateTime;
@property (strong) CIContext *previewCIContext;
@property (assign) FloatRingBuffer *micRing;
@property (assign) CMAudioFormatDescriptionRef mixAudioFormatDesc;

@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    self.availableWindows = @[];
    self.availableMics = @[];
    self.sysGainFactor = 1.0f;
    self.micGainFactor = 1.0f;
    self.previewCIContext = [CIContext contextWithOptions:nil];
    self.captureQueue = dispatch_queue_create("com.huytv.recorder.capture", DISPATCH_QUEUE_SERIAL);
    self.micQueue = dispatch_queue_create("com.huytv.recorder.mic", DISPATCH_QUEUE_SERIAL);
    self.writerQueue = dispatch_queue_create("com.huytv.recorder.writer", DISPATCH_QUEUE_SERIAL);
    // Buffer 2 giây stereo Float32 @ 48kHz
    self.micRing = ring_create(48000 * 2 * 2);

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

    self.dateFormatter = [[NSDateFormatter alloc] init];
    self.dateFormatter.dateFormat = @"HH:mm:ss";

    [self setupMenu];
    [self setupWindow];
    [self refreshMicDevicesList];
    [self refreshWindowsList];

    self.previewTimer = [NSTimer scheduledTimerWithTimeInterval:0.45
                                                         target:self
                                                       selector:@selector(onPreviewTimerTick:)
                                                       userInfo:nil
                                                        repeats:YES];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [self.previewTimer invalidate];
    [self.recordTimer invalidate];
    if (self.mixAudioFormatDesc) {
        CFRelease(self.mixAudioFormatDesc);
        self.mixAudioFormatDesc = NULL;
    }
    ring_destroy(self.micRing);
    self.micRing = NULL;
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    (void)sender;
    return YES;
}

- (void)setupMenu {
    NSMenu *mainMenu = [[NSMenu alloc] init];
    NSMenuItem *appItem = [[NSMenuItem alloc] init];
    [mainMenu addItem:appItem];
    NSMenu *appMenu = [[NSMenu alloc] init];
    [appMenu addItem:[[NSMenuItem alloc] initWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"]];
    [appItem setSubmenu:appMenu];
    [NSApp setMainMenu:mainMenu];
}

- (void)setupWindow {
    NSRect frame = NSMakeRect(0, 0, 700, 680);
    self.window = [[NSWindow alloc] initWithContentRect:frame
                                              styleMask:(NSWindowStyleMaskTitled |
                                                         NSWindowStyleMaskClosable |
                                                         NSWindowStyleMaskMiniaturizable |
                                                         NSWindowStyleMaskResizable)
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    self.window.title = @"FaceTime Window & 2-Way Audio Recorder Test";
    [self.window center];

    NSView *c = self.window.contentView;

    NSTextField *hdr = [NSTextField labelWithString:@"Chọn cửa sổ muốn quay (ưu tiên FaceTime, hoặc app bất kỳ để test):"];
    hdr.font = [NSFont boldSystemFontOfSize:13];
    hdr.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:hdr];

    self.windowPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.windowPopup.target = self;
    self.windowPopup.action = @selector(onSelectWindow:);
    self.windowPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.windowPopup];

    NSButton *reloadBtn = [NSButton buttonWithTitle:@"Tải lại cửa sổ" target:self action:@selector(refreshWindowsList)];
    reloadBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:reloadBtn];

    // Mini preview 16:9
    self.previewImageView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    self.previewImageView.imageScaling = NSImageScaleProportionallyUpOrDown;
    self.previewImageView.wantsLayer = YES;
    self.previewImageView.layer.backgroundColor = [NSColor blackColor].CGColor;
    self.previewImageView.layer.borderColor = [NSColor separatorColor].CGColor;
    self.previewImageView.layer.borderWidth = 1.0;
    self.previewImageView.layer.cornerRadius = 8.0;
    self.previewImageView.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.previewImageView];

    // Options panel bên phải preview
    self.micCheckbox = [NSButton checkboxWithTitle:@"Ghi âm Microphone (2 chiều)" target:nil action:nil];
    self.micCheckbox.state = NSControlStateValueOn;
    self.micCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micCheckbox];

    self.micDevicePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.micDevicePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micDevicePopup];

    self.duckCheckbox = [NSButton checkboxWithTitle:@"Auto-Ducking giảm vang loa ngoài" target:nil action:nil];
    self.duckCheckbox.state = NSControlStateValueOn;
    self.duckCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.duckCheckbox];

    NSTextField *resLabel = [NSTextField labelWithString:@"Khung hình cố định:"];
    resLabel.font = [NSFont systemFontOfSize:12];
    resLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:resLabel];

    self.resolutionPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.resolutionPopup addItemsWithTitles:@[@"1280x720 (720p - Gọn nhẹ)", @"1920x1080 (1080p - Nét)"]];
    self.resolutionPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.resolutionPopup];

    NSTextField *sysLbl = [NSTextField labelWithString:@"Loa (App):"];
    sysLbl.font = [NSFont systemFontOfSize:11.5];
    sysLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:sysLbl];

    self.sysMeter = [[NSLevelIndicator alloc] initWithFrame:NSZeroRect];
    self.sysMeter.minValue = 0.0;
    self.sysMeter.maxValue = 1.0;
    self.sysMeter.warningValue = 0.7;
    self.sysMeter.criticalValue = 0.9;
    self.sysMeter.levelIndicatorStyle = NSLevelIndicatorStyleContinuousCapacity;
    self.sysMeter.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.sysMeter];

    NSTextField *micLbl = [NSTextField labelWithString:@"Mic (Bạn):"];
    micLbl.font = [NSFont systemFontOfSize:11.5];
    micLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:micLbl];

    self.micMeter = [[NSLevelIndicator alloc] initWithFrame:NSZeroRect];
    self.micMeter.minValue = 0.0;
    self.micMeter.maxValue = 1.0;
    self.micMeter.warningValue = 0.7;
    self.micMeter.criticalValue = 0.9;
    self.micMeter.levelIndicatorStyle = NSLevelIndicatorStyleContinuousCapacity;
    self.micMeter.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micMeter];

    // Volume Sliders (0% -> 200%, chỉnh realtime)
    NSTextField *sysVolLbl = [NSTextField labelWithString:@"Âm lượng App:"];
    sysVolLbl.font = [NSFont systemFontOfSize:11.5];
    sysVolLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:sysVolLbl];

    self.sysVolumeSlider = [NSSlider sliderWithValue:100.0 minValue:0.0 maxValue:200.0 target:self action:@selector(onVolumeSliderChanged:)];
    self.sysVolumeSlider.continuous = YES;
    self.sysVolumeSlider.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.sysVolumeSlider];

    self.sysVolumeValueLabel = [NSTextField labelWithString:@"100%"];
    self.sysVolumeValueLabel.font = [NSFont monospacedDigitSystemFontOfSize:11.5 weight:NSFontWeightMedium];
    self.sysVolumeValueLabel.alignment = NSTextAlignmentRight;
    self.sysVolumeValueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.sysVolumeValueLabel];

    NSTextField *micVolLbl = [NSTextField labelWithString:@"Âm lượng Mic:"];
    micVolLbl.font = [NSFont systemFontOfSize:11.5];
    micVolLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:micVolLbl];

    self.micVolumeSlider = [NSSlider sliderWithValue:100.0 minValue:0.0 maxValue:200.0 target:self action:@selector(onVolumeSliderChanged:)];
    self.micVolumeSlider.continuous = YES;
    self.micVolumeSlider.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micVolumeSlider];

    self.micVolumeValueLabel = [NSTextField labelWithString:@"100%"];
    self.micVolumeValueLabel.font = [NSFont monospacedDigitSystemFontOfSize:11.5 weight:NSFontWeightMedium];
    self.micVolumeValueLabel.alignment = NSTextAlignmentRight;
    self.micVolumeValueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micVolumeValueLabel];

    // Controls
    self.recordButton = [NSButton buttonWithTitle:@"● Bắt đầu quay" target:self action:@selector(onToggleRecord:)];
    self.recordButton.bezelStyle = NSBezelStyleRounded;
    self.recordButton.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.recordButton];

    self.timerLabel = [NSTextField labelWithString:@"00:00"];
    self.timerLabel.font = [NSFont monospacedDigitSystemFontOfSize:14 weight:NSFontWeightSemibold];
    self.timerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.timerLabel];

    self.openVideoButton = [NSButton buttonWithTitle:@"Mở video vừa quay" target:self action:@selector(onOpenLastVideo:)];
    self.openVideoButton.bezelStyle = NSBezelStyleRounded;
    self.openVideoButton.enabled = NO;
    self.openVideoButton.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.openVideoButton];

    self.openFolderButton = [NSButton buttonWithTitle:@"Thư mục lưu" target:self action:@selector(onOpenSaveFolder:)];
    self.openFolderButton.bezelStyle = NSBezelStyleRounded;
    self.openFolderButton.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.openFolderButton];

    self.airDropButton = [NSButton buttonWithTitle:@"Gửi AirDrop sang iPhone" target:self action:@selector(onAirDropLastVideo:)];
    self.airDropButton.bezelStyle = NSBezelStyleRounded;
    self.airDropButton.enabled = NO;
    self.airDropButton.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.airDropButton];

    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scroll.hasVerticalScroller = YES;
    scroll.borderType = NSBezelBorder;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;

    self.logTextView = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 660, 220)];
    self.logTextView.editable = NO;
    self.logTextView.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular];
    scroll.documentView = self.logTextView;
    [c addSubview:scroll];

    [NSLayoutConstraint activateConstraints:@[
        [hdr.topAnchor constraintEqualToAnchor:c.topAnchor constant:16],
        [hdr.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [hdr.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [self.windowPopup.topAnchor constraintEqualToAnchor:hdr.bottomAnchor constant:8],
        [self.windowPopup.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [self.windowPopup.trailingAnchor constraintEqualToAnchor:reloadBtn.leadingAnchor constant:-8],

        [reloadBtn.centerYAnchor constraintEqualToAnchor:self.windowPopup.centerYAnchor],
        [reloadBtn.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],
        [reloadBtn.widthAnchor constraintEqualToConstant:115],

        [self.previewImageView.topAnchor constraintEqualToAnchor:self.windowPopup.bottomAnchor constant:14],
        [self.previewImageView.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [self.previewImageView.widthAnchor constraintEqualToConstant:352],
        [self.previewImageView.heightAnchor constraintEqualToConstant:198],

        [self.micCheckbox.topAnchor constraintEqualToAnchor:self.previewImageView.topAnchor],
        [self.micCheckbox.leadingAnchor constraintEqualToAnchor:self.previewImageView.trailingAnchor constant:16],
        [self.micCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:c.trailingAnchor constant:-16],

        [self.micDevicePopup.topAnchor constraintEqualToAnchor:self.micCheckbox.bottomAnchor constant:6],
        [self.micDevicePopup.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [self.micDevicePopup.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [self.duckCheckbox.topAnchor constraintEqualToAnchor:self.micDevicePopup.bottomAnchor constant:8],
        [self.duckCheckbox.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [self.duckCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:c.trailingAnchor constant:-16],

        [resLabel.topAnchor constraintEqualToAnchor:self.duckCheckbox.bottomAnchor constant:12],
        [resLabel.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],

        [self.resolutionPopup.topAnchor constraintEqualToAnchor:resLabel.bottomAnchor constant:4],
        [self.resolutionPopup.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [self.resolutionPopup.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [sysLbl.topAnchor constraintEqualToAnchor:self.resolutionPopup.bottomAnchor constant:14],
        [sysLbl.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [sysLbl.widthAnchor constraintEqualToConstant:68],

        [self.sysMeter.centerYAnchor constraintEqualToAnchor:sysLbl.centerYAnchor],
        [self.sysMeter.leadingAnchor constraintEqualToAnchor:sysLbl.trailingAnchor constant:6],
        [self.sysMeter.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [micLbl.topAnchor constraintEqualToAnchor:sysLbl.bottomAnchor constant:8],
        [micLbl.leadingAnchor constraintEqualToAnchor:sysLbl.leadingAnchor],
        [micLbl.widthAnchor constraintEqualToConstant:68],

        [self.micMeter.centerYAnchor constraintEqualToAnchor:micLbl.centerYAnchor],
        [self.micMeter.leadingAnchor constraintEqualToAnchor:micLbl.trailingAnchor constant:6],
        [self.micMeter.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [sysVolLbl.topAnchor constraintEqualToAnchor:self.previewImageView.bottomAnchor constant:12],
        [sysVolLbl.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [sysVolLbl.widthAnchor constraintEqualToConstant:92],

        [self.sysVolumeSlider.centerYAnchor constraintEqualToAnchor:sysVolLbl.centerYAnchor],
        [self.sysVolumeSlider.leadingAnchor constraintEqualToAnchor:sysVolLbl.trailingAnchor constant:6],
        [self.sysVolumeSlider.trailingAnchor constraintEqualToAnchor:self.sysVolumeValueLabel.leadingAnchor constant:-6],

        [self.sysVolumeValueLabel.centerYAnchor constraintEqualToAnchor:sysVolLbl.centerYAnchor],
        [self.sysVolumeValueLabel.trailingAnchor constraintEqualToAnchor:self.previewImageView.trailingAnchor],
        [self.sysVolumeValueLabel.widthAnchor constraintEqualToConstant:42],

        [micVolLbl.topAnchor constraintEqualToAnchor:sysVolLbl.bottomAnchor constant:8],
        [micVolLbl.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [micVolLbl.widthAnchor constraintEqualToConstant:92],

        [self.micVolumeSlider.centerYAnchor constraintEqualToAnchor:micVolLbl.centerYAnchor],
        [self.micVolumeSlider.leadingAnchor constraintEqualToAnchor:micVolLbl.trailingAnchor constant:6],
        [self.micVolumeSlider.trailingAnchor constraintEqualToAnchor:self.micVolumeValueLabel.leadingAnchor constant:-6],

        [self.micVolumeValueLabel.centerYAnchor constraintEqualToAnchor:micVolLbl.centerYAnchor],
        [self.micVolumeValueLabel.trailingAnchor constraintEqualToAnchor:self.previewImageView.trailingAnchor],
        [self.micVolumeValueLabel.widthAnchor constraintEqualToConstant:42],

        [self.recordButton.topAnchor constraintEqualToAnchor:micVolLbl.bottomAnchor constant:14],
        [self.recordButton.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],

        [self.timerLabel.centerYAnchor constraintEqualToAnchor:self.recordButton.centerYAnchor],
        [self.timerLabel.leadingAnchor constraintEqualToAnchor:self.recordButton.trailingAnchor constant:10],

        [self.openVideoButton.centerYAnchor constraintEqualToAnchor:self.recordButton.centerYAnchor],
        [self.openVideoButton.leadingAnchor constraintEqualToAnchor:self.timerLabel.trailingAnchor constant:12],

        [self.openFolderButton.centerYAnchor constraintEqualToAnchor:self.recordButton.centerYAnchor],
        [self.openFolderButton.leadingAnchor constraintEqualToAnchor:self.openVideoButton.trailingAnchor constant:6],

        [self.airDropButton.centerYAnchor constraintEqualToAnchor:self.recordButton.centerYAnchor],
        [self.airDropButton.leadingAnchor constraintEqualToAnchor:self.openFolderButton.trailingAnchor constant:6],

        [scroll.topAnchor constraintEqualToAnchor:self.recordButton.bottomAnchor constant:14],
        [scroll.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [scroll.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],
        [scroll.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-16],
    ]];

    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)appendLog:(NSString *)line {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *ts = [self.dateFormatter stringFromDate:[NSDate date]];
        NSString *msg = [NSString stringWithFormat:@"[%@] %@\n", ts, line];
        NSAttributedString *attr = [[NSAttributedString alloc] initWithString:msg
                                                                   attributes:@{
            NSFontAttributeName: [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular],
            NSForegroundColorAttributeName: [NSColor textColor]
        }];
        [self.logTextView.textStorage appendAttributedString:attr];
        [self.logTextView scrollRangeToVisible:NSMakeRange(self.logTextView.string.length, 0)];
    });
}

#pragma mark - Window & Mic Discovery

- (void)refreshMicDevicesList {
    AVCaptureDeviceDiscoverySession *disc = [AVCaptureDeviceDiscoverySession
        discoverySessionWithDeviceTypes:@[AVCaptureDeviceTypeMicrophone]
                              mediaType:AVMediaTypeAudio
                               position:AVCaptureDevicePositionUnspecified];
    self.availableMics = disc.devices ?: @[];
    [self.micDevicePopup removeAllItems];
    if (self.availableMics.count == 0) {
        [self.micDevicePopup addItemWithTitle:@"(Không thấy Microphone)"];
        return;
    }
    NSInteger preferredIdx = 0;
    for (NSUInteger i = 0; i < self.availableMics.count; i++) {
        AVCaptureDevice *d = self.availableMics[i];
        [self.micDevicePopup addItemWithTitle:[NSString stringWithFormat:@"Mic: %@", d.localizedName]];
        // Ưu tiên MacBook Pro Microphone nếu có, tránh ép AirPods chuyển sang Hands-Free khi test
        if ([d.localizedName containsString:@"MacBook"] || [d.localizedName containsString:@"Built-in"]) {
            preferredIdx = (NSInteger)i;
        }
    }
    [self.micDevicePopup selectItemAtIndex:preferredIdx];
}

- (void)refreshWindowsList {
    if (self.isRecording) return;
    [self refreshMicDevicesList];
    [SCShareableContent getShareableContentExcludingDesktopWindows:YES
                                               onScreenWindowsOnly:YES
                                                 completionHandler:^(SCShareableContent * _Nullable content, NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error || !content) {
                [self appendLog:[NSString stringWithFormat:@"Không lấy được danh sách cửa sổ (hãy cấp quyền Screen Recording): %@",
                                 error.localizedDescription ?: @"unknown"]];
                return;
            }
            self.primaryDisplay = content.displays.firstObject;

            NSString *selfBundle = [NSBundle mainBundle].bundleIdentifier;
            NSMutableArray<SCWindow *> *filtered = [NSMutableArray array];
            for (SCWindow *w in content.windows) {
                if (!w.owningApplication) continue;
                if (selfBundle && [w.owningApplication.bundleIdentifier isEqualToString:selfBundle]) continue;
                if (w.frame.size.width < 160 || w.frame.size.height < 120) continue;
                if (w.windowLayer != 0) continue; // Chỉ lấy cửa sổ app thông thường
                [filtered addObject:w];
            }

            // Ưu tiên FaceTime lên đầu (xếp theo diện tích lớn nhất), sau đó các app khác
            [filtered sortUsingComparator:^NSComparisonResult(SCWindow *a, SCWindow *b) {
                BOOL aFT = [a.owningApplication.bundleIdentifier isEqualToString:@"com.apple.FaceTime"];
                BOOL bFT = [b.owningApplication.bundleIdentifier isEqualToString:@"com.apple.FaceTime"];
                if (aFT != bFT) return aFT ? NSOrderedAscending : NSOrderedDescending;
                CGFloat areaA = a.frame.size.width * a.frame.size.height;
                CGFloat areaB = b.frame.size.width * b.frame.size.height;
                if (areaA > areaB) return NSOrderedAscending;
                if (areaA < areaB) return NSOrderedDescending;
                return NSOrderedSame;
            }];

            self.availableWindows = filtered;
            [self.windowPopup removeAllItems];

            if (filtered.count == 0) {
                [self.windowPopup addItemWithTitle:@"(Không thấy cửa sổ nào đang mở)"];
                self.previewImageView.image = nil;
                [self appendLog:@"Không tìm thấy cửa sổ app nào đang mở trên màn hình."];
                return;
            }

            for (SCWindow *w in filtered) {
                NSString *appName = w.owningApplication.applicationName ?: @"App";
                NSString *title = w.title.length > 0 ? w.title : @"(Không tiêu đề)";
                NSString *label = [NSString stringWithFormat:@"[%@] %@ (%.0fx%.0f)",
                                   appName, title, w.frame.size.width, w.frame.size.height];
                [self.windowPopup addItemWithTitle:label];
            }

            [self appendLog:[NSString stringWithFormat:@"Tìm thấy %lu cửa sổ. Mặc định chọn: %@",
                             (unsigned long)filtered.count, self.windowPopup.titleOfSelectedItem]];
            [self captureMiniPreviewSnapshot];
        });
    }];
}

- (nullable SCWindow *)selectedSCWindow {
    NSInteger idx = self.windowPopup.indexOfSelectedItem;
    if (idx < 0 || (NSUInteger)idx >= self.availableWindows.count) return nil;
    return self.availableWindows[(NSUInteger)idx];
}

- (void)onSelectWindow:(id)sender {
    (void)sender;
    [self captureMiniPreviewSnapshot];
}

- (void)onVolumeSliderChanged:(id)sender {
    (void)sender;
    NSInteger sysPct = (NSInteger)llround(self.sysVolumeSlider.doubleValue);
    NSInteger micPct = (NSInteger)llround(self.micVolumeSlider.doubleValue);
    self.sysGainFactor = (float)sysPct / 100.0f;
    self.micGainFactor = (float)micPct / 100.0f;
    self.sysVolumeValueLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)sysPct];
    self.micVolumeValueLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)micPct];
}

- (void)onPreviewTimerTick:(NSTimer *)timer {
    (void)timer;
    if (self.isRecording) {
        return; // Khi đang quay, preview được cập nhật trực tiếp từ SCStream frame
    }
    [self captureMiniPreviewSnapshot];
}

- (void)captureMiniPreviewSnapshot {
    SCWindow *win = [self selectedSCWindow];
    if (!win) return;

    SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:win];
    SCStreamConfiguration *cfg = [[SCStreamConfiguration alloc] init];
    cfg.width = 704;
    cfg.height = 396;
    cfg.scalesToFit = YES;
    cfg.preservesAspectRatio = YES;
    cfg.backgroundColor = CGColorGetConstantColor(kCGColorBlack);
    cfg.ignoreShadowsSingleWindow = YES;
    cfg.ignoreGlobalClipSingleWindow = YES;

    [SCScreenshotManager captureImageWithFilter:filter
                                  configuration:cfg
                              completionHandler:^(CGImageRef _Nullable image, NSError * _Nullable error) {
        (void)error;
        if (image) {
            NSImage *nsImg = [[NSImage alloc] initWithCGImage:image size:NSMakeSize(352, 198)];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!self.isRecording) {
                    self.previewImageView.image = nsImg;
                }
            });
        }
    }];
}

#pragma mark - Recording Flow

- (void)onToggleRecord:(id)sender {
    (void)sender;
    if (self.isStopping) return;
    if (self.isRecording) {
        [self stopRecording];
    } else {
        [self startRecording];
    }
}

- (void)startRecording {
    SCWindow *win = [self selectedSCWindow];
    if (!win) {
        [self appendLog:@"Hãy chọn 1 cửa sổ hợp lệ trước khi quay."];
        return;
    }

    self.enableMicCapture = (self.micCheckbox.state == NSControlStateValueOn);
    self.enableAutoDucking = (self.duckCheckbox.state == NSControlStateValueOn);

    if (self.enableMicCapture) {
        AVAuthorizationStatus micStatus = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
        if (micStatus == AVAuthorizationStatusNotDetermined) {
            [self appendLog:@"Đang xin quyền Microphone..."];
            [AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL granted) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!granted) {
                        [self appendLog:@"Chưa được cấp quyền Microphone -> sẽ chỉ ghi âm thanh từ cửa sổ."];
                        self.micCheckbox.state = NSControlStateValueOff;
                    }
                    [self beginCaptureWithWindow:win];
                });
            }];
            return;
        } else if (micStatus != AVAuthorizationStatusAuthorized) {
            [self appendLog:@"Quyền Microphone đang bị từ chối trong System Settings -> chỉ thu System Audio."];
            self.enableMicCapture = NO;
        }
    }

    [self beginCaptureWithWindow:win];
}

- (void)beginCaptureWithWindow:(SCWindow *)win {
    NSArray<NSURL *> *movies = [[NSFileManager defaultManager] URLsForDirectory:NSMoviesDirectory inDomains:NSUserDomainMask];
    NSURL *moviesDir = movies.firstObject ?: [NSURL fileURLWithPath:NSTemporaryDirectory()];
    NSURL *saveDir = [moviesDir URLByAppendingPathComponent:@"SyncPhotoTest" isDirectory:YES];
    [[NSFileManager defaultManager] createDirectoryAtURL:saveDir withIntermediateDirectories:YES attributes:nil error:nil];

    NSString *fileName = [NSString stringWithFormat:@"TestRecord_%ld.mp4", (long)[[NSDate date] timeIntervalSince1970]];
    NSURL *outURL = [saveDir URLByAppendingPathComponent:fileName];
    [[NSFileManager defaultManager] removeItemAtURL:outURL error:nil];

    BOOL is1080p = (self.resolutionPopup.indexOfSelectedItem == 1);
    size_t outW = is1080p ? 1920 : 1280;
    size_t outH = is1080p ? 1080 : 720;
    NSInteger bitrate = is1080p ? 6000000 : 4000000;

    NSError *writerErr = nil;
    AVAssetWriter *writer = [AVAssetWriter assetWriterWithURL:outURL fileType:AVFileTypeMPEG4 error:&writerErr];
    if (writerErr || !writer) {
        [self appendLog:[NSString stringWithFormat:@"Tạo AVAssetWriter lỗi: %@", writerErr.localizedDescription]];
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
        [self appendLog:@"AVAssetWriter không nhận video/audio input."];
        return;
    }
    [writer addInput:vInput];
    [writer addInput:aInput];

    self.assetWriter = writer;
    self.videoInput = vInput;
    self.audioInput = aInput;
    self.lastOutputURL = outURL;
    self.sessionStarted = NO;
    self.videoFrameCount = 0;
    self.audioBufferCount = 0;
    self.micCallbackCount = 0;
    self.maxSysRMS = 0.0;
    self.maxMicRMS = 0.0;
    self.loggedStartWritingFailure = NO;
    self.loggedFirstVideoFrame = NO;
    self.loggedFirstAudioFrame = NO;
    self.loggedFirstMicFrame = NO;
    ring_clear(self.micRing);

    // Khởi động Mic nếu bật
    if (self.enableMicCapture) {
        [self startMicEngine];
    }

    // Stream 1: Quay RIÊNG hình ảnh cửa sổ được chọn (không bật capturesAudio ở đây)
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
        [self appendLog:[NSString stringWithFormat:@"addStreamOutput(Screen) lỗi: %@", outErr.localizedDescription]];
        [self stopMicEngine];
        return;
    }

    // Stream 2: Thu toàn bộ System Audio qua Display filter (bắt được cả Helper của Chrome/Brave & FaceTime avconferenced)
    SCStream *aStream = nil;
    if (self.primaryDisplay) {
        SCContentFilter *audioFilter = [[SCContentFilter alloc] initWithDisplay:self.primaryDisplay excludingWindows:@[]];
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
            [self appendLog:[NSString stringWithFormat:@"addStreamOutput(Audio) lỗi: %@", outErr.localizedDescription]];
            aStream = nil;
        }
    }

    self.scStream = vStream;
    self.audioStream = aStream;
    [vStream startCaptureWithCompletionHandler:^(NSError * _Nullable error) {
        if (error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self appendLog:[NSString stringWithFormat:@"Bắt đầu quay thất bại: %@", error.localizedDescription]];
                [self stopMicEngine];
                self.scStream = nil;
                self.audioStream = nil;
                self.assetWriter = nil;
            });
            return;
        }

        if (aStream) {
            [aStream startCaptureWithCompletionHandler:^(NSError * _Nullable aErr) {
                if (aErr) {
                    [self appendLog:[NSString stringWithFormat:@"Audio stream lỗi: %@", aErr.localizedDescription]];
                }
            }];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            self.isRecording = YES;
            self.recordStartDate = [NSDate date];
            self.recordButton.title = @"■ Dừng quay";
            self.windowPopup.enabled = NO;
            self.micDevicePopup.enabled = NO;
            self.resolutionPopup.enabled = NO;
            self.micCheckbox.enabled = NO;
            self.duckCheckbox.enabled = NO;
            self.openVideoButton.enabled = NO;
            self.airDropButton.enabled = NO;

            self.recordTimer = [NSTimer scheduledTimerWithTimeInterval:0.25
                                                                target:self
                                                              selector:@selector(onRecordTimerTick:)
                                                              userInfo:nil
                                                               repeats:YES];
            [self appendLog:[NSString stringWithFormat:@"ĐANG QUAY [%@] (System Audio: Display) -> %@",
                             win.owningApplication.applicationName, outURL.lastPathComponent]];
        });
    }];
}

- (void)startMicEngine {
    AVCaptureDevice *micDev = nil;
    NSInteger micIdx = self.micDevicePopup.indexOfSelectedItem;
    if (micIdx >= 0 && (NSUInteger)micIdx < self.availableMics.count) {
        micDev = self.availableMics[(NSUInteger)micIdx];
    } else {
        micDev = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeAudio];
    }
    if (!micDev) {
        [self appendLog:@"Mic: Không tìm thấy thiết bị microphone."];
        return;
    }

    NSError *inErr = nil;
    AVCaptureDeviceInput *micIn = [AVCaptureDeviceInput deviceInputWithDevice:micDev error:&inErr];
    if (!micIn || inErr) {
        [self appendLog:[NSString stringWithFormat:@"Mic: Lỗi mở input (%@).", inErr.localizedDescription ?: @"unknown"]];
        return;
    }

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
    if (![session canAddInput:micIn] || ![session canAddOutput:micOut]) {
        [self appendLog:@"Mic: Không thể cấu hình AVCaptureSession cho microphone."];
        return;
    }
    [session addInput:micIn];
    [session addOutput:micOut];

    self.micSession = session;
    [session startRunning];
    [self appendLog:[NSString stringWithFormat:@"Mic: Đang thu bằng AVCaptureSession (%@).", micDev.localizedName]];
}

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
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
        if (!self.loggedFirstMicFrame) {
            self.loggedFirstMicFrame = YES;
            [self appendLog:[NSString stringWithFormat:@"Mic: Đã nhận audio đầu tiên (rate=%.0f, ch=%u, frames=%ld)",
                             asbd->mSampleRate, (unsigned)asbd->mChannelsPerFrame, (long)numFrames]];
        }
        self.micCallbackCount++;
        ring_push(self.micRing, samples, totalFloats);

        double sumSq = 0.0;
        for (size_t i = 0; i < totalFloats; i++) {
            sumSq += samples[i] * samples[i];
        }
        double rms = sqrt(sumSq / MAX(1.0, (double)totalFloats));
        if (rms > self.maxMicRMS) self.maxMicRMS = rms;
        double meterVal = MIN(1.0, rms * self.micGainFactor * 4.5);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.micMeter.doubleValue = meterVal;
        });
    }

    free(abl);
    if (blockBuf) CFRelease(blockBuf);
}

- (void)stopMicEngine {
    if (self.micSession) {
        [self.micSession stopRunning];
        self.micSession = nil;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        self.micMeter.doubleValue = 0.0;
        self.sysMeter.doubleValue = 0.0;
    });
}

- (void)stopRecording {
    self.isStopping = YES;
    self.recordButton.enabled = NO;
    [self.recordTimer invalidate];
    self.recordTimer = nil;
    [self appendLog:@"Đang dừng và hoàn tất ghi file MP4..."];

    [self stopMicEngine];

    SCStream *stream = self.scStream;
    SCStream *aStream = self.audioStream;
    self.scStream = nil;
    self.audioStream = nil;

    dispatch_group_t stopGroup = dispatch_group_create();
    if (stream) {
        dispatch_group_enter(stopGroup);
        [stream stopCaptureWithCompletionHandler:^(NSError * _Nullable error) {
            if (error) {
                [self appendLog:[NSString stringWithFormat:@"stopCapture(video) note: %@", error.localizedDescription]];
            }
            dispatch_group_leave(stopGroup);
        }];
    }
    if (aStream) {
        dispatch_group_enter(stopGroup);
        [aStream stopCaptureWithCompletionHandler:^(NSError * _Nullable error) {
            if (error) {
                [self appendLog:[NSString stringWithFormat:@"stopCapture(audio) note: %@", error.localizedDescription]];
            }
            dispatch_group_leave(stopGroup);
        }];
    }
    dispatch_group_notify(stopGroup, dispatch_get_main_queue(), ^{
        [self finalizeAssetWriter];
    });
}

- (void)finalizeAssetWriter {
    dispatch_async(self.writerQueue, ^{
        AVAssetWriter *writer = self.assetWriter;
        BOOL started = self.sessionStarted;
        NSURL *outURL = self.lastOutputURL;

        if (!writer || !started || writer.status != AVAssetWriterStatusWriting) {
            NSString *errMsg = writer.error.localizedDescription ?: @"none";
            long statusVal = writer ? (long)writer.status : -1;
            NSUInteger vf = self.videoFrameCount;
            NSUInteger af = self.audioBufferCount;
            NSUInteger mf = self.micCallbackCount;
            if (writer && writer.status == AVAssetWriterStatusWriting) {
                [writer cancelWriting];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [self appendLog:[NSString stringWithFormat:@"Dừng bất thường: started=%d, writerStatus=%ld, error=%@ (video=%lu, sysAudio=%lu, mic=%lu)",
                                 started, statusVal, errMsg, (unsigned long)vf, (unsigned long)af, (unsigned long)mf]];
                [self resetRecordingUIWithSuccess:NO outputURL:nil];
            });
            return;
        }

        [self.videoInput markAsFinished];
        [self.audioInput markAsFinished];

        [writer finishWritingWithCompletionHandler:^{
            BOOL ok = (writer.status == AVAssetWriterStatusCompleted);
            NSError *err = writer.error;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!ok) {
                    [self appendLog:[NSString stringWithFormat:@"Ghi file thất bại: %@", err.localizedDescription ?: @"unknown"]];
                }
                [self resetRecordingUIWithSuccess:ok outputURL:ok ? outURL : nil];
            });
        }];
    });
}

- (void)resetRecordingUIWithSuccess:(BOOL)success outputURL:(nullable NSURL *)outURL {
    self.assetWriter = nil;
    self.videoInput = nil;
    self.audioInput = nil;
    self.sessionStarted = NO;
    self.isRecording = NO;
    self.isStopping = NO;

    self.recordButton.enabled = YES;
    self.recordButton.title = @"● Bắt đầu quay";
    self.windowPopup.enabled = YES;
    self.micDevicePopup.enabled = YES;
    self.resolutionPopup.enabled = YES;
    self.micCheckbox.enabled = YES;
    self.duckCheckbox.enabled = YES;

    if (success && outURL) {
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:outURL.path error:nil];
        double mb = [attrs[NSFileSize] doubleValue] / (1024.0 * 1024.0);
        [self appendLog:[NSString stringWithFormat:@"HOÀN TẤT (%.2f MB | video=%lu, sysAudio=%lu [maxRMS=%.4f], mic=%lu [maxRMS=%.4f])\n  Lưu tại: %@",
                         mb,
                         (unsigned long)self.videoFrameCount,
                         (unsigned long)self.audioBufferCount,
                         self.maxSysRMS,
                         (unsigned long)self.micCallbackCount,
                         self.maxMicRMS,
                         outURL.path]];
        self.openVideoButton.enabled = YES;
        self.airDropButton.enabled = YES;
    } else {
        self.openVideoButton.enabled = NO;
        self.airDropButton.enabled = NO;
    }
}

- (void)onRecordTimerTick:(NSTimer *)timer {
    (void)timer;
    if (!self.recordStartDate) return;
    NSTimeInterval elapsed = [[NSDate date] timeIntervalSinceDate:self.recordStartDate];
    NSInteger sec = (NSInteger)elapsed;
    self.timerLabel.stringValue = [NSString stringWithFormat:@"%02ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
}

#pragma mark - SCStreamOutput & Audio Mixing

- (void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer ofType:(SCStreamOutputType)type {
    (void)stream;
    if (!sampleBuffer || !CMSampleBufferDataIsReady(sampleBuffer)) return;

    if (type == SCStreamOutputTypeScreen) {
        CVImageBufferRef imgBuf = CMSampleBufferGetImageBuffer(sampleBuffer);
        if (!imgBuf) return;

        // Cập nhật mini preview ~8fps khi đang quay (tạo CGImage độc lập để giải phóng ngay CVPixelBuffer của SCStream)
        CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
        if (now - self.lastPreviewUpdateTime >= 0.12) {
            self.lastPreviewUpdateTime = now;
            CIImage *ci = [CIImage imageWithCVPixelBuffer:imgBuf];
            CGImageRef cgImg = [self.previewCIContext createCGImage:ci fromRect:ci.extent];
            if (cgImg) {
                NSImage *nsImg = [[NSImage alloc] initWithCGImage:cgImg size:NSMakeSize(352, 198)];
                CGImageRelease(cgImg);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (self.isRecording) {
                        self.previewImageView.image = nsImg;
                    }
                });
            }
        }

        CFRetain(sampleBuffer);
        dispatch_async(self.writerQueue, ^{
            if (self.assetWriter && !self.isStopping) {
                if (!self.loggedFirstVideoFrame) {
                    self.loggedFirstVideoFrame = YES;
                    size_t w = CVPixelBufferGetWidth(imgBuf);
                    size_t h = CVPixelBufferGetHeight(imgBuf);
                    [self appendLog:[NSString stringWithFormat:@"Video: Nhận frame đầu tiên (%zux%zu)", w, h]];
                }
                CMTime pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
                if (!self.sessionStarted && self.assetWriter.status == AVAssetWriterStatusUnknown) {
                    if ([self.assetWriter startWriting]) {
                        [self.assetWriter startSessionAtSourceTime:pts];
                        self.sessionStarted = YES;
                    } else if (!self.loggedStartWritingFailure) {
                        self.loggedStartWritingFailure = YES;
                        [self appendLog:[NSString stringWithFormat:@"AVAssetWriter startWriting LỖI: %@",
                                         self.assetWriter.error.localizedDescription ?: @"unknown"]];
                    }
                }
                if (self.sessionStarted && self.assetWriter.status == AVAssetWriterStatusWriting && self.videoInput.readyForMoreMediaData) {
                    if ([self.videoInput appendSampleBuffer:sampleBuffer]) {
                        self.videoFrameCount++;
                    } else {
                        [self appendLog:[NSString stringWithFormat:@"videoInput append LỖI: %@",
                                         self.assetWriter.error.localizedDescription ?: @"unknown"]];
                    }
                }
            }
            CFRelease(sampleBuffer);
        });
    } else if (type == SCStreamOutputTypeAudio) {
        if (!self.loggedFirstAudioFrame) {
            self.loggedFirstAudioFrame = YES;
            CMFormatDescriptionRef f = CMSampleBufferGetFormatDescription(sampleBuffer);
            const AudioStreamBasicDescription *asbd = CMAudioFormatDescriptionGetStreamBasicDescription(f);
            [self appendLog:[NSString stringWithFormat:@"System Audio: Nhận buffer đầu tiên (rate=%.0f, ch=%u, flags=0x%x)",
                             asbd ? asbd->mSampleRate : 0, asbd ? (unsigned)asbd->mChannelsPerFrame : 0, asbd ? (unsigned)asbd->mFormatFlags : 0]];
        }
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

    // Lấy AudioBufferList động (hỗ trợ cả non-interleaved 2 buffers hoặc interleaved 1 buffer)
    size_t ablSize = 0;
    CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(sysSample, &ablSize, NULL, 0, NULL, NULL, 0, NULL);
    if (ablSize == 0) return;

    AudioBufferList *abl = (AudioBufferList *)malloc(ablSize);
    CMBlockBufferRef blockBuf = NULL;
    OSStatus status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
        sysSample,
        NULL,
        abl,
        ablSize,
        kCFAllocatorDefault,
        kCFAllocatorDefault,
        kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment,
        &blockBuf);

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

    // Tính RMS của System Audio
    double sysSumSq = 0.0;
    for (size_t i = 0; i < totalFloats; i++) {
        sysSumSq += sysInterleaved[i] * sysInterleaved[i];
    }
    double sysRMS = sqrt(sysSumSq / MAX(1.0, (double)totalFloats));
    if (sysRMS > self.maxSysRMS) self.maxSysRMS = sysRMS;
    double sysMeterVal = MIN(1.0, sysRMS * self.sysGainFactor * 4.5);
    dispatch_async(dispatch_get_main_queue(), ^{
        self.sysMeter.doubleValue = sysMeterVal;
    });

    // Đọc dữ liệu Mic tương ứng & trộn
    float *micInterleaved = (float *)calloc(totalFloats, sizeof(float));
    if (self.enableMicCapture) {
        // Max latency cho mic ring buffer ~120ms = 48000 * 2 * 0.12 = 11520 floats
        ring_pop(self.micRing, micInterleaved, totalFloats, 11520);
    }

    float duckFactor = 1.0f;
    if (self.enableMicCapture && self.enableAutoDucking) {
        double micSumSq = 0.0;
        for (size_t i = 0; i < totalFloats; i++) {
            micSumSq += micInterleaved[i] * micInterleaved[i];
        }
        double micRMS = sqrt(micSumSq / MAX(1.0, (double)totalFloats));
        // Nếu loa đang nói rõ mà mic chỉ thu âm nhỏ hơn hoặc tương đương mức vọng loa -> hạ mic để giảm echo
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

    // Đóng thành CMSampleBufferRef và append vào audioInput
    CMBlockBufferRef outBlock = NULL;
    size_t dataByteSize = totalFloats * sizeof(float);
    OSStatus bbErr = CMBlockBufferCreateWithMemoryBlock(
        kCFAllocatorDefault,
        mixed,
        dataByteSize,
        kCFAllocatorDefault, // giải phóng `mixed` bằng free() khi CMBlockBuffer release
        NULL,
        0,
        dataByteSize,
        0,
        &outBlock);

    if (bbErr != kCMBlockBufferNoErr || !outBlock) {
        free(mixed);
        if (outBlock) CFRelease(outBlock);
        return;
    }

    CMTime pts = CMSampleBufferGetPresentationTimeStamp(sysSample);
    CMSampleBufferRef outSample = NULL;
    OSStatus sbErr = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
        kCFAllocatorDefault,
        outBlock,
        self.mixAudioFormatDesc,
        numFrames,
        pts,
        NULL,
        &outSample);

    CFRelease(outBlock);

    if (sbErr == noErr && outSample) {
        if (self.audioInput.readyForMoreMediaData) {
            if ([self.audioInput appendSampleBuffer:outSample]) {
                self.audioBufferCount++;
            } else {
                [self appendLog:[NSString stringWithFormat:@"audioInput append LỖI: %@",
                                 self.assetWriter.error.localizedDescription ?: @"unknown"]];
            }
        }
        CFRelease(outSample);
    } else {
        [self appendLog:[NSString stringWithFormat:@"CMAudioSampleBufferCreate lỗi: %d", (int)sbErr]];
    }
}

- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    (void)stream;
    if (error && self.isRecording && !self.isStopping) {
        [self appendLog:[NSString stringWithFormat:@"SCStream dừng đột ngột: %@", error.localizedDescription]];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self stopRecording];
        });
    }
}

#pragma mark - Actions After Record

- (void)onOpenLastVideo:(id)sender {
    (void)sender;
    if (self.lastOutputURL) {
        [[NSWorkspace sharedWorkspace] openURL:self.lastOutputURL];
    }
}

- (void)onOpenSaveFolder:(id)sender {
    (void)sender;
    NSArray<NSURL *> *movies = [[NSFileManager defaultManager] URLsForDirectory:NSMoviesDirectory inDomains:NSUserDomainMask];
    NSURL *moviesDir = movies.firstObject ?: [NSURL fileURLWithPath:NSTemporaryDirectory()];
    NSURL *saveDir = [moviesDir URLByAppendingPathComponent:@"SyncPhotoTest" isDirectory:YES];
    [[NSFileManager defaultManager] createDirectoryAtURL:saveDir withIntermediateDirectories:YES attributes:nil error:nil];
    [[NSWorkspace sharedWorkspace] openURL:saveDir];
}

- (void)onAirDropLastVideo:(id)sender {
    (void)sender;
    if (!self.lastOutputURL) return;
    NSSharingService *airDrop = [NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
    if (!airDrop || ![airDrop canPerformWithItems:@[self.lastOutputURL]]) {
        [self appendLog:@"Không mở được AirDrop cho file video."];
        return;
    }
    airDrop.delegate = self;
    [airDrop performWithItems:@[self.lastOutputURL]];
}

- (NSWindow *)sharingService:(NSSharingService *)sharingService
   sourceWindowForShareItems:(NSArray *)items
         sharingContentScope:(NSSharingContentScope *)sharingContentScope {
    (void)sharingService; (void)items;
    if (sharingContentScope) *sharingContentScope = NSSharingContentScopeItem;
    return self.window;
}

- (void)sharingService:(NSSharingService *)sharingService didShareItems:(NSArray *)items {
    (void)sharingService; (void)items;
    [self appendLog:@"Đã đẩy video qua AirDrop sang iPhone."];
}

- (void)sharingService:(NSSharingService *)sharingService didFailToShareItems:(NSArray *)items error:(NSError *)error {
    (void)sharingService; (void)items;
    [self appendLog:[NSString stringWithFormat:@"AirDrop lỗi/huỷ: %@", error.localizedDescription]];
}

@end

int main(int argc, const char * argv[]) {
    (void)argc; (void)argv;
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        AppDelegate *delegate = [[AppDelegate alloc] init];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
