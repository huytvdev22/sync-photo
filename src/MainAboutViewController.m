#import "MainAboutViewController.h"
#import "SyncStore.h"
#import "SyncTheme.h"

@interface MainAboutViewController ()
@property (nonatomic, strong) NSTextField *appNameLabel;
@property (nonatomic, strong) NSTextField *versionLabel;
@property (nonatomic, strong) NSTextField *descLabel;
@property (nonatomic, strong) NSView *highlightsCard;
@property (nonatomic, strong) NSTextField *highlightsLabel;
@end

@implementation MainAboutViewController

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 640, 540)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildUI];
}

- (void)buildUI {
    NSView *root = self.view;

    NSImage *appIcon = [NSApp applicationIconImage];
    NSImageView *iconView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    iconView.image = appIcon;
    iconView.imageScaling = NSImageScaleProportionallyUpOrDown;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:iconView];

    self.appNameLabel = [NSTextField labelWithString:@"SyncPhoto"];
    self.appNameLabel.font = [NSFont systemFontOfSize:26 weight:NSFontWeightBold];
    self.appNameLabel.alignment = NSTextAlignmentCenter;
    self.appNameLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.appNameLabel];

    NSString *ver = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.2.0";
    NSString *build = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"3";
    self.versionLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"Phiên bản v%@ (build %@) · Universal macOS", ver, build]];
    self.versionLabel.font = [NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightMedium];
    self.versionLabel.alignment = NSTextAlignmentCenter;
    self.versionLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.versionLabel];

    self.descLabel = [NSTextField wrappingLabelWithString:@"Theo dõi ảnh & Live Photo mới trong Photos, đóng gói chuẩn .pvt giữ nguyên Live Photo & EXIF để gửi nhanh qua AirDrop sang iPhone cho Google Photos, kèm quay cửa sổ FaceTime ghi âm 2 chiều."];
    self.descLabel.font = [NSFont systemFontOfSize:13];
    self.descLabel.alignment = NSTextAlignmentCenter;
    self.descLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.descLabel];

    self.highlightsCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.highlightsCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.highlightsCard cornerRadius:12.0];
    [root addSubview:self.highlightsCard];

    self.highlightsLabel = [NSTextField wrappingLabelWithString:
        @"Điểm mới trên bản v1.2.0:\n"
        @"• Cửa sổ chính 2 cột tối giản (Sidebar thu gọn được, Dark Mode sâu & nút pill cam nổi bật).\n"
        @"• Tab Đồng bộ tự động đổi giữa Hero tối giản (khi hết ảnh) và Lưới thumbnail lớn (khi có ảnh chờ).\n"
        @"• Tích hợp sẵn Quay FaceTime ngay trong Sidebar + nút tách cửa sổ Mini Floating khi đang gọi.\n"
        @"• Thêm tab Thư viện & Tệp (khôi phục ảnh bỏ qua, dọn file Recordings), Chẩn đoán 3 quyền macOS & Nhật ký."];
    self.highlightsLabel.font = [NSFont systemFontOfSize:12.5];
    self.highlightsLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.highlightsCard addSubview:self.highlightsLabel];

    SyncPillButton *openDataBtn = [SyncPillButton buttonWithTitle:@"Mở thư mục dữ liệu"
                                                            style:SyncPillButtonStylePrimary
                                                           target:self
                                                           action:@selector(onOpenDataDir:)];
    [root addSubview:openDataBtn];

    SyncPillButton *openRecBtn = [SyncPillButton buttonWithTitle:@"Mở thư mục Recordings"
                                                           style:SyncPillButtonStyleSecondary
                                                          target:self
                                                          action:@selector(onOpenRecordingsDir:)];
    [root addSubview:openRecBtn];

    [NSLayoutConstraint activateConstraints:@[
        [iconView.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
        [iconView.topAnchor constraintEqualToAnchor:root.topAnchor constant:56],
        [iconView.widthAnchor constraintEqualToConstant:76],
        [iconView.heightAnchor constraintEqualToConstant:76],

        [self.appNameLabel.topAnchor constraintEqualToAnchor:iconView.bottomAnchor constant:12],
        [self.appNameLabel.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],

        [self.versionLabel.topAnchor constraintEqualToAnchor:self.appNameLabel.bottomAnchor constant:4],
        [self.versionLabel.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],

        [self.descLabel.topAnchor constraintEqualToAnchor:self.versionLabel.bottomAnchor constant:12],
        [self.descLabel.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
        [self.descLabel.widthAnchor constraintLessThanOrEqualToConstant:460],

        [self.highlightsCard.topAnchor constraintEqualToAnchor:self.descLabel.bottomAnchor constant:22],
        [self.highlightsCard.centerXAnchor constraintEqualToAnchor:root.centerXAnchor],
        [self.highlightsCard.widthAnchor constraintEqualToConstant:500],

        [self.highlightsLabel.topAnchor constraintEqualToAnchor:self.highlightsCard.topAnchor constant:16],
        [self.highlightsLabel.leadingAnchor constraintEqualToAnchor:self.highlightsCard.leadingAnchor constant:18],
        [self.highlightsLabel.trailingAnchor constraintEqualToAnchor:self.highlightsCard.trailingAnchor constant:-18],
        [self.highlightsLabel.bottomAnchor constraintEqualToAnchor:self.highlightsCard.bottomAnchor constant:-16],

        [openDataBtn.topAnchor constraintEqualToAnchor:self.highlightsCard.bottomAnchor constant:22],
        [openDataBtn.trailingAnchor constraintEqualToAnchor:root.centerXAnchor constant:-8],
        [openDataBtn.heightAnchor constraintEqualToConstant:36],

        [openRecBtn.topAnchor constraintEqualToAnchor:self.highlightsCard.bottomAnchor constant:22],
        [openRecBtn.leadingAnchor constraintEqualToAnchor:root.centerXAnchor constant:8],
        [openRecBtn.heightAnchor constraintEqualToConstant:36],
    ]];

    [self refreshTheme];
}

- (void)refreshTheme {
    self.appNameLabel.textColor = [SyncTheme primaryTextColor];
    self.versionLabel.textColor = [SyncTheme accentColor];
    self.descLabel.textColor = [SyncTheme secondaryTextColor];
    self.highlightsLabel.textColor = [SyncTheme primaryTextColor];
    [SyncTheme applyCardStyleToView:self.highlightsCard cornerRadius:12.0];
}

- (void)onOpenDataDir:(id)sender {
    (void)sender;
    [[NSWorkspace sharedWorkspace] openURL:[[SyncStore sharedStore] appSupportDirectoryURL]];
}

- (void)onOpenRecordingsDir:(id)sender {
    (void)sender;
    [[NSWorkspace sharedWorkspace] openURL:[[SyncStore sharedStore] recordingsDirectoryURL]];
}

@end
