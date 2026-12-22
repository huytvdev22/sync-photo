#import "MainRecorderViewController.h"
#import "ScreenRecorderService.h"
#import "SyncStore.h"
#import "SyncTheme.h"

@interface MainRecorderViewController ()

@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@property (nonatomic, strong) NSButton *reloadButton;
@property (nonatomic, strong) NSButton *popOutButton;
@property (nonatomic, strong) NSPopUpButton *windowPopup;

@property (nonatomic, strong) NSView *previewFrameView;
@property (nonatomic, strong) NSImageView *previewImageView;
@property (nonatomic, strong) NSTextField *previewMetaLabel;

@property (nonatomic, strong) NSView *controlsCard;
@property (nonatomic, strong) NSTextField *frameLabel;
@property (nonatomic, strong) NSPopUpButton *resolutionPopup;
@property (nonatomic, strong) NSButton *micCheckbox;
@property (nonatomic, strong) NSPopUpButton *micDevicePopup;
@property (nonatomic, strong) NSButton *duckCheckbox;

@property (nonatomic, strong) NSLevelIndicator *sysMeter;
@property (nonatomic, strong) NSLevelIndicator *micMeter;
@property (nonatomic, strong) NSSlider *sysVolumeSlider;
@property (nonatomic, strong) NSTextField *sysVolumeLabel;
@property (nonatomic, strong) NSSlider *micVolumeSlider;
@property (nonatomic, strong) NSTextField *micVolumeLabel;

@property (nonatomic, strong) NSView *bottomCard;
@property (nonatomic, strong) SyncPillButton *recordButton;
@property (nonatomic, strong) NSTextField *timerLabel;
@property (nonatomic, strong) NSButton *openVideoButton;
@property (nonatomic, strong) NSButton *openFolderButton;
@property (nonatomic, strong) NSButton *openPrivacyButton;
@property (nonatomic, strong) NSTextField *statusLabel;

@property (nonatomic, strong) NSArray<SCWindow *> *availableWindows;
@property (nonatomic, strong, nullable) SCDisplay *primaryDisplay;
@property (nonatomic, strong) NSArray<AVCaptureDevice *> *availableMics;
@property (nonatomic, strong, nullable) NSTimer *previewTimer;
@property (nonatomic, assign) BOOL isTabVisible;
@property (nonatomic, assign) BOOL isSyncingFromStore;

@end

@implementation MainRecorderViewController

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 640, 540)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.availableWindows = @[];
    self.availableMics = @[];
    [self buildUI];
    [self loadSettingsFromStore];
    [self syncRecorderStateUI];

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(onRecorderDidStart:) name:SyncPhotoRecorderDidStartNotification object:nil];
    [nc addObserver:self selector:@selector(onRecorderDidUpdate:) name:SyncPhotoRecorderDidUpdateNotification object:nil];
    [nc addObserver:self selector:@selector(onRecorderPreviewUpdated:) name:SyncPhotoRecorderDidUpdatePreviewNotification object:nil];
    [nc addObserver:self selector:@selector(onRecorderDidFinish:) name:SyncPhotoRecorderDidFinishNotification object:nil];
    [nc addObserver:self selector:@selector(onStoreDidChange:) name:SyncStoreDidChangeNotification object:nil];
}

- (void)dealloc {
    [self stopPreviewTimer];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)buildUI {
    NSView *root = self.view;

    self.titleLabel = [NSTextField labelWithString:@"Quay FaceTime"];
    self.titleLabel.font = [NSFont systemFontOfSize:22 weight:NSFontWeightBold];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.titleLabel];

    self.subtitleLabel = [NSTextField labelWithString:@"Ghi cửa sổ cuộc gọi kèm âm thanh 2 chiều (tự đổi Dọc / Ngang)"];
    self.subtitleLabel.font = [NSFont systemFontOfSize:12];
    self.subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.subtitleLabel];

    self.reloadButton = [NSButton buttonWithTitle:@"Tải lại" target:self action:@selector(onReloadWindows:)];
    self.reloadButton.bezelStyle = NSBezelStyleRounded;
    self.reloadButton.controlSize = NSControlSizeSmall;
    self.reloadButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.reloadButton];

    self.popOutButton = [NSButton buttonWithTitle:@"Tách cửa sổ mini" target:self action:@selector(onPopOutMini:)];
    self.popOutButton.bezelStyle = NSBezelStyleRounded;
    self.popOutButton.controlSize = NSControlSizeSmall;
    self.popOutButton.toolTip = @"Mở cửa sổ nhỏ nổi gọn ở góc màn hình khi đang gọi FaceTime";
    self.popOutButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.popOutButton];

    self.windowPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.windowPopup.target = self;
    self.windowPopup.action = @selector(onSelectWindow:);
    self.windowPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.windowPopup];

    // Preview box bên trái
    self.previewFrameView = [[NSView alloc] initWithFrame:NSZeroRect];
    self.previewFrameView.wantsLayer = YES;
    self.previewFrameView.layer.cornerRadius = 12.0;
    self.previewFrameView.layer.backgroundColor = [NSColor colorWithWhite:0.04 alpha:1.0].CGColor;
    self.previewFrameView.layer.borderWidth = 1.0;
    self.previewFrameView.layer.borderColor = [SyncTheme borderColor].CGColor;
    self.previewFrameView.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.previewFrameView];

    self.previewImageView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    self.previewImageView.imageScaling = NSImageScaleProportionallyUpOrDown;
    self.previewImageView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.previewFrameView addSubview:self.previewImageView];

    self.previewMetaLabel = [NSTextField labelWithString:@"Chưa chọn cửa sổ"];
    self.previewMetaLabel.font = [NSFont monospacedDigitSystemFontOfSize:10.5 weight:NSFontWeightMedium];
    self.previewMetaLabel.textColor = [NSColor whiteColor];
    self.previewMetaLabel.wantsLayer = YES;
    self.previewMetaLabel.layer.backgroundColor = [NSColor colorWithWhite:0.0 alpha:0.65].CGColor;
    self.previewMetaLabel.layer.cornerRadius = 5.0;
    self.previewMetaLabel.layer.masksToBounds = YES;
    self.previewMetaLabel.alignment = NSTextAlignmentCenter;
    self.previewMetaLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.previewFrameView addSubview:self.previewMetaLabel];

    // Controls card bên phải
    self.controlsCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.controlsCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.controlsCard cornerRadius:12.0];
    [root addSubview:self.controlsCard];

    self.frameLabel = [NSTextField labelWithString:@"Khung hình xuất"];
    self.frameLabel.font = [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold];
    self.frameLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.frameLabel];

    self.resolutionPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.resolutionPopup addItemsWithTitles:@[
        @"Tự động theo cửa sổ (720p)",
        @"Tự động theo cửa sổ (1080p)",
        @"Cố định Ngang 16:9",
        @"Cố định Dọc 9:16"
    ]];
    self.resolutionPopup.controlSize = NSControlSizeSmall;
    self.resolutionPopup.target = self;
    self.resolutionPopup.action = @selector(onSettingChanged:);
    self.resolutionPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.resolutionPopup];

    self.micCheckbox = [NSButton checkboxWithTitle:@"Ghi âm Microphone (2 chiều)" target:self action:@selector(onSettingChanged:)];
    self.micCheckbox.font = [NSFont systemFontOfSize:12];
    self.micCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micCheckbox];

    self.micDevicePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.micDevicePopup.controlSize = NSControlSizeSmall;
    self.micDevicePopup.target = self;
    self.micDevicePopup.action = @selector(onSettingChanged:);
    self.micDevicePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micDevicePopup];

    self.duckCheckbox = [NSButton checkboxWithTitle:@"Auto-Ducking giảm vang loa ngoài" target:self action:@selector(onSettingChanged:)];
    self.duckCheckbox.font = [NSFont systemFontOfSize:11.5];
    self.duckCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.duckCheckbox];

    NSTextField *sysLbl = [NSTextField labelWithString:@"Âm lượng App"];
    sysLbl.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
    sysLbl.textColor = [SyncTheme secondaryTextColor];
    sysLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:sysLbl];

    self.sysVolumeLabel = [NSTextField labelWithString:@"100%"];
    self.sysVolumeLabel.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightSemibold];
    self.sysVolumeLabel.alignment = NSTextAlignmentRight;
    self.sysVolumeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.sysVolumeLabel];

    self.sysVolumeSlider = [NSSlider sliderWithValue:100.0 minValue:0.0 maxValue:200.0 target:self action:@selector(onVolumeSliderChanged:)];
    self.sysVolumeSlider.continuous = YES;
    self.sysVolumeSlider.controlSize = NSControlSizeSmall;
    self.sysVolumeSlider.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.sysVolumeSlider];

    self.sysMeter = [[NSLevelIndicator alloc] initWithFrame:NSZeroRect];
    self.sysMeter.minValue = 0.0;
    self.sysMeter.maxValue = 1.0;
    self.sysMeter.warningValue = 0.7;
    self.sysMeter.criticalValue = 0.9;
    self.sysMeter.levelIndicatorStyle = NSLevelIndicatorStyleContinuousCapacity;
    self.sysMeter.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.sysMeter];

    NSTextField *micLbl = [NSTextField labelWithString:@"Âm lượng Mic"];
    micLbl.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
    micLbl.textColor = [SyncTheme secondaryTextColor];
    micLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:micLbl];

    self.micVolumeLabel = [NSTextField labelWithString:@"100%"];
    self.micVolumeLabel.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightSemibold];
    self.micVolumeLabel.alignment = NSTextAlignmentRight;
    self.micVolumeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micVolumeLabel];

    self.micVolumeSlider = [NSSlider sliderWithValue:100.0 minValue:0.0 maxValue:200.0 target:self action:@selector(onVolumeSliderChanged:)];
    self.micVolumeSlider.continuous = YES;
    self.micVolumeSlider.controlSize = NSControlSizeSmall;
    self.micVolumeSlider.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micVolumeSlider];

    self.micMeter = [[NSLevelIndicator alloc] initWithFrame:NSZeroRect];
    self.micMeter.minValue = 0.0;
    self.micMeter.maxValue = 1.0;
    self.micMeter.warningValue = 0.7;
    self.micMeter.criticalValue = 0.9;
    self.micMeter.levelIndicatorStyle = NSLevelIndicatorStyleContinuousCapacity;
    self.micMeter.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micMeter];

    // Bottom bar
    self.bottomCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.bottomCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.bottomCard cornerRadius:12.0];
    [root addSubview:self.bottomCard];

    self.recordButton = [SyncPillButton buttonWithTitle:@"● Bắt đầu quay"
                                                  style:SyncPillButtonStylePrimary
                                                 target:self
                                                 action:@selector(onToggleRecord:)];
    [self.bottomCard addSubview:self.recordButton];

    self.timerLabel = [NSTextField labelWithString:@"00:00"];
    self.timerLabel.font = [NSFont monospacedDigitSystemFontOfSize:16 weight:NSFontWeightSemibold];
    self.timerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.bottomCard addSubview:self.timerLabel];

    self.openVideoButton = [NSButton buttonWithTitle:@"Mở video vừa quay" target:self action:@selector(onOpenLastVideo:)];
    self.openVideoButton.bezelStyle = NSBezelStyleRounded;
    self.openVideoButton.controlSize = NSControlSizeSmall;
    self.openVideoButton.enabled = NO;
    self.openVideoButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.bottomCard addSubview:self.openVideoButton];

    self.openFolderButton = [NSButton buttonWithTitle:@"Thư mục lưu" target:self action:@selector(onOpenRecordingsFolder:)];
    self.openFolderButton.bezelStyle = NSBezelStyleRounded;
    self.openFolderButton.controlSize = NSControlSizeSmall;
    self.openFolderButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.bottomCard addSubview:self.openFolderButton];

    self.statusLabel = [NSTextField labelWithString:@"Sẵn sàng quay"];
    self.statusLabel.font = [NSFont systemFontOfSize:11.5];
    self.statusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.statusLabel];

    self.openPrivacyButton = [NSButton buttonWithTitle:@"Mở Quyền Quay Màn Hình" target:self action:@selector(onOpenScreenPrivacy:)];
    self.openPrivacyButton.bezelStyle = NSBezelStyleRounded;
    self.openPrivacyButton.controlSize = NSControlSizeSmall;
    self.openPrivacyButton.hidden = YES;
    self.openPrivacyButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.openPrivacyButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.titleLabel.topAnchor constraintEqualToAnchor:root.topAnchor constant:24],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],

        [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:2],
        [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],
        [self.subtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.reloadButton.leadingAnchor constant:-10],

        [self.popOutButton.centerYAnchor constraintEqualToAnchor:self.titleLabel.centerYAnchor],
        [self.popOutButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.reloadButton.centerYAnchor constraintEqualToAnchor:self.titleLabel.centerYAnchor],
        [self.reloadButton.trailingAnchor constraintEqualToAnchor:self.popOutButton.leadingAnchor constant:-8],

        [self.windowPopup.topAnchor constraintEqualToAnchor:self.subtitleLabel.bottomAnchor constant:14],
        [self.windowPopup.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.windowPopup.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.previewFrameView.topAnchor constraintEqualToAnchor:self.windowPopup.bottomAnchor constant:14],
        [self.previewFrameView.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.previewFrameView.trailingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:-14],
        [self.previewFrameView.bottomAnchor constraintEqualToAnchor:self.bottomCard.topAnchor constant:-14],

        [self.previewImageView.topAnchor constraintEqualToAnchor:self.previewFrameView.topAnchor constant:6],
        [self.previewImageView.leadingAnchor constraintEqualToAnchor:self.previewFrameView.leadingAnchor constant:6],
        [self.previewImageView.trailingAnchor constraintEqualToAnchor:self.previewFrameView.trailingAnchor constant:-6],
        [self.previewImageView.bottomAnchor constraintEqualToAnchor:self.previewFrameView.bottomAnchor constant:-6],

        [self.previewMetaLabel.bottomAnchor constraintEqualToAnchor:self.previewFrameView.bottomAnchor constant:-10],
        [self.previewMetaLabel.trailingAnchor constraintEqualToAnchor:self.previewFrameView.trailingAnchor constant:-10],
        [self.previewMetaLabel.heightAnchor constraintEqualToConstant:20],

        [self.controlsCard.topAnchor constraintEqualToAnchor:self.previewFrameView.topAnchor],
        [self.controlsCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
        [self.controlsCard.widthAnchor constraintEqualToConstant:248],
        [self.controlsCard.bottomAnchor constraintEqualToAnchor:self.previewFrameView.bottomAnchor],

        [self.frameLabel.topAnchor constraintEqualToAnchor:self.controlsCard.topAnchor constant:14],
        [self.frameLabel.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],

        [self.resolutionPopup.topAnchor constraintEqualToAnchor:self.frameLabel.bottomAnchor constant:6],
        [self.resolutionPopup.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.resolutionPopup.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.micCheckbox.topAnchor constraintEqualToAnchor:self.resolutionPopup.bottomAnchor constant:14],
        [self.micCheckbox.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.micDevicePopup.topAnchor constraintEqualToAnchor:self.micCheckbox.bottomAnchor constant:6],
        [self.micDevicePopup.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micDevicePopup.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.duckCheckbox.topAnchor constraintEqualToAnchor:self.micDevicePopup.bottomAnchor constant:8],
        [self.duckCheckbox.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.duckCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [sysLbl.topAnchor constraintEqualToAnchor:self.duckCheckbox.bottomAnchor constant:18],
        [sysLbl.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.sysVolumeLabel.centerYAnchor constraintEqualToAnchor:sysLbl.centerYAnchor],
        [self.sysVolumeLabel.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.sysVolumeSlider.topAnchor constraintEqualToAnchor:sysLbl.bottomAnchor constant:4],
        [self.sysVolumeSlider.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.sysVolumeSlider.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.sysMeter.topAnchor constraintEqualToAnchor:self.sysVolumeSlider.bottomAnchor constant:4],
        [self.sysMeter.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.sysMeter.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [micLbl.topAnchor constraintEqualToAnchor:self.sysMeter.bottomAnchor constant:14],
        [micLbl.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micVolumeLabel.centerYAnchor constraintEqualToAnchor:micLbl.centerYAnchor],
        [self.micVolumeLabel.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.micVolumeSlider.topAnchor constraintEqualToAnchor:micLbl.bottomAnchor constant:4],
        [self.micVolumeSlider.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micVolumeSlider.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.micMeter.topAnchor constraintEqualToAnchor:self.micVolumeSlider.bottomAnchor constant:4],
        [self.micMeter.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micMeter.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.bottomCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.bottomCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
        [self.bottomCard.bottomAnchor constraintEqualToAnchor:self.statusLabel.topAnchor constant:-10],
        [self.bottomCard.heightAnchor constraintEqualToConstant:60],

        [self.recordButton.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.recordButton.leadingAnchor constraintEqualToAnchor:self.bottomCard.leadingAnchor constant:14],
        [self.recordButton.heightAnchor constraintEqualToConstant:36],

        [self.timerLabel.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.timerLabel.leadingAnchor constraintEqualToAnchor:self.recordButton.trailingAnchor constant:14],

        [self.openFolderButton.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.openFolderButton.trailingAnchor constraintEqualToAnchor:self.bottomCard.trailingAnchor constant:-14],

        [self.openVideoButton.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.openVideoButton.trailingAnchor constraintEqualToAnchor:self.openFolderButton.leadingAnchor constant:-8],

        [self.statusLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.statusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.openPrivacyButton.leadingAnchor constant:-10],
        [self.statusLabel.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-12],

        [self.openPrivacyButton.centerYAnchor constraintEqualToAnchor:self.statusLabel.centerYAnchor],
        [self.openPrivacyButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
    ]];

    [self refreshTheme];
}

- (void)refreshTheme {
    self.titleLabel.textColor = [SyncTheme primaryTextColor];
    self.subtitleLabel.textColor = [SyncTheme secondaryTextColor];
    self.frameLabel.textColor = [SyncTheme primaryTextColor];
    self.sysVolumeLabel.textColor = [SyncTheme primaryTextColor];
    self.micVolumeLabel.textColor = [SyncTheme primaryTextColor];
    self.timerLabel.textColor = [SyncTheme primaryTextColor];
    self.statusLabel.textColor = [SyncTheme secondaryTextColor];
    self.previewFrameView.layer.borderColor = [SyncTheme borderColor].CGColor;
    [SyncTheme applyCardStyleToView:self.controlsCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.bottomCard cornerRadius:12.0];
    [self.recordButton setNeedsDisplay:YES];
}

#pragma mark - Lifecycle

- (void)tabDidBecomeVisible {
    self.isTabVisible = YES;
    [self loadSettingsFromStore];
    [self syncRecorderStateUI];
    if (![ScreenRecorderService sharedService].isRecording) {
        [self refreshSources];
        [self startPreviewTimer];
    }
}

- (void)tabDidBecomeHidden {
    self.isTabVisible = NO;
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

#pragma mark - Data & Sync

- (void)loadSettingsFromStore {
    self.isSyncingFromStore = YES;
    SyncStore *store = [SyncStore sharedStore];
    self.micCheckbox.state = store.recEnableMic ? NSControlStateValueOn : NSControlStateValueOff;
    self.duckCheckbox.state = store.recAutoDucking ? NSControlStateValueOn : NSControlStateValueOff;
    [self.resolutionPopup selectItemAtIndex:MAX(0, MIN(3, store.recFrameMode))];

    double sysPct = round(store.recSysVolume * 100.0);
    double micPct = round(store.recMicVolume * 100.0);
    self.sysVolumeSlider.doubleValue = sysPct;
    self.micVolumeSlider.doubleValue = micPct;
    self.sysVolumeLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)sysPct];
    self.micVolumeLabel.stringValue = [NSString stringWithFormat:@"%ld%%", (long)micPct];
    self.isSyncingFromStore = NO;
}

- (void)onStoreDidChange:(NSNotification *)note {
    (void)note;
    [self loadSettingsFromStore];
}

- (void)refreshSources {
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    self.availableMics = [rec availableMicrophones];
    [self.micDevicePopup removeAllItems];
    if (self.availableMics.count == 0) {
        [self.micDevicePopup addItemWithTitle:@"(Không thấy Microphone)"];
    } else {
        NSString *savedID = [SyncStore sharedStore].recPreferredMicID;
        NSInteger selectIdx = 0;
        for (NSUInteger i = 0; i < self.availableMics.count; i++) {
            AVCaptureDevice *d = self.availableMics[i];
            [self.micDevicePopup addItemWithTitle:d.localizedName];
            if (savedID && [d.uniqueID isEqualToString:savedID]) {
                selectIdx = (NSInteger)i;
            } else if (!savedID && ([d.localizedName containsString:@"MacBook"] || [d.localizedName containsString:@"Built-in"])) {
                selectIdx = (NSInteger)i;
            }
        }
        [self.micDevicePopup selectItemAtIndex:selectIdx];
    }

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
            strongSelf.previewMetaLabel.stringValue = @"Thiếu quyền";
            strongSelf.openPrivacyButton.hidden = NO;
            strongSelf.statusLabel.stringValue = @"Cấp quyền Screen & System Audio Recording rồi bấm Tải lại.";
            if (![ScreenRecorderService sharedService].isRecording) {
                strongSelf.recordButton.enabled = NO;
            }
            return;
        }
        strongSelf.openPrivacyButton.hidden = YES;
        strongSelf.primaryDisplay = primaryDisplay;
        strongSelf.availableWindows = windows;
        [strongSelf.windowPopup removeAllItems];
        if (windows.count == 0) {
            [strongSelf.windowPopup addItemWithTitle:@"(Không có cửa sổ nào đang mở)"];
            strongSelf.previewImageView.image = nil;
            strongSelf.previewMetaLabel.stringValue = @"Không có cửa sổ";
            strongSelf.recordButton.enabled = NO;
            strongSelf.statusLabel.stringValue = @"Hãy mở FaceTime hoặc 1 cửa sổ bất kỳ.";
            return;
        }
        for (SCWindow *w in windows) {
            NSString *appName = w.owningApplication.applicationName ?: @"App";
            NSString *title = w.title.length > 0 ? w.title : @"(Không tiêu đề)";
            [strongSelf.windowPopup addItemWithTitle:[NSString stringWithFormat:@"[%@] %@ (%.0fx%.0f)", appName, title, w.frame.size.width, w.frame.size.height]];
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

- (void)updateReadyStatusLabel {
    SCWindow *win = [self selectedWindow];
    if (!win || [ScreenRecorderService sharedService].isRecording) return;
    CGSize sz = [ScreenRecorderService outputSizeForWindow:win frameMode:[self selectedFrameMode]];
    NSString *orient = (sz.height > sz.width) ? @"Dọc" : @"Ngang";
    self.previewMetaLabel.stringValue = [NSString stringWithFormat:@" %.0fx%.0f · %@ ", sz.width, sz.height, orient];
    self.statusLabel.stringValue = [NSString stringWithFormat:@"Sẵn sàng quay (%.0fx%.0f · %@)", sz.width, sz.height, orient];
}

- (void)capturePreviewSnapshot {
    SCWindow *win = [self selectedWindow];
    if (!win || !self.isTabVisible || [ScreenRecorderService sharedService].isRecording) return;
    __weak typeof(self) weakSelf = self;
    [[ScreenRecorderService sharedService] capturePreviewForWindow:win
                                                         frameMode:[self selectedFrameMode]
                                                        completion:^(NSImage * _Nullable image) {
        if (image && ![ScreenRecorderService sharedService].isRecording) {
            weakSelf.previewImageView.image = image;
        }
    }];
}

- (void)syncRecorderStateUI {
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    BOOL recording = rec.isRecording;
    BOOL stopping = rec.isStopping;

    NSURL *lastURL = rec.lastRecordedFileURL;
    BOOL lastExists = lastURL && [[NSFileManager defaultManager] fileExistsAtPath:lastURL.path];
    self.openVideoButton.enabled = (!recording && lastExists);

    if (stopping) {
        self.recordButton.enabled = NO;
        self.recordButton.title = @"Đang lưu...";
        self.recordButton.pillStyle = SyncPillButtonStyleSecondary;
        self.statusLabel.stringValue = @"Đang lưu video MP4...";
    } else if (recording) {
        self.recordButton.enabled = YES;
        self.recordButton.title = @"■ Dừng quay";
        self.recordButton.pillStyle = SyncPillButtonStyleDanger;
        NSInteger sec = (NSInteger)rec.elapsedSeconds;
        self.timerLabel.stringValue = [NSString stringWithFormat:@"%02ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
        self.sysMeter.doubleValue = rec.currentSysLevel;
        self.micMeter.doubleValue = rec.currentMicLevel;
        self.statusLabel.stringValue = @"Đang quay (kéo slider để chỉnh âm lượng trực tiếp)...";
    } else {
        self.recordButton.title = @"● Bắt đầu quay";
        self.recordButton.pillStyle = SyncPillButtonStylePrimary;
        self.recordButton.enabled = (self.availableWindows.count > 0 || !self.isTabVisible);
        self.sysMeter.doubleValue = 0.0;
        self.micMeter.doubleValue = 0.0;
    }

    self.windowPopup.enabled = !recording;
    self.reloadButton.enabled = !recording;
    self.resolutionPopup.enabled = !recording;
    self.micCheckbox.enabled = !recording;
    self.micDevicePopup.enabled = !recording;
    self.duckCheckbox.enabled = !recording;
}

#pragma mark - Notifications

- (void)onRecorderDidStart:(NSNotification *)note {
    (void)note;
    [self syncRecorderStateUI];
}

- (void)onRecorderDidUpdate:(NSNotification *)note {
    (void)note;
    [self syncRecorderStateUI];
}

- (void)onRecorderPreviewUpdated:(NSNotification *)note {
    NSImage *img = note.userInfo[@"image"];
    if (img && self.isTabVisible) {
        self.previewImageView.image = img;
    }
}

- (void)onRecorderDidFinish:(NSNotification *)note {
    [self syncRecorderStateUI];
    NSURL *fileURL = note.userInfo[@"fileURL"];
    NSError *err = note.userInfo[@"error"];
    if (fileURL) {
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:fileURL.path error:nil];
        double mb = [attrs[NSFileSize] doubleValue] / (1024.0 * 1024.0);
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Đã lưu %@ (%.1f MB)", fileURL.lastPathComponent, mb];
    } else if (err) {
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Lỗi: %@", err.localizedDescription];
    } else {
        self.statusLabel.stringValue = @"Sẵn sàng quay";
    }
}

#pragma mark - Actions

- (void)onReloadWindows:(id)sender {
    (void)sender;
    [self refreshSources];
}

- (void)onPopOutMini:(id)sender {
    (void)sender;
    [self.delegate mainRecorderDidRequestPopOutMiniWindow];
}

- (void)onSelectWindow:(id)sender {
    (void)sender;
    [self updateReadyStatusLabel];
    [self capturePreviewSnapshot];
}

- (void)onPreviewTimer:(NSTimer *)timer {
    (void)timer;
    if (self.isTabVisible && self.view.window.isVisible && ![ScreenRecorderService sharedService].isRecording) {
        [self capturePreviewSnapshot];
    }
}

- (void)onSettingChanged:(id)sender {
    (void)sender;
    if (self.isSyncingFromStore) return;
    SyncStore *store = [SyncStore sharedStore];
    store.recEnableMic = (self.micCheckbox.state == NSControlStateValueOn);
    store.recAutoDucking = (self.duckCheckbox.state == NSControlStateValueOn);
    store.recFrameMode = (NSInteger)[self selectedFrameMode];
    store.recResolution1080p = (store.recFrameMode == SyncPhotoRecorderFrameModeAuto1080p);
    AVCaptureDevice *mic = [self selectedMic];
    if (mic) store.recPreferredMicID = mic.uniqueID;
    [store save];
    [self updateReadyStatusLabel];
    [self capturePreviewSnapshot];
}

- (void)onVolumeSliderChanged:(id)sender {
    (void)sender;
    if (self.isSyncingFromStore) return;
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
    NSURL *url = [ScreenRecorderService sharedService].lastRecordedFileURL;
    if (url && [[NSFileManager defaultManager] fileExistsAtPath:url.path]) {
        [[NSWorkspace sharedWorkspace] openURL:url];
    } else {
        self.openVideoButton.enabled = NO;
    }
}

- (void)onOpenRecordingsFolder:(id)sender {
    (void)sender;
    [[NSWorkspace sharedWorkspace] openURL:[[SyncStore sharedStore] recordingsDirectoryURL]];
}

- (void)onOpenScreenPrivacy:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"];
    if (url) [[NSWorkspace sharedWorkspace] openURL:url];
}

@end
