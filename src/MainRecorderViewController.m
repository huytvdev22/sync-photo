#import "MainRecorderViewController.h"
#import "ScreenRecorderService.h"
#import "SyncStore.h"
#import "SyncTheme.h"

@interface PresetRowCellView : NSTableCellView
@property (nonatomic, strong) NSButton *suggestCheckbox;
@property (nonatomic, strong) NSTextField *nameLabel;
@property (nonatomic, strong) NSTextField *metaLabel;
@property (nonatomic, strong) NSButton *editButton;
@property (nonatomic, strong) NSButton *deleteButton;
@property (nonatomic, copy) NSString *presetID;
@end

@implementation PresetRowCellView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _suggestCheckbox = [NSButton checkboxWithTitle:@"" target:nil action:nil];
        _suggestCheckbox.controlSize = NSControlSizeSmall;
        _suggestCheckbox.toolTip = @"Bật / tắt gợi ý quay nhanh trên Menu Bar";
        _suggestCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_suggestCheckbox];

        _nameLabel = [NSTextField labelWithString:@""];
        _nameLabel.font = [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold];
        _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_nameLabel];

        _metaLabel = [NSTextField labelWithString:@""];
        _metaLabel.font = [NSFont systemFontOfSize:10.5];
        _metaLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _metaLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_metaLabel];

        _editButton = [NSButton buttonWithTitle:@"Sửa" target:nil action:nil];
        _editButton.bezelStyle = NSBezelStyleRounded;
        _editButton.controlSize = NSControlSizeMini;
        _editButton.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_editButton];

        _deleteButton = [NSButton buttonWithTitle:@"Xoá" target:nil action:nil];
        _deleteButton.bezelStyle = NSBezelStyleRounded;
        _deleteButton.controlSize = NSControlSizeMini;
        _deleteButton.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_deleteButton];

        [NSLayoutConstraint activateConstraints:@[
            [_suggestCheckbox.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:4],
            [_suggestCheckbox.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_suggestCheckbox.widthAnchor constraintEqualToConstant:20],

            [_nameLabel.leadingAnchor constraintEqualToAnchor:_suggestCheckbox.trailingAnchor constant:2],
            [_nameLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_nameLabel.widthAnchor constraintGreaterThanOrEqualToConstant:60],

            [_metaLabel.leadingAnchor constraintEqualToAnchor:_nameLabel.trailingAnchor constant:6],
            [_metaLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_metaLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_editButton.leadingAnchor constant:-6],

            [_deleteButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-4],
            [_deleteButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_deleteButton.widthAnchor constraintGreaterThanOrEqualToConstant:36],

            [_editButton.trailingAnchor constraintEqualToAnchor:_deleteButton.leadingAnchor constant:-4],
            [_editButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_editButton.widthAnchor constraintGreaterThanOrEqualToConstant:36],
        ]];
    }
    return self;
}

@end

static NSArray<NSNumber *> *sp_silenceTimeoutChoices(void) {
    return @[@10, @15, @20, @30, @45, @60, @120];
}

@interface MainRecorderViewController () <NSSearchFieldDelegate, NSTableViewDataSource, NSTableViewDelegate>

@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@property (nonatomic, strong) NSButton *reloadButton;

@property (nonatomic, strong) NSSearchField *searchField;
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

@property (nonatomic, strong) NSTextField *sysLbl;
@property (nonatomic, strong) NSTextField *micLbl;
@property (nonatomic, strong) NSLevelIndicator *sysMeter;
@property (nonatomic, strong) NSLevelIndicator *micMeter;
@property (nonatomic, strong) NSSlider *sysVolumeSlider;
@property (nonatomic, strong) NSTextField *sysVolumeLabel;
@property (nonatomic, strong) NSSlider *micVolumeSlider;
@property (nonatomic, strong) NSTextField *micVolumeLabel;

// Tự động dừng cuộc gọi
@property (nonatomic, strong) NSView *autoStopCard;
@property (nonatomic, strong) NSButton *autoStopCloseCheckbox;
@property (nonatomic, strong) NSButton *autoStopSilenceCheckbox;
@property (nonatomic, strong) NSPopUpButton *silenceTimeoutPopup;
@property (nonatomic, strong) NSTextField *silenceSuffixLabel;

// Cấu hình màn hình đã lưu (Preset)
@property (nonatomic, strong) NSView *presetsCard;
@property (nonatomic, strong) NSTextField *presetsHeaderLabel;
@property (nonatomic, strong) NSButton *savePresetButton;
@property (nonatomic, strong) NSScrollView *presetsScrollView;
@property (nonatomic, strong) NSTableView *presetsTableView;

@property (nonatomic, strong) NSView *bottomCard;
@property (nonatomic, strong) SyncPillButton *recordButton;
@property (nonatomic, strong) NSTextField *timerLabel;
@property (nonatomic, strong) NSButton *openVideoButton;
@property (nonatomic, strong) NSButton *openFolderButton;
@property (nonatomic, strong) NSButton *openPrivacyButton;
@property (nonatomic, strong) NSTextField *statusLabel;

@property (nonatomic, strong) NSArray<SCWindow *> *availableWindows;
@property (nonatomic, strong) NSArray<SCWindow *> *filteredWindows;
@property (nonatomic, strong, nullable) SCDisplay *primaryDisplay;
@property (nonatomic, strong) NSArray<AVCaptureDevice *> *availableMics;
@property (nonatomic, strong) NSArray<SyncRecorderPreset *> *presets;
@property (nonatomic, strong, nullable) NSTimer *previewTimer;
@property (nonatomic, assign) BOOL isTabVisible;
@property (nonatomic, assign) BOOL isSyncingFromStore;
@property (nonatomic, assign) CGWindowID pendingPreselectWindowID;

@end

@implementation MainRecorderViewController

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 720, 640)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.availableWindows = @[];
    self.filteredWindows = @[];
    self.availableMics = @[];
    self.presets = @[];
    self.pendingPreselectWindowID = kCGNullWindowID;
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

    // Header
    self.titleLabel = [NSTextField labelWithString:@"Quay màn hình"];
    self.titleLabel.font = [NSFont systemFontOfSize:22 weight:NSFontWeightBold];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.titleLabel];

    self.subtitleLabel = [NSTextField labelWithString:@"Ghi cửa sổ ứng dụng kèm âm thanh 2 chiều (FaceTime, Zalo, Meet...)"];
    self.subtitleLabel.font = [NSFont systemFontOfSize:12];
    self.subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.subtitleLabel];

    self.reloadButton = [NSButton buttonWithTitle:@"Tải lại" target:self action:@selector(onReloadWindows:)];
    self.reloadButton.bezelStyle = NSBezelStyleRounded;
    self.reloadButton.controlSize = NSControlSizeSmall;
    self.reloadButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.reloadButton];

    // Tìm kiếm & chọn cửa sổ
    self.searchField = [[NSSearchField alloc] initWithFrame:NSZeroRect];
    self.searchField.placeholderString = @"Tìm app, tiêu đề...";
    self.searchField.controlSize = NSControlSizeSmall;
    self.searchField.sendsSearchStringImmediately = YES;
    self.searchField.delegate = self;
    self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.searchField];

    self.windowPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.windowPopup.controlSize = NSControlSizeRegular;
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
    self.micCheckbox.font = [NSFont systemFontOfSize:11.5];
    self.micCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micCheckbox];

    self.micDevicePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.micDevicePopup.controlSize = NSControlSizeSmall;
    self.micDevicePopup.target = self;
    self.micDevicePopup.action = @selector(onSettingChanged:);
    self.micDevicePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micDevicePopup];

    self.duckCheckbox = [NSButton checkboxWithTitle:@"Auto-Ducking giảm vang loa ngoài" target:self action:@selector(onSettingChanged:)];
    self.duckCheckbox.font = [NSFont systemFontOfSize:11];
    self.duckCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.duckCheckbox];

    self.sysLbl = [NSTextField labelWithString:@"Âm lượng App"];
    self.sysLbl.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
    self.sysLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.sysLbl];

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

    self.micLbl = [NSTextField labelWithString:@"Âm lượng Mic"];
    self.micLbl.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
    self.micLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.controlsCard addSubview:self.micLbl];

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

    // Thanh cấu hình tự động dừng
    self.autoStopCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.autoStopCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.autoStopCard cornerRadius:10.0];
    [root addSubview:self.autoStopCard];

    self.autoStopCloseCheckbox = [NSButton checkboxWithTitle:@"Tự dừng khi đóng cửa sổ" target:self action:@selector(onSettingChanged:)];
    self.autoStopCloseCheckbox.font = [NSFont systemFontOfSize:11.5];
    self.autoStopCloseCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [self.autoStopCard addSubview:self.autoStopCloseCheckbox];

    self.autoStopSilenceCheckbox = [NSButton checkboxWithTitle:@"Tự dừng khi im lặng 2 chiều quá" target:self action:@selector(onSettingChanged:)];
    self.autoStopSilenceCheckbox.font = [NSFont systemFontOfSize:11.5];
    self.autoStopSilenceCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [self.autoStopCard addSubview:self.autoStopSilenceCheckbox];

    self.silenceTimeoutPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    for (NSNumber *sec in sp_silenceTimeoutChoices()) {
        [self.silenceTimeoutPopup addItemWithTitle:[NSString stringWithFormat:@"%lds", (long)sec.integerValue]];
    }
    self.silenceTimeoutPopup.controlSize = NSControlSizeSmall;
    self.silenceTimeoutPopup.target = self;
    self.silenceTimeoutPopup.action = @selector(onSettingChanged:);
    self.silenceTimeoutPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.autoStopCard addSubview:self.silenceTimeoutPopup];

    self.silenceSuffixLabel = [NSTextField labelWithString:@"(Loa App & Mic)"];
    self.silenceSuffixLabel.font = [NSFont systemFontOfSize:11];
    self.silenceSuffixLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.autoStopCard addSubview:self.silenceSuffixLabel];

    // Card quản lý Preset màn hình quay đã lưu
    self.presetsCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.presetsCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.presetsCard cornerRadius:12.0];
    [root addSubview:self.presetsCard];

    self.presetsHeaderLabel = [NSTextField labelWithString:@"CẤU HÌNH MÀN HÌNH ĐÃ LƯU (GỢI Ý NHANH MENU BAR)"];
    self.presetsHeaderLabel.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    self.presetsHeaderLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.presetsCard addSubview:self.presetsHeaderLabel];

    self.savePresetButton = [NSButton buttonWithTitle:@"+ Lưu cửa sổ đang chọn" target:self action:@selector(onSaveCurrentPreset:)];
    self.savePresetButton.bezelStyle = NSBezelStyleRounded;
    self.savePresetButton.controlSize = NSControlSizeSmall;
    self.savePresetButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.presetsCard addSubview:self.savePresetButton];

    self.presetsScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    self.presetsScrollView.hasVerticalScroller = YES;
    self.presetsScrollView.drawsBackground = NO;
    self.presetsScrollView.borderType = NSNoBorder;
    self.presetsScrollView.translatesAutoresizingMaskIntoConstraints = NO;

    self.presetsTableView = [[NSTableView alloc] initWithFrame:NSZeroRect];
    NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"PresetCol"];
    col.resizingMask = NSTableColumnAutoresizingMask;
    [self.presetsTableView addTableColumn:col];
    self.presetsTableView.headerView = nil;
    self.presetsTableView.rowHeight = 28.0;
    self.presetsTableView.backgroundColor = [NSColor clearColor];
    self.presetsTableView.usesAutomaticRowHeights = NO;
    self.presetsTableView.intercellSpacing = NSMakeSize(0, 2);
    self.presetsTableView.dataSource = self;
    self.presetsTableView.delegate = self;
    self.presetsTableView.target = self;
    self.presetsTableView.doubleAction = @selector(onPresetRowDoubleClicked:);
    self.presetsScrollView.documentView = self.presetsTableView;
    [self.presetsCard addSubview:self.presetsScrollView];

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
        [self.titleLabel.topAnchor constraintEqualToAnchor:root.topAnchor constant:22],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],

        [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:2],
        [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],
        [self.subtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.reloadButton.leadingAnchor constant:-10],

        [self.reloadButton.centerYAnchor constraintEqualToAnchor:self.titleLabel.centerYAnchor],
        [self.reloadButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.searchField.topAnchor constraintEqualToAnchor:self.subtitleLabel.bottomAnchor constant:12],
        [self.searchField.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.searchField.widthAnchor constraintEqualToConstant:195],

        [self.windowPopup.centerYAnchor constraintEqualToAnchor:self.searchField.centerYAnchor],
        [self.windowPopup.leadingAnchor constraintEqualToAnchor:self.searchField.trailingAnchor constant:8],
        [self.windowPopup.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.previewFrameView.topAnchor constraintEqualToAnchor:self.searchField.bottomAnchor constant:10],
        [self.previewFrameView.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.previewFrameView.trailingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:-12],
        [self.previewFrameView.bottomAnchor constraintEqualToAnchor:self.autoStopCard.topAnchor constant:-10],
        [self.previewFrameView.heightAnchor constraintGreaterThanOrEqualToConstant:262],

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

        [self.frameLabel.topAnchor constraintEqualToAnchor:self.controlsCard.topAnchor constant:10],
        [self.frameLabel.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],

        [self.resolutionPopup.topAnchor constraintEqualToAnchor:self.frameLabel.bottomAnchor constant:4],
        [self.resolutionPopup.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.resolutionPopup.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.micCheckbox.topAnchor constraintEqualToAnchor:self.resolutionPopup.bottomAnchor constant:10],
        [self.micCheckbox.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.micDevicePopup.topAnchor constraintEqualToAnchor:self.micCheckbox.bottomAnchor constant:4],
        [self.micDevicePopup.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micDevicePopup.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.duckCheckbox.topAnchor constraintEqualToAnchor:self.micDevicePopup.bottomAnchor constant:6],
        [self.duckCheckbox.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.duckCheckbox.trailingAnchor constraintLessThanOrEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],

        [self.sysLbl.topAnchor constraintEqualToAnchor:self.duckCheckbox.bottomAnchor constant:12],
        [self.sysLbl.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.sysVolumeLabel.centerYAnchor constraintEqualToAnchor:self.sysLbl.centerYAnchor],
        [self.sysVolumeLabel.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.sysVolumeSlider.topAnchor constraintEqualToAnchor:self.sysLbl.bottomAnchor constant:2],
        [self.sysVolumeSlider.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.sysVolumeSlider.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.sysMeter.topAnchor constraintEqualToAnchor:self.sysVolumeSlider.bottomAnchor constant:2],
        [self.sysMeter.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.sysMeter.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.sysMeter.heightAnchor constraintEqualToConstant:10],

        [self.micLbl.topAnchor constraintEqualToAnchor:self.sysMeter.bottomAnchor constant:10],
        [self.micLbl.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micVolumeLabel.centerYAnchor constraintEqualToAnchor:self.micLbl.centerYAnchor],
        [self.micVolumeLabel.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.micVolumeSlider.topAnchor constraintEqualToAnchor:self.micLbl.bottomAnchor constant:2],
        [self.micVolumeSlider.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micVolumeSlider.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.micMeter.topAnchor constraintEqualToAnchor:self.micVolumeSlider.bottomAnchor constant:2],
        [self.micMeter.leadingAnchor constraintEqualToAnchor:self.controlsCard.leadingAnchor constant:14],
        [self.micMeter.trailingAnchor constraintEqualToAnchor:self.controlsCard.trailingAnchor constant:-14],
        [self.micMeter.heightAnchor constraintEqualToConstant:10],
        [self.micMeter.bottomAnchor constraintLessThanOrEqualToAnchor:self.controlsCard.bottomAnchor constant:-10],

        [self.autoStopCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.autoStopCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
        [self.autoStopCard.bottomAnchor constraintEqualToAnchor:self.presetsCard.topAnchor constant:-8],
        [self.autoStopCard.heightAnchor constraintEqualToConstant:36],

        [self.autoStopCloseCheckbox.centerYAnchor constraintEqualToAnchor:self.autoStopCard.centerYAnchor],
        [self.autoStopCloseCheckbox.leadingAnchor constraintEqualToAnchor:self.autoStopCard.leadingAnchor constant:12],

        [self.autoStopSilenceCheckbox.centerYAnchor constraintEqualToAnchor:self.autoStopCard.centerYAnchor],
        [self.autoStopSilenceCheckbox.leadingAnchor constraintEqualToAnchor:self.autoStopCloseCheckbox.trailingAnchor constant:18],

        [self.silenceTimeoutPopup.centerYAnchor constraintEqualToAnchor:self.autoStopCard.centerYAnchor],
        [self.silenceTimeoutPopup.leadingAnchor constraintEqualToAnchor:self.autoStopSilenceCheckbox.trailingAnchor constant:6],
        [self.silenceTimeoutPopup.widthAnchor constraintEqualToConstant:66],

        [self.silenceSuffixLabel.centerYAnchor constraintEqualToAnchor:self.autoStopCard.centerYAnchor],
        [self.silenceSuffixLabel.leadingAnchor constraintEqualToAnchor:self.silenceTimeoutPopup.trailingAnchor constant:6],
        [self.silenceSuffixLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.autoStopCard.trailingAnchor constant:-10],

        [self.presetsCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.presetsCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
        [self.presetsCard.bottomAnchor constraintEqualToAnchor:self.bottomCard.topAnchor constant:-8],
        [self.presetsCard.heightAnchor constraintEqualToConstant:114],

        [self.presetsHeaderLabel.topAnchor constraintEqualToAnchor:self.presetsCard.topAnchor constant:8],
        [self.presetsHeaderLabel.leadingAnchor constraintEqualToAnchor:self.presetsCard.leadingAnchor constant:12],

        [self.savePresetButton.centerYAnchor constraintEqualToAnchor:self.presetsHeaderLabel.centerYAnchor],
        [self.savePresetButton.trailingAnchor constraintEqualToAnchor:self.presetsCard.trailingAnchor constant:-12],

        [self.presetsScrollView.topAnchor constraintEqualToAnchor:self.savePresetButton.bottomAnchor constant:6],
        [self.presetsScrollView.leadingAnchor constraintEqualToAnchor:self.presetsCard.leadingAnchor constant:8],
        [self.presetsScrollView.trailingAnchor constraintEqualToAnchor:self.presetsCard.trailingAnchor constant:-8],
        [self.presetsScrollView.bottomAnchor constraintEqualToAnchor:self.presetsCard.bottomAnchor constant:-6],

        [self.bottomCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.bottomCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
        [self.bottomCard.bottomAnchor constraintEqualToAnchor:self.statusLabel.topAnchor constant:-8],
        [self.bottomCard.heightAnchor constraintEqualToConstant:54],

        [self.recordButton.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.recordButton.leadingAnchor constraintEqualToAnchor:self.bottomCard.leadingAnchor constant:14],
        [self.recordButton.heightAnchor constraintEqualToConstant:34],

        [self.timerLabel.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.timerLabel.leadingAnchor constraintEqualToAnchor:self.recordButton.trailingAnchor constant:14],

        [self.openFolderButton.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.openFolderButton.trailingAnchor constraintEqualToAnchor:self.bottomCard.trailingAnchor constant:-14],

        [self.openVideoButton.centerYAnchor constraintEqualToAnchor:self.bottomCard.centerYAnchor],
        [self.openVideoButton.trailingAnchor constraintEqualToAnchor:self.openFolderButton.leadingAnchor constant:-8],

        [self.statusLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.statusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.openPrivacyButton.leadingAnchor constant:-10],
        [self.statusLabel.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-10],

        [self.openPrivacyButton.centerYAnchor constraintEqualToAnchor:self.statusLabel.centerYAnchor],
        [self.openPrivacyButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
    ]];

    [self refreshTheme];
}

- (void)refreshTheme {
    self.titleLabel.textColor = [SyncTheme primaryTextColor];
    self.subtitleLabel.textColor = [SyncTheme secondaryTextColor];
    self.frameLabel.textColor = [SyncTheme primaryTextColor];
    self.sysLbl.textColor = [SyncTheme secondaryTextColor];
    self.micLbl.textColor = [SyncTheme secondaryTextColor];
    self.sysVolumeLabel.textColor = [SyncTheme primaryTextColor];
    self.micVolumeLabel.textColor = [SyncTheme primaryTextColor];
    self.silenceSuffixLabel.textColor = [SyncTheme mutedTextColor];
    self.presetsHeaderLabel.textColor = [SyncTheme mutedTextColor];
    self.timerLabel.textColor = [SyncTheme primaryTextColor];
    self.statusLabel.textColor = [SyncTheme secondaryTextColor];
    self.previewFrameView.layer.borderColor = [SyncTheme borderColor].CGColor;
    [SyncTheme applyCardStyleToView:self.controlsCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.autoStopCard cornerRadius:10.0];
    [SyncTheme applyCardStyleToView:self.presetsCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.bottomCard cornerRadius:12.0];
    [self.recordButton setNeedsDisplay:YES];
    [self.presetsTableView reloadData];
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

- (void)preselectWindowID:(CGWindowID)windowID {
    self.pendingPreselectWindowID = windowID;
    if (self.searchField.stringValue.length > 0) {
        self.searchField.stringValue = @"";
    }
    if (self.isTabVisible && ![ScreenRecorderService sharedService].isRecording) {
        [self refreshSources];
    }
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

    self.autoStopCloseCheckbox.state = store.recAutoStopOnWindowClose ? NSControlStateValueOn : NSControlStateValueOff;
    self.autoStopSilenceCheckbox.state = store.recAutoStopOnSilence ? NSControlStateValueOn : NSControlStateValueOff;

    NSArray<NSNumber *> *choices = sp_silenceTimeoutChoices();
    NSInteger selIdx = 2; // 20s mặc định
    for (NSUInteger i = 0; i < choices.count; i++) {
        if (choices[i].integerValue == store.recSilenceTimeoutSeconds) {
            selIdx = (NSInteger)i;
            break;
        }
    }
    [self.silenceTimeoutPopup selectItemAtIndex:selIdx];
    self.silenceTimeoutPopup.enabled = (store.recAutoStopOnSilence && ![ScreenRecorderService sharedService].isRecording);

    self.presets = store.recPresets ?: @[];
    [self.presetsTableView reloadData];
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
        AVCaptureDevice *pref = [rec preferredMicrophoneFromList:self.availableMics];
        NSInteger selectIdx = 0;
        for (NSUInteger i = 0; i < self.availableMics.count; i++) {
            AVCaptureDevice *d = self.availableMics[i];
            [self.micDevicePopup addItemWithTitle:d.localizedName];
            if (pref && [d.uniqueID isEqualToString:pref.uniqueID]) {
                selectIdx = (NSInteger)i;
            }
        }
        [self.micDevicePopup selectItemAtIndex:selectIdx];
    }

    CGWindowID keepID = (self.pendingPreselectWindowID != kCGNullWindowID)
        ? self.pendingPreselectWindowID
        : ([self selectedWindow] ? [self selectedWindow].windowID : kCGNullWindowID);

    __weak typeof(self) weakSelf = self;
    [rec fetchShareableWindowsWithCompletion:^(NSArray<SCWindow *> *windows, SCDisplay * _Nullable primaryDisplay, NSError * _Nullable error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        if (error) {
            strongSelf.availableWindows = @[];
            strongSelf.filteredWindows = @[];
            strongSelf.primaryDisplay = nil;
            [strongSelf.windowPopup removeAllItems];
            [strongSelf.windowPopup addItemWithTitle:@"(Chưa có quyền Quay Màn Hình)"];
            strongSelf.previewImageView.image = nil;
            strongSelf.previewMetaLabel.stringValue = @"Thiếu quyền";
            strongSelf.openPrivacyButton.hidden = NO;
            strongSelf.savePresetButton.enabled = NO;
            strongSelf.statusLabel.stringValue = @"Cấp quyền Screen & System Audio Recording rồi bấm Tải lại.";
            if (![ScreenRecorderService sharedService].isRecording) {
                strongSelf.recordButton.enabled = NO;
            }
            return;
        }
        strongSelf.openPrivacyButton.hidden = YES;
        strongSelf.primaryDisplay = primaryDisplay;
        strongSelf.availableWindows = windows;
        [strongSelf applyWindowFilterKeepingWindowID:keepID];
        if (strongSelf.pendingPreselectWindowID != kCGNullWindowID) {
            strongSelf.pendingPreselectWindowID = kCGNullWindowID;
        }
    }];
}

- (void)applyWindowFilterKeepingWindowID:(CGWindowID)preferredWindowID {
    NSString *rawQuery = self.searchField.stringValue ?: @"";
    NSString *query = [rawQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSStringCompareOptions opts = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;

    NSMutableArray<SCWindow *> *matches = [NSMutableArray array];
    for (SCWindow *w in self.availableWindows) {
        if (query.length == 0) {
            [matches addObject:w];
            continue;
        }
        NSString *appName = w.owningApplication.applicationName ?: @"";
        NSString *bundleID = w.owningApplication.bundleIdentifier ?: @"";
        NSString *title = w.title ?: @"";
        BOOL hit = ([appName rangeOfString:query options:opts].location != NSNotFound) ||
                   ([bundleID rangeOfString:query options:opts].location != NSNotFound) ||
                   ([title rangeOfString:query options:opts].location != NSNotFound);
        if (hit) {
            [matches addObject:w];
        }
    }

    self.filteredWindows = matches;
    [self.windowPopup removeAllItems];

    BOOL recording = [ScreenRecorderService sharedService].isRecording;
    if (matches.count == 0) {
        NSString *emptyMsg = (query.length > 0)
            ? [NSString stringWithFormat:@"(Không có cửa sổ khớp \"%@\")", query]
            : @"(Không có cửa sổ nào đang mở)";
        [self.windowPopup addItemWithTitle:emptyMsg];
        self.previewImageView.image = nil;
        self.previewMetaLabel.stringValue = (query.length > 0) ? @"Không khớp tìm kiếm" : @"Không có cửa sổ";
        self.savePresetButton.enabled = NO;
        if (!recording) {
            self.recordButton.enabled = NO;
            self.statusLabel.stringValue = (query.length > 0)
                ? @"Không tìm thấy cửa sổ phù hợp. Hãy xoá từ khoá hoặc bấm Tải lại."
                : @"Hãy mở FaceTime, Zalo, Meet hoặc một cửa sổ bất kỳ.";
        }
        return;
    }

    NSInteger selectIdx = 0;
    for (NSUInteger i = 0; i < matches.count; i++) {
        SCWindow *w = matches[i];
        NSString *appName = w.owningApplication.applicationName ?: @"App";
        NSString *title = w.title.length > 0 ? w.title : @"(Không tiêu đề)";
        [self.windowPopup addItemWithTitle:[NSString stringWithFormat:@"[%@] %@ (%.0fx%.0f)", appName, title, w.frame.size.width, w.frame.size.height]];
        if (preferredWindowID != kCGNullWindowID && w.windowID == preferredWindowID) {
            selectIdx = (NSInteger)i;
        }
    }
    [self.windowPopup selectItemAtIndex:selectIdx];
    self.savePresetButton.enabled = YES;
    if (!recording) {
        self.recordButton.enabled = YES;
        [self updateReadyStatusLabel];
        [self capturePreviewSnapshot];
    }
}

- (SyncPhotoRecorderFrameMode)selectedFrameMode {
    NSInteger idx = self.resolutionPopup.indexOfSelectedItem;
    if (idx < 0 || idx > 3) return SyncPhotoRecorderFrameModeAuto720p;
    return (SyncPhotoRecorderFrameMode)idx;
}

- (nullable SCWindow *)selectedWindow {
    NSInteger idx = self.windowPopup.indexOfSelectedItem;
    if (idx < 0 || (NSUInteger)idx >= self.filteredWindows.count) return nil;
    return self.filteredWindows[(NSUInteger)idx];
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
    self.openVideoButton.enabled = (!recording && !stopping && lastExists);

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
        self.statusLabel.stringValue = rec.recordingWindowLabel
            ? [NSString stringWithFormat:@"Đang quay %@ (kéo slider để chỉnh âm lượng trực tiếp)...", rec.recordingWindowLabel]
            : @"Đang quay (kéo slider để chỉnh âm lượng trực tiếp)...";
    } else {
        self.recordButton.title = @"● Bắt đầu quay";
        self.recordButton.pillStyle = SyncPillButtonStylePrimary;
        self.recordButton.enabled = (self.filteredWindows.count > 0);
        // Luôn reset đồng hồ về 00:00 khi dừng quay
        self.timerLabel.stringValue = @"00:00";
        self.sysMeter.doubleValue = 0.0;
        self.micMeter.doubleValue = 0.0;
    }

    self.searchField.enabled = !recording;
    self.windowPopup.enabled = !recording;
    self.reloadButton.enabled = !recording;
    self.resolutionPopup.enabled = !recording;
    self.micCheckbox.enabled = !recording;
    self.micDevicePopup.enabled = !recording;
    self.duckCheckbox.enabled = !recording;
    self.autoStopCloseCheckbox.enabled = !recording;
    self.autoStopSilenceCheckbox.enabled = !recording;
    self.silenceTimeoutPopup.enabled = (!recording && self.autoStopSilenceCheckbox.state == NSControlStateValueOn);
}

#pragma mark - Preset Modal Sheet

- (void)presentPresetEditorWithPreset:(nullable SyncRecorderPreset *)existing
                         fallbackWindow:(nullable SCWindow *)window {
    BOOL isEdit = (existing != nil);
    NSString *appName = isEdit ? existing.appName : (window.owningApplication.applicationName ?: @"");
    NSString *bundleID = isEdit ? (existing.bundleIdentifier ?: @"") : (window.owningApplication.bundleIdentifier ?: @"");
    if (appName.length == 0 && bundleID.length == 0) return;

    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = isEdit ? @"Chỉnh sửa cấu hình màn hình quay" : @"Lưu cấu hình màn hình quay";
    alert.informativeText = [NSString stringWithFormat:@"Ứng dụng: %@%@",
                             appName.length > 0 ? appName : @"(Không tên)",
                             bundleID.length > 0 ? [NSString stringWithFormat:@" (%@)", bundleID] : @""];
    [alert addButtonWithTitle:@"Lưu cấu hình"];
    [alert addButtonWithTitle:@"Huỷ"];

    NSView *acc = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 360, 148)];

    NSTextField *nameLbl = [NSTextField labelWithString:@"Tên gợi nhớ (hiện trên Menu Bar):"];
    nameLbl.font = [NSFont systemFontOfSize:11.5 weight:NSFontWeightMedium];
    nameLbl.frame = NSMakeRect(0, 126, 360, 18);
    [acc addSubview:nameLbl];

    NSTextField *nameField = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 100, 360, 24)];
    nameField.placeholderString = @"Ví dụ: Zalo Call, FaceTime, Google Meet";
    nameField.stringValue = isEdit ? (existing.name ?: @"") : (appName ?: @"");
    [acc addSubview:nameField];

    NSTextField *kwLbl = [NSTextField labelWithString:@"Từ khoá tiêu đề cửa sổ (tuỳ chọn):"];
    kwLbl.font = [NSFont systemFontOfSize:11.5 weight:NSFontWeightMedium];
    kwLbl.frame = NSMakeRect(0, 74, 360, 18);
    [acc addSubview:kwLbl];

    NSTextField *kwField = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 48, 360, 24)];
    kwField.placeholderString = @"Để trống nếu khớp mọi cửa sổ của App";
    kwField.stringValue = isEdit ? (existing.titleKeyword ?: @"") : @"";
    [acc addSubview:kwField];

    NSButton *multiChk = [NSButton checkboxWithTitle:@"Chỉ gợi ý khi App mở ≥ 2 cửa sổ (tránh chat/màn hình chờ)" target:nil action:nil];
    multiChk.frame = NSMakeRect(0, 22, 360, 20);
    multiChk.state = (isEdit ? existing.requireMultipleWindows : YES) ? NSControlStateValueOn : NSControlStateValueOff;
    [acc addSubview:multiChk];

    NSButton *suggestChk = [NSButton checkboxWithTitle:@"Bật gợi ý quay nhanh trên Menu Bar" target:nil action:nil];
    suggestChk.frame = NSMakeRect(0, 0, 360, 20);
    suggestChk.state = (isEdit ? existing.autoSuggestEnabled : YES) ? NSControlStateValueOn : NSControlStateValueOff;
    [acc addSubview:suggestChk];

    alert.accessoryView = acc;
    alert.window.initialFirstResponder = nameField;

    void (^handleResponse)(NSModalResponse) = ^(NSModalResponse resp) {
        if (resp != NSAlertFirstButtonReturn) return;
        NSString *trimmedName = [nameField.stringValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (trimmedName.length == 0) trimmedName = appName.length > 0 ? appName : @"Cấu hình quay";
        NSString *trimmedKW = [kwField.stringValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

        SyncRecorderPreset *target = isEdit ? [existing copy] : [[SyncRecorderPreset alloc] init];
        target.name = trimmedName;
        target.appName = appName;
        target.bundleIdentifier = bundleID.length > 0 ? bundleID : nil;
        target.titleKeyword = trimmedKW;
        target.requireMultipleWindows = (multiChk.state == NSControlStateValueOn);
        target.autoSuggestEnabled = (suggestChk.state == NSControlStateValueOn);

        [[SyncStore sharedStore] addOrUpdateRecorderPreset:target];
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Đã lưu cấu hình \"%@\".", target.name];
    };

    if (self.view.window) {
        [alert beginSheetModalForWindow:self.view.window completionHandler:handleResponse];
    } else {
        handleResponse([alert runModal]);
    }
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
    NSString *stopReason = note.userInfo[@"stopReason"];
    if (fileURL) {
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:fileURL.path error:nil];
        double mb = [attrs[NSFileSize] doubleValue] / (1024.0 * 1024.0);
        if (stopReason.length > 0) {
            self.statusLabel.stringValue = [NSString stringWithFormat:@"Tự dừng (%@) · Đã lưu %@ (%.1f MB)", stopReason, fileURL.lastPathComponent, mb];
        } else {
            self.statusLabel.stringValue = [NSString stringWithFormat:@"Đã lưu %@ (%.1f MB)", fileURL.lastPathComponent, mb];
        }
    } else if (err) {
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Lỗi: %@", err.localizedDescription];
    } else if (stopReason.length > 0) {
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Đã tự dừng (%@)", stopReason];
    } else {
        self.statusLabel.stringValue = @"Sẵn sàng quay";
    }
    if (self.isTabVisible) {
        [self refreshSources];
    }
}

#pragma mark - NSSearchFieldDelegate

- (void)controlTextDidChange:(NSNotification *)obj {
    if (obj.object == self.searchField) {
        CGWindowID keepID = [self selectedWindow] ? [self selectedWindow].windowID : kCGNullWindowID;
        [self applyWindowFilterKeepingWindowID:keepID];
    }
}

#pragma mark - NSTableViewDataSource & NSTableViewDelegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    (void)tableView;
    return (NSInteger)self.presets.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    (void)tableColumn;
    if (row < 0 || (NSUInteger)row >= self.presets.count) return nil;
    SyncRecorderPreset *p = self.presets[(NSUInteger)row];

    PresetRowCellView *cell = [tableView makeViewWithIdentifier:@"PresetCell" owner:self];
    if (!cell) {
        cell = [[PresetRowCellView alloc] initWithFrame:NSMakeRect(0, 0, 500, 28)];
        cell.identifier = @"PresetCell";
    }

    cell.presetID = p.presetID;
    cell.suggestCheckbox.state = p.autoSuggestEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    cell.suggestCheckbox.target = self;
    cell.suggestCheckbox.action = @selector(onTogglePresetSuggest:);

    cell.nameLabel.stringValue = p.name;
    cell.nameLabel.textColor = [SyncTheme primaryTextColor];

    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    if (p.appName.length > 0 && ![p.appName isEqualToString:p.name]) {
        [parts addObject:p.appName];
    }
    if (p.titleKeyword.length > 0) {
        [parts addObject:[NSString stringWithFormat:@"từ khoá: \"%@\"", p.titleKeyword]];
    }
    if (p.requireMultipleWindows) {
        [parts addObject:@"≥ 2 cửa sổ"];
    }
    if (!p.autoSuggestEnabled) {
        [parts addObject:@"tắt gợi ý"];
    }
    cell.metaLabel.stringValue = parts.count > 0 ? [NSString stringWithFormat:@"· %@", [parts componentsJoinedByString:@" · "]] : @"· mọi cửa sổ";
    cell.metaLabel.textColor = [SyncTheme mutedTextColor];

    cell.editButton.target = self;
    cell.editButton.action = @selector(onEditPresetClicked:);
    cell.deleteButton.target = self;
    cell.deleteButton.action = @selector(onDeletePresetClicked:);
    return cell;
}

- (void)onPresetRowDoubleClicked:(id)sender {
    (void)sender;
    NSInteger row = self.presetsTableView.clickedRow;
    if (row < 0 || (NSUInteger)row >= self.presets.count) return;
    SyncRecorderPreset *p = self.presets[(NSUInteger)row];
    NSString *filter = p.titleKeyword.length > 0 ? p.titleKeyword : (p.appName.length > 0 ? p.appName : p.name);
    self.searchField.stringValue = filter ?: @"";
    [self applyWindowFilterKeepingWindowID:kCGNullWindowID];
}

- (nullable NSString *)presetIDForSender:(NSView *)sender {
    NSView *cur = sender.superview;
    while (cur && ![cur isKindOfClass:[PresetRowCellView class]]) {
        cur = cur.superview;
    }
    return ((PresetRowCellView *)cur).presetID;
}

- (void)onTogglePresetSuggest:(NSButton *)sender {
    NSString *pid = [self presetIDForSender:sender];
    SyncRecorderPreset *existing = [[SyncStore sharedStore] recorderPresetWithID:pid];
    if (!existing) return;
    SyncRecorderPreset *updated = [existing copy];
    updated.autoSuggestEnabled = (sender.state == NSControlStateValueOn);
    [[SyncStore sharedStore] addOrUpdateRecorderPreset:updated];
}

- (void)onEditPresetClicked:(NSButton *)sender {
    NSString *pid = [self presetIDForSender:sender];
    SyncRecorderPreset *existing = [[SyncStore sharedStore] recorderPresetWithID:pid];
    if (!existing) return;
    [self presentPresetEditorWithPreset:existing fallbackWindow:nil];
}

- (void)onDeletePresetClicked:(NSButton *)sender {
    NSString *pid = [self presetIDForSender:sender];
    if (pid.length == 0) return;
    [[SyncStore sharedStore] removeRecorderPresetWithID:pid];
    self.statusLabel.stringValue = @"Đã xoá cấu hình màn hình đã lưu.";
}

#pragma mark - Actions

- (void)onReloadWindows:(id)sender {
    (void)sender;
    [self refreshSources];
}

- (void)onSaveCurrentPreset:(id)sender {
    (void)sender;
    SCWindow *win = [self selectedWindow];
    if (!win) {
        self.statusLabel.stringValue = @"Hãy chọn một cửa sổ đang mở để lưu cấu hình.";
        return;
    }
    [self presentPresetEditorWithPreset:nil fallbackWindow:win];
}

- (void)onSelectWindow:(id)sender {
    (void)sender;
    [self updateReadyStatusLabel];
    [self capturePreviewSnapshot];
}

- (void)onPreviewTimer:(NSTimer *)timer {
    (void)timer;
    if (!self.isTabVisible || [ScreenRecorderService sharedService].isRecording) return;
    [self capturePreviewSnapshot];
}

- (void)onSettingChanged:(id)sender {
    (void)sender;
    if (self.isSyncingFromStore) return;
    SyncStore *store = [SyncStore sharedStore];
    store.recFrameMode = MAX(0, MIN(3, self.resolutionPopup.indexOfSelectedItem));
    store.recResolution1080p = (store.recFrameMode == 1);
    store.recEnableMic = (self.micCheckbox.state == NSControlStateValueOn);
    store.recAutoDucking = (self.duckCheckbox.state == NSControlStateValueOn);
    store.recAutoStopOnWindowClose = (self.autoStopCloseCheckbox.state == NSControlStateValueOn);
    store.recAutoStopOnSilence = (self.autoStopSilenceCheckbox.state == NSControlStateValueOn);

    NSArray<NSNumber *> *choices = sp_silenceTimeoutChoices();
    NSInteger idx = self.silenceTimeoutPopup.indexOfSelectedItem;
    if (idx >= 0 && (NSUInteger)idx < choices.count) {
        store.recSilenceTimeoutSeconds = choices[(NSUInteger)idx].integerValue;
    }
    self.silenceTimeoutPopup.enabled = (store.recAutoStopOnSilence && ![ScreenRecorderService sharedService].isRecording);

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
