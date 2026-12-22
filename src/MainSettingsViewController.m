#import "MainSettingsViewController.h"
#import "PhotoLibraryService.h"
#import "SyncStore.h"
#import "SyncLogStore.h"
#import "SyncTheme.h"
#import <ServiceManagement/ServiceManagement.h>

@interface MainSettingsViewController ()

@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;

@property (nonatomic, strong) NSView *filterCard;
@property (nonatomic, strong) NSSwitch *excludeScreenshotSwitch;
@property (nonatomic, strong) NSSwitch *includeVideoSwitch;
@property (nonatomic, strong) NSSwitch *showSkippedSwitch;

@property (nonatomic, strong) NSView *scopeCard;
@property (nonatomic, strong) NSTextField *sinceValueLabel;

@property (nonatomic, strong) NSView *recCard;
@property (nonatomic, strong) NSPopUpButton *recFramePopup;
@property (nonatomic, strong) NSSwitch *recMicSwitch;
@property (nonatomic, strong) NSSwitch *recDuckSwitch;

@property (nonatomic, strong) NSView *appCard;
@property (nonatomic, strong) NSSwitch *launchAtLoginSwitch;
@property (nonatomic, strong) NSPopUpButton *themePopup;
@property (nonatomic, strong) NSTextField *feedbackLabel;

@property (nonatomic, strong) NSDateFormatter *dateFormatter;
@property (nonatomic, assign) BOOL isUpdatingUI;

@end

@implementation MainSettingsViewController

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 640, 540)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.dateFormatter = [[NSDateFormatter alloc] init];
    self.dateFormatter.dateFormat = @"dd/MM/yyyy HH:mm";

    [self buildUI];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onStoreDidChange:) name:SyncStoreDidChangeNotification object:nil];
    [self reloadFromStore];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onStoreDidChange:(NSNotification *)note {
    (void)note;
    [self reloadFromStore];
}

- (NSView *)addSwitchRowToCard:(NSView *)card
                         title:(NSString *)title
                      subtitle:(NSString *)subtitle
                        switch:(NSSwitch * __strong *)outSwitch
                        action:(SEL)action
                     topAnchor:(NSLayoutYAxisAnchor *)topAnchor
                   topConstant:(CGFloat)topConst {
    NSView *row = [[NSView alloc] initWithFrame:NSZeroRect];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:row];

    NSTextField *t = [NSTextField labelWithString:title];
    t.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    t.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:t];

    NSTextField *s = [NSTextField labelWithString:subtitle];
    s.font = [NSFont systemFontOfSize:11];
    s.textColor = [SyncTheme mutedTextColor];
    s.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:s];

    NSSwitch *sw = [[NSSwitch alloc] initWithFrame:NSZeroRect];
    sw.target = self;
    sw.action = action;
    sw.controlSize = NSControlSizeSmall;
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:sw];

    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:topAnchor constant:topConst],
        [row.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [row.heightAnchor constraintEqualToConstant:40],

        [t.topAnchor constraintEqualToAnchor:row.topAnchor constant:2],
        [t.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
        [t.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor constant:-12],

        [s.topAnchor constraintEqualToAnchor:t.bottomAnchor constant:2],
        [s.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
        [s.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor constant:-12],

        [sw.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [sw.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
    ]];

    *outSwitch = sw;
    return row;
}

- (void)buildUI {
    NSView *root = self.view;

    self.titleLabel = [NSTextField labelWithString:@"Cài đặt"];
    self.titleLabel.font = [NSFont systemFontOfSize:22 weight:NSFontWeightBold];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.titleLabel];

    self.subtitleLabel = [NSTextField labelWithString:@"Mọi thay đổi được lưu tự động và đồng bộ ngay với Menu Bar Popover"];
    self.subtitleLabel.font = [NSFont systemFontOfSize:12];
    self.subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.subtitleLabel];

    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scroll.hasVerticalScroller = YES;
    scroll.drawsBackground = NO;
    scroll.borderType = NSNoBorder;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:scroll];

    NSView *doc = [[NSView alloc] initWithFrame:NSZeroRect];
    doc.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.documentView = doc;

    // 1. Filter card
    self.filterCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.filterCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.filterCard cornerRadius:12.0];
    [doc addSubview:self.filterCard];

    NSTextField *fHdr = [NSTextField labelWithString:@"BỘ LỌC ẢNH & VIDEO"];
    fHdr.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    fHdr.textColor = [SyncTheme mutedTextColor];
    fHdr.translatesAutoresizingMaskIntoConstraints = NO;
    [self.filterCard addSubview:fHdr];

    NSSwitch *sw1 = nil, *sw2 = nil, *sw3 = nil;
    NSView *fr1 = [self addSwitchRowToCard:self.filterCard
                                     title:@"Bỏ qua ảnh chụp màn hình (Screenshot)"
                                  subtitle:@"Không đưa ảnh chụp màn hình Mac vào danh sách gửi sang iPhone"
                                    switch:&sw1
                                    action:@selector(onFilterSwitchChanged:)
                                 topAnchor:fHdr.bottomAnchor
                               topConstant:6];
    NSView *fr2 = [self addSwitchRowToCard:self.filterCard
                                     title:@"Bao gồm Video thường"
                                  subtitle:@"Ngoài Live Photo & ảnh tĩnh, theo dõi thêm video từ Photos"
                                    switch:&sw2
                                    action:@selector(onFilterSwitchChanged:)
                                 topAnchor:fr1.bottomAnchor
                               topConstant:4];
    NSView *fr3 = [self addSwitchRowToCard:self.filterCard
                                     title:@"Hiện ảnh đã bỏ qua trong danh sách chờ"
                                  subtitle:@"Hiển thị kèm nhãn vàng để khôi phục nhanh ngay từ Popover/Home"
                                    switch:&sw3
                                    action:@selector(onFilterSwitchChanged:)
                                 topAnchor:fr2.bottomAnchor
                               topConstant:4];
    self.excludeScreenshotSwitch = sw1;
    self.includeVideoSwitch = sw2;
    self.showSkippedSwitch = sw3;

    [NSLayoutConstraint activateConstraints:@[
        [fHdr.topAnchor constraintEqualToAnchor:self.filterCard.topAnchor constant:12],
        [fHdr.leadingAnchor constraintEqualToAnchor:self.filterCard.leadingAnchor constant:16],
        [fr3.bottomAnchor constraintEqualToAnchor:self.filterCard.bottomAnchor constant:-10],
    ]];

    // 2. Scope card
    self.scopeCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.scopeCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.scopeCard cornerRadius:12.0];
    [doc addSubview:self.scopeCard];

    NSTextField *sHdr = [NSTextField labelWithString:@"MỐC THỜI GIAN THEO DÕI"];
    sHdr.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    sHdr.textColor = [SyncTheme mutedTextColor];
    sHdr.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scopeCard addSubview:sHdr];

    self.sinceValueLabel = [NSTextField labelWithString:@""];
    self.sinceValueLabel.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
    self.sinceValueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scopeCard addSubview:self.sinceValueLabel];

    NSButton *nowBtn = [NSButton buttonWithTitle:@"Từ lúc này" target:self action:@selector(onSinceNow:)];
    NSButton *h24Btn = [NSButton buttonWithTitle:@"Quét 24 giờ" target:self action:@selector(onSince24h:)];
    NSButton *d7Btn = [NSButton buttonWithTitle:@"Quét 7 ngày" target:self action:@selector(onSince7d:)];
    NSButton *allBtn = [NSButton buttonWithTitle:@"Tất cả" target:self action:@selector(onSinceAll:)];
    NSButton *markBtn = [NSButton buttonWithTitle:@"Đánh dấu tất cả đã sync" target:self action:@selector(onMarkAllSynced:)];
    for (NSButton *b in @[nowBtn, h24Btn, d7Btn, allBtn, markBtn]) {
        b.bezelStyle = NSBezelStyleRounded;
        b.controlSize = NSControlSizeSmall;
        b.translatesAutoresizingMaskIntoConstraints = NO;
        [self.scopeCard addSubview:b];
    }

    [NSLayoutConstraint activateConstraints:@[
        [sHdr.topAnchor constraintEqualToAnchor:self.scopeCard.topAnchor constant:12],
        [sHdr.leadingAnchor constraintEqualToAnchor:self.scopeCard.leadingAnchor constant:16],

        [self.sinceValueLabel.topAnchor constraintEqualToAnchor:sHdr.bottomAnchor constant:6],
        [self.sinceValueLabel.leadingAnchor constraintEqualToAnchor:self.scopeCard.leadingAnchor constant:16],

        [nowBtn.topAnchor constraintEqualToAnchor:self.sinceValueLabel.bottomAnchor constant:10],
        [nowBtn.leadingAnchor constraintEqualToAnchor:self.scopeCard.leadingAnchor constant:16],
        [h24Btn.centerYAnchor constraintEqualToAnchor:nowBtn.centerYAnchor],
        [h24Btn.leadingAnchor constraintEqualToAnchor:nowBtn.trailingAnchor constant:6],
        [d7Btn.centerYAnchor constraintEqualToAnchor:nowBtn.centerYAnchor],
        [d7Btn.leadingAnchor constraintEqualToAnchor:h24Btn.trailingAnchor constant:6],
        [allBtn.centerYAnchor constraintEqualToAnchor:nowBtn.centerYAnchor],
        [allBtn.leadingAnchor constraintEqualToAnchor:d7Btn.trailingAnchor constant:6],
        [markBtn.centerYAnchor constraintEqualToAnchor:nowBtn.centerYAnchor],
        [markBtn.leadingAnchor constraintEqualToAnchor:allBtn.trailingAnchor constant:10],
        [nowBtn.bottomAnchor constraintEqualToAnchor:self.scopeCard.bottomAnchor constant:-12],
    ]];

    // 3. Recorder defaults card
    self.recCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.recCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.recCard cornerRadius:12.0];
    [doc addSubview:self.recCard];

    NSTextField *rHdr = [NSTextField labelWithString:@"QUAY MÀN HÌNH MẶC ĐỊNH"];
    rHdr.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    rHdr.textColor = [SyncTheme mutedTextColor];
    rHdr.translatesAutoresizingMaskIntoConstraints = NO;
    [self.recCard addSubview:rHdr];

    NSTextField *rfLbl = [NSTextField labelWithString:@"Khung hình mặc định"];
    rfLbl.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    rfLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.recCard addSubview:rfLbl];

    self.recFramePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.recFramePopup addItemsWithTitles:@[
        @"Tự động theo cửa sổ (720p)",
        @"Tự động theo cửa sổ (1080p)",
        @"Cố định Ngang 16:9",
        @"Cố định Dọc 9:16"
    ]];
    self.recFramePopup.controlSize = NSControlSizeSmall;
    self.recFramePopup.target = self;
    self.recFramePopup.action = @selector(onRecorderDefaultsChanged:);
    self.recFramePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.recCard addSubview:self.recFramePopup];

    NSSwitch *rmSw = nil, *rdSw = nil;
    NSView *rr1 = [self addSwitchRowToCard:self.recCard
                                     title:@"Bật Microphone mặc định"
                                  subtitle:@"Tự động thu âm 2 chiều khi bắt đầu quay FaceTime"
                                    switch:&rmSw
                                    action:@selector(onRecorderDefaultsChanged:)
                                 topAnchor:rfLbl.bottomAnchor
                               topConstant:10];
    NSView *rr2 = [self addSwitchRowToCard:self.recCard
                                     title:@"Bật Auto-Ducking mặc định"
                                  subtitle:@"Giảm nhẹ âm lượng loa khi bạn nói để hạn chế vọng tiếng"
                                    switch:&rdSw
                                    action:@selector(onRecorderDefaultsChanged:)
                                 topAnchor:rr1.bottomAnchor
                               topConstant:4];
    self.recMicSwitch = rmSw;
    self.recDuckSwitch = rdSw;

    [NSLayoutConstraint activateConstraints:@[
        [rHdr.topAnchor constraintEqualToAnchor:self.recCard.topAnchor constant:12],
        [rHdr.leadingAnchor constraintEqualToAnchor:self.recCard.leadingAnchor constant:16],

        [rfLbl.topAnchor constraintEqualToAnchor:rHdr.bottomAnchor constant:10],
        [rfLbl.leadingAnchor constraintEqualToAnchor:self.recCard.leadingAnchor constant:16],
        [self.recFramePopup.centerYAnchor constraintEqualToAnchor:rfLbl.centerYAnchor],
        [self.recFramePopup.trailingAnchor constraintEqualToAnchor:self.recCard.trailingAnchor constant:-16],
        [self.recFramePopup.widthAnchor constraintEqualToConstant:210],

        [rr2.bottomAnchor constraintEqualToAnchor:self.recCard.bottomAnchor constant:-10],
    ]];

    // 4. App & Theme card
    self.appCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.appCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.appCard cornerRadius:12.0];
    [doc addSubview:self.appCard];

    NSTextField *aHdr = [NSTextField labelWithString:@"ỨNG DỤNG & GIAO DIỆN"];
    aHdr.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    aHdr.textColor = [SyncTheme mutedTextColor];
    aHdr.translatesAutoresizingMaskIntoConstraints = NO;
    [self.appCard addSubview:aHdr];

    NSSwitch *loginSw = nil;
    NSView *ar1 = [self addSwitchRowToCard:self.appCard
                                     title:@"Khởi động cùng macOS"
                                  subtitle:@"Chạy ngầm sẵn trên Menu Bar khi mở máy"
                                    switch:&loginSw
                                    action:@selector(onToggleLaunchAtLogin:)
                                 topAnchor:aHdr.bottomAnchor
                               topConstant:6];
    self.launchAtLoginSwitch = loginSw;

    NSTextField *thLbl = [NSTextField labelWithString:@"Chế độ giao diện cửa sổ"];
    thLbl.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    thLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.appCard addSubview:thLbl];

    self.themePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.themePopup addItemsWithTitles:@[@"Tối sâu (chuẩn WARP)", @"Theo hệ thống macOS"]];
    self.themePopup.controlSize = NSControlSizeSmall;
    self.themePopup.target = self;
    self.themePopup.action = @selector(onThemeChanged:);
    self.themePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.appCard addSubview:self.themePopup];

    self.feedbackLabel = [NSTextField labelWithString:@""];
    self.feedbackLabel.font = [NSFont systemFontOfSize:11];
    self.feedbackLabel.textColor = [SyncTheme mutedTextColor];
    self.feedbackLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.feedbackLabel];

    [NSLayoutConstraint activateConstraints:@[
        [aHdr.topAnchor constraintEqualToAnchor:self.appCard.topAnchor constant:12],
        [aHdr.leadingAnchor constraintEqualToAnchor:self.appCard.leadingAnchor constant:16],

        [thLbl.topAnchor constraintEqualToAnchor:ar1.bottomAnchor constant:10],
        [thLbl.leadingAnchor constraintEqualToAnchor:self.appCard.leadingAnchor constant:16],
        [self.themePopup.centerYAnchor constraintEqualToAnchor:thLbl.centerYAnchor],
        [self.themePopup.trailingAnchor constraintEqualToAnchor:self.appCard.trailingAnchor constant:-16],
        [self.themePopup.widthAnchor constraintEqualToConstant:190],
        [thLbl.bottomAnchor constraintEqualToAnchor:self.appCard.bottomAnchor constant:-14],
    ]];

    // Layout document view inside scroll view
    [NSLayoutConstraint activateConstraints:@[
        [self.titleLabel.topAnchor constraintEqualToAnchor:root.topAnchor constant:24],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],

        [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:2],
        [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],

        [scroll.topAnchor constraintEqualToAnchor:self.subtitleLabel.bottomAnchor constant:14],
        [scroll.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.feedbackLabel.topAnchor constant:-6],

        [doc.topAnchor constraintEqualToAnchor:scroll.contentView.topAnchor],
        [doc.leadingAnchor constraintEqualToAnchor:scroll.contentView.leadingAnchor],
        [doc.trailingAnchor constraintEqualToAnchor:scroll.contentView.trailingAnchor],
        [doc.widthAnchor constraintEqualToAnchor:scroll.widthAnchor],

        [self.filterCard.topAnchor constraintEqualToAnchor:doc.topAnchor constant:2],
        [self.filterCard.leadingAnchor constraintEqualToAnchor:doc.leadingAnchor constant:22],
        [self.filterCard.trailingAnchor constraintEqualToAnchor:doc.trailingAnchor constant:-22],

        [self.scopeCard.topAnchor constraintEqualToAnchor:self.filterCard.bottomAnchor constant:12],
        [self.scopeCard.leadingAnchor constraintEqualToAnchor:doc.leadingAnchor constant:22],
        [self.scopeCard.trailingAnchor constraintEqualToAnchor:doc.trailingAnchor constant:-22],

        [self.recCard.topAnchor constraintEqualToAnchor:self.scopeCard.bottomAnchor constant:12],
        [self.recCard.leadingAnchor constraintEqualToAnchor:doc.leadingAnchor constant:22],
        [self.recCard.trailingAnchor constraintEqualToAnchor:doc.trailingAnchor constant:-22],

        [self.appCard.topAnchor constraintEqualToAnchor:self.recCard.bottomAnchor constant:12],
        [self.appCard.leadingAnchor constraintEqualToAnchor:doc.leadingAnchor constant:22],
        [self.appCard.trailingAnchor constraintEqualToAnchor:doc.trailingAnchor constant:-22],
        [self.appCard.bottomAnchor constraintEqualToAnchor:doc.bottomAnchor constant:-12],

        [self.feedbackLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.feedbackLabel.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-10],
    ]];

    [self refreshTheme];
}

- (void)refreshTheme {
    self.titleLabel.textColor = [SyncTheme primaryTextColor];
    self.subtitleLabel.textColor = [SyncTheme secondaryTextColor];
    self.sinceValueLabel.textColor = [SyncTheme primaryTextColor];
    [SyncTheme applyCardStyleToView:self.filterCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.scopeCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.recCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.appCard cornerRadius:12.0];
}

- (void)reloadFromStore {
    self.isUpdatingUI = YES;
    SyncStore *store = [SyncStore sharedStore];
    self.excludeScreenshotSwitch.state = store.excludeScreenshots ? NSControlStateValueOn : NSControlStateValueOff;
    self.includeVideoSwitch.state = store.includeVideos ? NSControlStateValueOn : NSControlStateValueOff;
    self.showSkippedSwitch.state = store.showSkippedAssets ? NSControlStateValueOn : NSControlStateValueOff;

    NSString *sinceStr = store.syncSinceDate ? [self.dateFormatter stringFromDate:store.syncSinceDate] : @"Từ đầu (tất cả ảnh chưa sync)";
    self.sinceValueLabel.stringValue = [NSString stringWithFormat:@"Đang theo dõi từ: %@", sinceStr];

    [self.recFramePopup selectItemAtIndex:MAX(0, MIN(3, store.recFrameMode))];
    self.recMicSwitch.state = store.recEnableMic ? NSControlStateValueOn : NSControlStateValueOff;
    self.recDuckSwitch.state = store.recAutoDucking ? NSControlStateValueOn : NSControlStateValueOff;

    self.launchAtLoginSwitch.state = ([SMAppService mainAppService].status == SMAppServiceStatusEnabled)
        ? NSControlStateValueOn : NSControlStateValueOff;
    [self.themePopup selectItemAtIndex:MAX(0, MIN(1, store.appThemeMode))];
    self.isUpdatingUI = NO;
}

#pragma mark - Actions

- (void)onFilterSwitchChanged:(id)sender {
    (void)sender;
    if (self.isUpdatingUI) return;
    SyncStore *store = [SyncStore sharedStore];
    store.excludeScreenshots = (self.excludeScreenshotSwitch.state == NSControlStateValueOn);
    store.includeVideos = (self.includeVideoSwitch.state == NSControlStateValueOn);
    store.showSkippedAssets = (self.showSkippedSwitch.state == NSControlStateValueOn);
    [store save];
    self.feedbackLabel.stringValue = @"Đã lưu bộ lọc ảnh & video.";
}

- (void)onSinceNow:(id)sender {
    (void)sender;
    [[SyncStore sharedStore] resetSyncSinceDate:[NSDate date] clearPending:YES];
    self.feedbackLabel.stringValue = @"Đã đặt mốc theo dõi từ lúc này.";
    [[SyncLogStore sharedStore] logCategory:@"SETTINGS" message:@"Đặt mốc theo dõi từ lúc này."];
}

- (void)onSince24h:(id)sender {
    (void)sender;
    [[SyncStore sharedStore] resetSyncSinceDate:[NSDate dateWithTimeIntervalSinceNow:-24 * 3600] clearPending:NO];
    self.feedbackLabel.stringValue = @"Đã chuyển sang quét lại 24 giờ gần đây.";
}

- (void)onSince7d:(id)sender {
    (void)sender;
    [[SyncStore sharedStore] resetSyncSinceDate:[NSDate dateWithTimeIntervalSinceNow:-7 * 24 * 3600] clearPending:NO];
    self.feedbackLabel.stringValue = @"Đã chuyển sang quét lại 7 ngày gần đây.";
}

- (void)onSinceAll:(id)sender {
    (void)sender;
    [[SyncStore sharedStore] resetSyncSinceDate:nil clearPending:NO];
    self.feedbackLabel.stringValue = @"Đã chuyển sang quét tất cả ảnh chưa sync.";
}

- (void)onMarkAllSynced:(id)sender {
    (void)sender;
    NSArray<PendingMediaItem *> *items = [[PhotoLibraryService sharedService] fetchPendingItems];
    if (items.count == 0) {
        self.feedbackLabel.stringValue = @"Không có mục nào đang chờ để đánh dấu.";
        return;
    }
    NSMutableArray<NSString *> *ids = [NSMutableArray arrayWithCapacity:items.count];
    for (PendingMediaItem *m in items) [ids addObject:m.localIdentifier];
    [[SyncStore sharedStore] markAssetsAsSynced:ids];
    self.feedbackLabel.stringValue = [NSString stringWithFormat:@"Đã đánh dấu %lu mục là đã sync.", (unsigned long)ids.count];
    [[SyncLogStore sharedStore] logCategory:@"SETTINGS" message:self.feedbackLabel.stringValue];
}

- (void)onRecorderDefaultsChanged:(id)sender {
    (void)sender;
    if (self.isUpdatingUI) return;
    SyncStore *store = [SyncStore sharedStore];
    store.recFrameMode = MAX(0, MIN(3, self.recFramePopup.indexOfSelectedItem));
    store.recResolution1080p = (store.recFrameMode == 1);
    store.recEnableMic = (self.recMicSwitch.state == NSControlStateValueOn);
    store.recAutoDucking = (self.recDuckSwitch.state == NSControlStateValueOn);
    [store save];
    self.feedbackLabel.stringValue = @"Đã lưu mặc định quay màn hình.";
}

- (void)onToggleLaunchAtLogin:(id)sender {
    (void)sender;
    if (self.isUpdatingUI) return;
    SMAppService *svc = [SMAppService mainAppService];
    NSError *err = nil;
    if (self.launchAtLoginSwitch.state == NSControlStateValueOn) {
        [svc registerAndReturnError:&err];
    } else {
        [svc unregisterAndReturnError:&err];
    }
    if (err) {
        self.feedbackLabel.stringValue = [NSString stringWithFormat:@"Không cập nhật được Login Item: %@", err.localizedDescription];
        [self reloadFromStore];
    } else {
        self.feedbackLabel.stringValue = @"Đã cập nhật tuỳ chọn khởi động cùng macOS.";
    }
}

- (void)onThemeChanged:(id)sender {
    (void)sender;
    if (self.isUpdatingUI) return;
    SyncStore *store = [SyncStore sharedStore];
    store.appThemeMode = MAX(0, MIN(1, self.themePopup.indexOfSelectedItem));
    [store save];
    [self.delegate mainSettingsDidChangeTheme];
    self.feedbackLabel.stringValue = @"Đã áp dụng giao diện mới.";
}

@end
