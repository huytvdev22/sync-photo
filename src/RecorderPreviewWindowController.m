#import "RecorderPreviewWindowController.h"
#import "ScreenRecorderService.h"
#import "SyncStore.h"

@interface RecorderPreviewWindowController () <NSWindowDelegate, ScreenRecorderServiceDelegate>

@property (nonatomic, strong) NSPopUpButton *windowPopup;
@property (nonatomic, strong) NSButton *reloadButton;
@property (nonatomic, strong) NSImageView *previewImageView;

@property (nonatomic, strong) NSButton *micCheckbox;
@property (nonatomic, strong) NSPopUpButton *micDevicePopup;
@property (nonatomic, strong) NSButton *duckCheckbox;
@property (nonatomic, strong) NSPopUpButton *resolutionPopup;
@property (nonatomic, strong) NSLevelIndicator *sysMeter;
@property (nonatomic, strong) NSLevelIndicator *micMeter;

@property (nonatomic, strong) NSSlider *sysVolumeSlider;
@property (nonatomic, strong) NSTextField *sysVolumeLabel;
@property (nonatomic, strong) NSSlider *micVolumeSlider;
@property (nonatomic, strong) NSTextField *micVolumeLabel;

@property (nonatomic, strong) NSButton *recordButton;
@property (nonatomic, strong) NSTextField *timerLabel;
@property (nonatomic, strong) NSButton *openVideoButton;
@property (nonatomic, strong) NSButton *openFolderButton;
@property (nonatomic, strong) NSTextField *statusLabel;
@property (nonatomic, strong) NSButton *openPrivacyButton;

@property (nonatomic, strong) NSArray<SCWindow *> *availableWindows;
@property (nonatomic, strong, nullable) SCDisplay *primaryDisplay;
@property (nonatomic, strong) NSArray<AVCaptureDevice *> *availableMics;
@property (nonatomic, strong, nullable) NSTimer *previewTimer;
@property (nonatomic, strong, nullable) NSURL *lastRecordedURL;

@end

@implementation RecorderPreviewWindowController

- (instancetype)init {
    NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 610, 424)
                                                styleMask:(NSWindowStyleMaskTitled |
                                                           NSWindowStyleMaskClosable |
                                                           NSWindowStyleMaskMiniaturizable)
                                                  backing:NSBackingStoreBuffered
                                                    defer:NO];
    win.title = @"Quay cửa sổ FaceTime (Ghi âm 2 chiều)";
    win.level = NSFloatingWindowLevel;
    win.releasedWhenClosed = NO;
    [win center];

    self = [super initWithWindow:win];
    if (self) {
        _availableWindows = @[];
        _availableMics = @[];
        win.delegate = self;
        [self buildUI];
        [self loadSavedSettings];

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(onRecorderDidStartNote:) name:SyncPhotoRecorderDidStartNotification object:nil];
        [nc addObserver:self selector:@selector(onRecorderDidUpdateNote:) name:SyncPhotoRecorderDidUpdateNotification object:nil];
        [nc addObserver:self selector:@selector(onRecorderPreviewNote:) name:SyncPhotoRecorderDidUpdatePreviewNotification object:nil];
        [nc addObserver:self selector:@selector(onRecorderDidFinishNote:) name:SyncPhotoRecorderDidFinishNotification object:nil];
        [nc addObserver:self selector:@selector(onStoreDidChangeNote:) name:SyncStoreDidChangeNotification object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)buildUI {
    NSView *c = self.window.contentView;

    NSTextField *hdr = [NSTextField labelWithString:@"Xem trước & chọn cửa sổ muốn quay (ưu tiên FaceTime, hỗ trợ kéo to/nhỏ thoải mái):"];
    hdr.font = [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    hdr.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:hdr];

    self.windowPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.windowPopup.target = self;
    self.windowPopup.action = @selector(onSelectWindow:);
    self.windowPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.windowPopup];

    self.reloadButton = [NSButton buttonWithTitle:@"Tải lại" target:self action:@selector(onReloadWindows:)];
    self.reloadButton.bezelStyle = NSBezelStyleRounded;
    self.reloadButton.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.reloadButton];

    self.previewImageView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    self.previewImageView.imageScaling = NSImageScaleProportionallyUpOrDown;
    self.previewImageView.wantsLayer = YES;
    self.previewImageView.layer.backgroundColor = [NSColor blackColor].CGColor;
    self.previewImageView.layer.borderColor = [NSColor separatorColor].CGColor;
    self.previewImageView.layer.borderWidth = 1.0;
    self.previewImageView.layer.cornerRadius = 8.0;
    self.previewImageView.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.previewImageView];

    self.micCheckbox = [NSButton checkboxWithTitle:@"Ghi âm Microphone (2 chiều)" target:self action:@selector(onSettingChanged:)];
    self.micCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micCheckbox];

    self.micDevicePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.micDevicePopup.target = self;
    self.micDevicePopup.action = @selector(onSettingChanged:);
    self.micDevicePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micDevicePopup];

    self.duckCheckbox = [NSButton checkboxWithTitle:@"Auto-Ducking giảm vang loa ngoài" target:self action:@selector(onSettingChanged:)];
    self.duckCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.duckCheckbox];

    self.resolutionPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.resolutionPopup addItemsWithTitles:@[
        @"Tự động theo cửa sổ (720p)",
        @"Tự động theo cửa sổ (1080p)",
        @"Cố định Ngang 16:9 (1280x720)",
        @"Cố định Dọc 9:16 (720x1280)"
    ]];
    self.resolutionPopup.target = self;
    self.resolutionPopup.action = @selector(onSettingChanged:);
    self.resolutionPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.resolutionPopup];

    NSTextField *sysLbl = [NSTextField labelWithString:@"Loa (App):"];
    sysLbl.font = [NSFont systemFontOfSize:11];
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
    micLbl.font = [NSFont systemFontOfSize:11];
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

    // Volume sliders
    NSTextField *sysVolTitle = [NSTextField labelWithString:@"Âm lượng App:"];
    sysVolTitle.font = [NSFont systemFontOfSize:11.5];
    sysVolTitle.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:sysVolTitle];

    self.sysVolumeSlider = [NSSlider sliderWithValue:100.0 minValue:0.0 maxValue:200.0 target:self action:@selector(onVolumeSliderChanged:)];
    self.sysVolumeSlider.continuous = YES;
    self.sysVolumeSlider.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.sysVolumeSlider];

    self.sysVolumeLabel = [NSTextField labelWithString:@"100%"];
    self.sysVolumeLabel.font = [NSFont monospacedDigitSystemFontOfSize:11.5 weight:NSFontWeightMedium];
    self.sysVolumeLabel.alignment = NSTextAlignmentRight;
    self.sysVolumeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.sysVolumeLabel];

    NSTextField *micVolTitle = [NSTextField labelWithString:@"Âm lượng Mic:"];
    micVolTitle.font = [NSFont systemFontOfSize:11.5];
    micVolTitle.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:micVolTitle];

    self.micVolumeSlider = [NSSlider sliderWithValue:100.0 minValue:0.0 maxValue:200.0 target:self action:@selector(onVolumeSliderChanged:)];
    self.micVolumeSlider.continuous = YES;
    self.micVolumeSlider.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micVolumeSlider];

    self.micVolumeLabel = [NSTextField labelWithString:@"100%"];
    self.micVolumeLabel.font = [NSFont monospacedDigitSystemFontOfSize:11.5 weight:NSFontWeightMedium];
    self.micVolumeLabel.alignment = NSTextAlignmentRight;
    self.micVolumeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.micVolumeLabel];

    // Bottom bar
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

    self.openFolderButton = [NSButton buttonWithTitle:@"Thư mục lưu" target:self action:@selector(onOpenRecordingsFolder:)];
    self.openFolderButton.bezelStyle = NSBezelStyleRounded;
    self.openFolderButton.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.openFolderButton];

    self.openPrivacyButton = [NSButton buttonWithTitle:@"Mở Quyền Quay Màn Hình" target:self action:@selector(onOpenScreenPrivacy:)];
    self.openPrivacyButton.bezelStyle = NSBezelStyleRounded;
    self.openPrivacyButton.hidden = YES;
    self.openPrivacyButton.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.openPrivacyButton];

    self.statusLabel = [NSTextField labelWithString:@"Sẵn sàng quay"];
    self.statusLabel.font = [NSFont systemFontOfSize:11];
    self.statusLabel.textColor = [NSColor secondaryLabelColor];
    self.statusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [c addSubview:self.statusLabel];

    [NSLayoutConstraint activateConstraints:@[
        [hdr.topAnchor constraintEqualToAnchor:c.topAnchor constant:14],
        [hdr.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [hdr.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [self.windowPopup.topAnchor constraintEqualToAnchor:hdr.bottomAnchor constant:8],
        [self.windowPopup.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [self.windowPopup.trailingAnchor constraintEqualToAnchor:self.reloadButton.leadingAnchor constant:-8],

        [self.reloadButton.centerYAnchor constraintEqualToAnchor:self.windowPopup.centerYAnchor],
        [self.reloadButton.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],
        [self.reloadButton.widthAnchor constraintEqualToConstant:72],

        [self.previewImageView.topAnchor constraintEqualToAnchor:self.windowPopup.bottomAnchor constant:12],
        [self.previewImageView.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [self.previewImageView.widthAnchor constraintEqualToConstant:320],
        [self.previewImageView.heightAnchor constraintEqualToConstant:180],

        [self.micCheckbox.topAnchor constraintEqualToAnchor:self.previewImageView.topAnchor],
        [self.micCheckbox.leadingAnchor constraintEqualToAnchor:self.previewImageView.trailingAnchor constant:14],
        [self.micCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:c.trailingAnchor constant:-16],

        [self.micDevicePopup.topAnchor constraintEqualToAnchor:self.micCheckbox.bottomAnchor constant:6],
        [self.micDevicePopup.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [self.micDevicePopup.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [self.duckCheckbox.topAnchor constraintEqualToAnchor:self.micDevicePopup.bottomAnchor constant:8],
        [self.duckCheckbox.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [self.duckCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:c.trailingAnchor constant:-16],

        [self.resolutionPopup.topAnchor constraintEqualToAnchor:self.duckCheckbox.bottomAnchor constant:10],
        [self.resolutionPopup.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [self.resolutionPopup.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [sysLbl.topAnchor constraintEqualToAnchor:self.resolutionPopup.bottomAnchor constant:12],
        [sysLbl.leadingAnchor constraintEqualToAnchor:self.micCheckbox.leadingAnchor],
        [sysLbl.widthAnchor constraintEqualToConstant:60],

        [self.sysMeter.centerYAnchor constraintEqualToAnchor:sysLbl.centerYAnchor],
        [self.sysMeter.leadingAnchor constraintEqualToAnchor:sysLbl.trailingAnchor constant:6],
        [self.sysMeter.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [micLbl.topAnchor constraintEqualToAnchor:sysLbl.bottomAnchor constant:8],
        [micLbl.leadingAnchor constraintEqualToAnchor:sysLbl.leadingAnchor],
        [micLbl.widthAnchor constraintEqualToConstant:60],

        [self.micMeter.centerYAnchor constraintEqualToAnchor:micLbl.centerYAnchor],
        [self.micMeter.leadingAnchor constraintEqualToAnchor:micLbl.trailingAnchor constant:6],
        [self.micMeter.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [sysVolTitle.topAnchor constraintEqualToAnchor:self.previewImageView.bottomAnchor constant:12],
        [sysVolTitle.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [sysVolTitle.widthAnchor constraintEqualToConstant:92],

        [self.sysVolumeSlider.centerYAnchor constraintEqualToAnchor:sysVolTitle.centerYAnchor],
        [self.sysVolumeSlider.leadingAnchor constraintEqualToAnchor:sysVolTitle.trailingAnchor constant:6],
        [self.sysVolumeSlider.trailingAnchor constraintEqualToAnchor:self.sysVolumeLabel.leadingAnchor constant:-6],

        [self.sysVolumeLabel.centerYAnchor constraintEqualToAnchor:sysVolTitle.centerYAnchor],
        [self.sysVolumeLabel.trailingAnchor constraintEqualToAnchor:self.previewImageView.trailingAnchor],
        [self.sysVolumeLabel.widthAnchor constraintEqualToConstant:40],

        [micVolTitle.topAnchor constraintEqualToAnchor:sysVolTitle.bottomAnchor constant:8],
        [micVolTitle.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [micVolTitle.widthAnchor constraintEqualToConstant:92],

        [self.micVolumeSlider.centerYAnchor constraintEqualToAnchor:micVolTitle.centerYAnchor],
        [self.micVolumeSlider.leadingAnchor constraintEqualToAnchor:micVolTitle.trailingAnchor constant:6],
        [self.micVolumeSlider.trailingAnchor constraintEqualToAnchor:self.micVolumeLabel.leadingAnchor constant:-6],

        [self.micVolumeLabel.centerYAnchor constraintEqualToAnchor:micVolTitle.centerYAnchor],
        [self.micVolumeLabel.trailingAnchor constraintEqualToAnchor:self.previewImageView.trailingAnchor],
        [self.micVolumeLabel.widthAnchor constraintEqualToConstant:40],

        [self.recordButton.topAnchor constraintEqualToAnchor:micVolTitle.bottomAnchor constant:16],
        [self.recordButton.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],

        [self.timerLabel.centerYAnchor constraintEqualToAnchor:self.recordButton.centerYAnchor],
        [self.timerLabel.leadingAnchor constraintEqualToAnchor:self.recordButton.trailingAnchor constant:10],

        [self.openVideoButton.centerYAnchor constraintEqualToAnchor:self.recordButton.centerYAnchor],
        [self.openVideoButton.leadingAnchor constraintEqualToAnchor:self.timerLabel.trailingAnchor constant:14],

        [self.openFolderButton.centerYAnchor constraintEqualToAnchor:self.recordButton.centerYAnchor],
        [self.openFolderButton.leadingAnchor constraintEqualToAnchor:self.openVideoButton.trailingAnchor constant:8],

        [self.openPrivacyButton.centerYAnchor constraintEqualToAnchor:self.statusLabel.centerYAnchor],
        [self.openPrivacyButton.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-16],

        [self.statusLabel.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:16],
        [self.statusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.openPrivacyButton.leadingAnchor constant:-8],
        [self.statusLabel.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-12],
    ]];
}

- (void)loadSavedSettings {
    SyncStore *store = [SyncStore sharedStore];
    self.micCheckbox.state = store.recEnableMic ? NSControlStateValueOn : NSControlStateValueOff;
    self.duckCheckbox.state = store.recAutoDucking ? NSControlStateValueOn : NSControlStateValueOff;
    NSInteger modeIdx = MAX(0, MIN(3, store.recFrameMode));
    [self.resolutionPopup selectItemAtIndex:modeIdx];

    double sysPct = round(store.recSysVolume * 100.0);
    double micPct = round(store.recMicVolume * 100.0);
    self.sysVolumeSlider.doubleValue = sysPct;
    self.micVolumeSlider.doubleValue = micPct;
    self.sysVolumeLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)sysPct];
    self.micVolumeLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)micPct];

    [ScreenRecorderService sharedService].sysGainFactor = store.recSysVolume;
    [ScreenRecorderService sharedService].micGainFactor = store.recMicVolume;
}

- (void)showAndRefresh {
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    if (self.lastRecordedURL) {
        BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:self.lastRecordedURL.path];
        self.openVideoButton.enabled = exists;
        if (!exists) self.lastRecordedURL = nil;
    }

    if ([ScreenRecorderService sharedService].isRecording) {
        [self syncStateFromRecorderService];
    } else {
        [self refreshSources];
        [self startPreviewTimer];
    }
}

- (void)syncStateFromRecorderService {
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    if (rec.isRecording) {
        self.recordButton.enabled = !rec.isStopping;
        self.recordButton.title = rec.isStopping ? @"Đang lưu..." : @"■ Dừng quay";
        self.windowPopup.enabled = NO;
        self.reloadButton.enabled = NO;
        self.micCheckbox.enabled = NO;
        self.micDevicePopup.enabled = NO;
        self.duckCheckbox.enabled = NO;
        self.resolutionPopup.enabled = NO;
        self.openVideoButton.enabled = NO;
        NSInteger sec = (NSInteger)rec.elapsedSeconds;
        self.timerLabel.stringValue = [NSString stringWithFormat:@"%02ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
        self.sysMeter.doubleValue = rec.currentSysLevel;
        self.micMeter.doubleValue = rec.currentMicLevel;
        self.statusLabel.stringValue = rec.isStopping ? @"Đang lưu video MP4..." : @"Đang quay (kéo slider để chỉnh âm lượng)...";
    }
}

- (void)onStoreDidChangeNote:(NSNotification *)note {
    (void)note;
    [self loadSavedSettings];
}

- (void)onRecorderDidStartNote:(NSNotification *)note {
    (void)note;
    [self recorderDidStart];
}

- (void)onRecorderDidUpdateNote:(NSNotification *)note {
    (void)note;
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    if (rec.isRecording) {
        [self recorderDidUpdateElapsed:rec.elapsedSeconds sysLevel:rec.currentSysLevel micLevel:rec.currentMicLevel];
    }
}

- (void)onRecorderPreviewNote:(NSNotification *)note {
    NSImage *img = note.userInfo[@"image"];
    if (img) {
        [self recorderDidUpdatePreviewImage:img];
    }
}

- (void)onRecorderDidFinishNote:(NSNotification *)note {
    NSURL *fileURL = note.userInfo[@"fileURL"];
    NSError *err = note.userInfo[@"error"];
    [self recorderDidFinishWithFileURL:fileURL error:err];
}

- (void)windowWillClose:(NSNotification *)notification {
    (void)notification;
    [self stopPreviewTimer];
}

- (void)startPreviewTimer {
    if (self.previewTimer) return;
    self.previewTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                         target:self
                                                       selector:@selector(onPreviewTimer:)
                                                       userInfo:nil
                                                        repeats:YES];
}

- (void)stopPreviewTimer {
    [self.previewTimer invalidate];
    self.previewTimer = nil;
}

- (void)refreshSources {
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];

    // Refresh mics
    self.availableMics = [rec availableMicrophones];
    [self.micDevicePopup removeAllItems];
    if (self.availableMics.count == 0) {
        [self.micDevicePopup addItemWithTitle:@"(Không thấy Microphone)"];
    } else {
        NSString *savedID = [SyncStore sharedStore].recPreferredMicID;
        NSInteger selectIdx = 0;
        for (NSUInteger i = 0; i < self.availableMics.count; i++) {
            AVCaptureDevice *d = self.availableMics[i];
            [self.micDevicePopup addItemWithTitle:[NSString stringWithFormat:@"Mic: %@", d.localizedName]];
            if (savedID && [d.uniqueID isEqualToString:savedID]) {
                selectIdx = (NSInteger)i;
            } else if (!savedID && ([d.localizedName containsString:@"MacBook"] || [d.localizedName containsString:@"Built-in"])) {
                selectIdx = (NSInteger)i;
            }
        }
        [self.micDevicePopup selectItemAtIndex:selectIdx];
    }

    // Refresh windows
    __weak typeof(self) weakSelf = self;
    [rec fetchShareableWindowsWithCompletion:^(NSArray<SCWindow *> *windows, SCDisplay * _Nullable primaryDisplay, NSError * _Nullable error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        if (error) {
            strongSelf.availableWindows = @[];
            strongSelf.primaryDisplay = nil;
            [strongSelf.windowPopup removeAllItems];
            [strongSelf.windowPopup addItemWithTitle:@"(Chưa có quyền Quay Màn Hình)"];
            strongSelf.previewImageView.image = nil;
            strongSelf.openPrivacyButton.hidden = NO;
            strongSelf.statusLabel.stringValue = @"Cấp quyền Screen & System Audio Recording rồi bấm Tải lại.";
            strongSelf.recordButton.enabled = NO;
            return;
        }

        strongSelf.openPrivacyButton.hidden = YES;
        strongSelf.primaryDisplay = primaryDisplay;
        strongSelf.availableWindows = windows;
        [strongSelf.windowPopup removeAllItems];

        if (windows.count == 0) {
            [strongSelf.windowPopup addItemWithTitle:@"(Không có cửa sổ nào đang mở)"];
            strongSelf.previewImageView.image = nil;
            strongSelf.recordButton.enabled = NO;
            strongSelf.statusLabel.stringValue = @"Hãy mở FaceTime hoặc 1 cửa sổ bất kỳ.";
            return;
        }

        for (SCWindow *w in windows) {
            NSString *appName = w.owningApplication.applicationName ?: @"App";
            NSString *title = w.title.length > 0 ? w.title : @"(Không tiêu đề)";
            [strongSelf.windowPopup addItemWithTitle:[NSString stringWithFormat:@"[%@] %@ (%.0fx%.0f)",
                                                      appName, title, w.frame.size.width, w.frame.size.height]];
        }
        strongSelf.recordButton.enabled = YES;
        [strongSelf updateReadyStatusLabel];
        [strongSelf capturePreviewSnapshot];
    }];
}

- (SyncPhotoRecorderFrameMode)selectedFrameMode {
    NSInteger idx = self.resolutionPopup.indexOfSelectedItem;
    if (idx < 0 || idx > 3) return SyncPhotoRecorderFrameModeAuto720p;
    return (SyncPhotoRecorderFrameMode)idx;
}

- (void)updateReadyStatusLabel {
    SCWindow *win = [self selectedWindow];
    if (!win || [ScreenRecorderService sharedService].isRecording) return;
    CGSize sz = [ScreenRecorderService outputSizeForWindow:win frameMode:[self selectedFrameMode]];
    NSString *orient = (sz.height > sz.width) ? @"Dọc" : @"Ngang";
    self.statusLabel.stringValue = [NSString stringWithFormat:@"Sẵn sàng quay (%.0fx%.0f · %@)", sz.width, sz.height, orient];
}

- (nullable SCWindow *)selectedWindow {
    NSInteger idx = self.windowPopup.indexOfSelectedItem;
    if (idx < 0 || (NSUInteger)idx >= self.availableWindows.count) return nil;
    return self.availableWindows[(NSUInteger)idx];
}

- (nullable AVCaptureDevice *)selectedMic {
    NSInteger idx = self.micDevicePopup.indexOfSelectedItem;
    if (idx < 0 || (NSUInteger)idx >= self.availableMics.count) return nil;
    return self.availableMics[(NSUInteger)idx];
}

- (void)capturePreviewSnapshot {
    SCWindow *win = [self selectedWindow];
    if (!win || [ScreenRecorderService sharedService].isRecording) return;

    __weak typeof(self) weakSelf = self;
    [[ScreenRecorderService sharedService] capturePreviewForWindow:win
                                                         frameMode:[self selectedFrameMode]
                                                        completion:^(NSImage * _Nullable image) {
        if (image && ![ScreenRecorderService sharedService].isRecording) {
            weakSelf.previewImageView.image = image;
        }
    }];
}

#pragma mark - UI Actions

- (void)onReloadWindows:(id)sender {
    (void)sender;
    [self refreshSources];
}

- (void)onSelectWindow:(id)sender {
    (void)sender;
    [self updateReadyStatusLabel];
    [self capturePreviewSnapshot];
}

- (void)onPreviewTimer:(NSTimer *)timer {
    (void)timer;
    if (self.window.isVisible && ![ScreenRecorderService sharedService].isRecording) {
        [self capturePreviewSnapshot];
    }
}

- (void)onSettingChanged:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    store.recEnableMic = (self.micCheckbox.state == NSControlStateValueOn);
    store.recAutoDucking = (self.duckCheckbox.state == NSControlStateValueOn);
    store.recFrameMode = (NSInteger)[self selectedFrameMode];
    store.recResolution1080p = (store.recFrameMode == SyncPhotoRecorderFrameModeAuto1080p);
    AVCaptureDevice *mic = [self selectedMic];
    if (mic) {
        store.recPreferredMicID = mic.uniqueID;
    }
    [store save];
    [self updateReadyStatusLabel];
    [self capturePreviewSnapshot];
}

- (void)onVolumeSliderChanged:(id)sender {
    (void)sender;
    NSInteger sysPct = (NSInteger)llround(self.sysVolumeSlider.doubleValue);
    NSInteger micPct = (NSInteger)llround(self.micVolumeSlider.doubleValue);
    float sysFactor = (float)sysPct / 100.0f;
    float micFactor = (float)micPct / 100.0f;

    self.sysVolumeLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)sysPct];
    self.micVolumeLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)micPct];

    [ScreenRecorderService sharedService].sysGainFactor = sysFactor;
    [ScreenRecorderService sharedService].micGainFactor = micFactor;

    SyncStore *store = [SyncStore sharedStore];
    store.recSysVolume = sysFactor;
    store.recMicVolume = micFactor;
    [store save];
}

- (void)onToggleRecord:(id)sender {
    (void)sender;
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    if (rec.isStopping) return;

    if (rec.isRecording) {
        self.recordButton.enabled = NO;
        self.statusLabel.stringValue = @"Đang lưu video MP4...";
        [rec stopRecording];
        return;
    }

    SCWindow *win = [self selectedWindow];
    if (!win) {
        self.statusLabel.stringValue = @"Hãy chọn cửa sổ hợp lệ trước khi quay.";
        return;
    }

    [self onSettingChanged:nil];
    self.recordButton.enabled = NO;
    self.statusLabel.stringValue = @"Đang khởi động quay...";

    [rec startRecordingWindow:win
                      display:self.primaryDisplay
                    micDevice:[self selectedMic]
                    enableMic:(self.micCheckbox.state == NSControlStateValueOn)
                  autoDucking:(self.duckCheckbox.state == NSControlStateValueOn)
                    frameMode:[self selectedFrameMode]];
}

- (void)onOpenLastVideo:(id)sender {
    (void)sender;
    if (self.lastRecordedURL && [[NSFileManager defaultManager] fileExistsAtPath:self.lastRecordedURL.path]) {
        [[NSWorkspace sharedWorkspace] openURL:self.lastRecordedURL];
    } else {
        self.openVideoButton.enabled = NO;
        self.statusLabel.stringValue = @"File video này đã được xoá.";
    }
}

- (void)onOpenRecordingsFolder:(id)sender {
    (void)sender;
    [[NSWorkspace sharedWorkspace] openURL:[[SyncStore sharedStore] recordingsDirectoryURL]];
}

- (void)onOpenScreenPrivacy:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"];
    if (url) {
        [[NSWorkspace sharedWorkspace] openURL:url];
    }
}

#pragma mark - ScreenRecorderServiceDelegate

- (void)recorderDidStart {
    self.recordButton.enabled = YES;
    self.recordButton.title = @"■ Dừng quay";
    self.windowPopup.enabled = NO;
    self.reloadButton.enabled = NO;
    self.micCheckbox.enabled = NO;
    self.micDevicePopup.enabled = NO;
    self.duckCheckbox.enabled = NO;
    self.resolutionPopup.enabled = NO;
    self.openVideoButton.enabled = NO;
    self.timerLabel.stringValue = @"00:00";
    self.statusLabel.stringValue = @"Đang quay (kéo slider để chỉnh âm lượng)...";
    [self.delegate recorderWindowDidStartRecording];
}

- (void)recorderDidUpdateElapsed:(NSTimeInterval)elapsed sysLevel:(double)sysLevel micLevel:(double)micLevel {
    NSInteger sec = (NSInteger)elapsed;
    self.timerLabel.stringValue = [NSString stringWithFormat:@"%02ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
    self.sysMeter.doubleValue = sysLevel;
    self.micMeter.doubleValue = micLevel;
    [self.delegate recorderWindowDidUpdateElapsed:elapsed];
}

- (void)recorderDidUpdatePreviewImage:(NSImage *)image {
    self.previewImageView.image = image;
}

- (void)recorderDidFinishWithFileURL:(nullable NSURL *)fileURL error:(nullable NSError *)error {
    self.recordButton.enabled = YES;
    self.recordButton.title = @"● Bắt đầu quay";
    self.windowPopup.enabled = YES;
    self.reloadButton.enabled = YES;
    self.micCheckbox.enabled = YES;
    self.micDevicePopup.enabled = YES;
    self.duckCheckbox.enabled = YES;
    self.resolutionPopup.enabled = YES;
    self.sysMeter.doubleValue = 0.0;
    self.micMeter.doubleValue = 0.0;

    if (fileURL) {
        self.lastRecordedURL = fileURL;
        self.openVideoButton.enabled = YES;
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:fileURL.path error:nil];
        double mb = [attrs[NSFileSize] doubleValue] / (1024.0 * 1024.0);
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Đã lưu %@ (%.1f MB)", fileURL.lastPathComponent, mb];
    } else if (error) {
        self.openVideoButton.enabled = (self.lastRecordedURL != nil);
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Lỗi: %@", error.localizedDescription];
    } else {
        self.openVideoButton.enabled = (self.lastRecordedURL != nil);
        self.statusLabel.stringValue = @"Sẵn sàng quay";
    }

    [self.delegate recorderWindowDidFinishWithFileURL:fileURL error:error];
}

@end
