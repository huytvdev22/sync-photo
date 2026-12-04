#import "PopoverViewController.h"
#import "PhotoLibraryService.h"
#import "AirDropCoordinator.h"
#import "SyncStore.h"
#import <ServiceManagement/ServiceManagement.h>

@interface MediaRowCellView : NSTableCellView
@property (nonatomic, strong) NSButton *checkbox;
@property (nonatomic, strong) NSImageView *thumbView;
@property (nonatomic, strong) NSTextField *titleField;
@property (nonatomic, strong) NSTextField *badgeField;
@property (nonatomic, strong) NSTextField *subtitleField;
@property (nonatomic, copy) NSString *assetID;
@end

@implementation MediaRowCellView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _checkbox = [NSButton checkboxWithTitle:@"" target:nil action:nil];
        _checkbox.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_checkbox];

        _thumbView = [[NSImageView alloc] initWithFrame:NSZeroRect];
        _thumbView.imageScaling = NSImageScaleProportionallyUpOrDown;
        _thumbView.wantsLayer = YES;
        _thumbView.layer.cornerRadius = 6.0;
        _thumbView.layer.masksToBounds = YES;
        _thumbView.layer.backgroundColor = [NSColor quaternaryLabelColor].CGColor;
        _thumbView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_thumbView];

        _titleField = [NSTextField labelWithString:@""];
        _titleField.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
        _titleField.lineBreakMode = NSLineBreakByTruncatingMiddle;
        _titleField.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_titleField];

        _badgeField = [NSTextField labelWithString:@""];
        _badgeField.font = [NSFont systemFontOfSize:9.5 weight:NSFontWeightBold];
        _badgeField.alignment = NSTextAlignmentCenter;
        _badgeField.wantsLayer = YES;
        _badgeField.layer.cornerRadius = 4.0;
        _badgeField.layer.masksToBounds = YES;
        _badgeField.translatesAutoresizingMaskIntoConstraints = NO;
        [_badgeField setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
        [_badgeField setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
        [self addSubview:_badgeField];

        _subtitleField = [NSTextField labelWithString:@""];
        _subtitleField.font = [NSFont systemFontOfSize:11];
        _subtitleField.textColor = [NSColor secondaryLabelColor];
        _subtitleField.lineBreakMode = NSLineBreakByTruncatingTail;
        _subtitleField.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_subtitleField];

        [NSLayoutConstraint activateConstraints:@[
            [_checkbox.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
            [_checkbox.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_checkbox.widthAnchor constraintEqualToConstant:20],

            [_thumbView.leadingAnchor constraintEqualToAnchor:_checkbox.trailingAnchor constant:6],
            [_thumbView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_thumbView.widthAnchor constraintEqualToConstant:44],
            [_thumbView.heightAnchor constraintEqualToConstant:44],

            [_titleField.topAnchor constraintEqualToAnchor:self.topAnchor constant:10],
            [_titleField.leadingAnchor constraintEqualToAnchor:_thumbView.trailingAnchor constant:10],
            [_titleField.trailingAnchor constraintLessThanOrEqualToAnchor:_badgeField.leadingAnchor constant:-6],

            [_badgeField.centerYAnchor constraintEqualToAnchor:_titleField.centerYAnchor],
            [_badgeField.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10],
            [_badgeField.widthAnchor constraintGreaterThanOrEqualToConstant:42],

            [_subtitleField.topAnchor constraintEqualToAnchor:_titleField.bottomAnchor constant:3],
            [_subtitleField.leadingAnchor constraintEqualToAnchor:_titleField.leadingAnchor],
            [_subtitleField.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10],
        ]];
    }
    return self;
}

@end

@interface PopoverViewController () <NSTableViewDataSource, NSTableViewDelegate, AirDropCoordinatorDelegate>

@property (nonatomic, strong) AirDropCoordinator *airDropCoordinator;
@property (nonatomic, strong) NSArray<PendingMediaItem *> *items;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedIDs;
@property (nonatomic, assign) BOOL initializedSelectionOnce;

@property (nonatomic, strong) NSDateFormatter *shortDateFormatter;
@property (nonatomic, strong) NSDateFormatter *rowDateFormatter;

// UI Controls
@property (nonatomic, strong) NSTextField *headerSubtitleLabel;
@property (nonatomic, strong) NSButton *settingsButton;
@property (nonatomic, strong) NSButton *refreshButton;

@property (nonatomic, strong) NSView *confirmBannerView;
@property (nonatomic, strong) NSTextField *confirmLabel;
@property (nonatomic, strong) NSLayoutConstraint *confirmBannerHeightConstraint;

@property (nonatomic, strong) NSButton *selectAllCheckbox;
@property (nonatomic, strong) NSButton *skipSelectedButton;

@property (nonatomic, strong) NSScrollView *tableScrollView;
@property (nonatomic, strong) NSTableView *tableView;

@property (nonatomic, strong) NSView *emptyStateView;
@property (nonatomic, strong) NSTextField *emptyTitleLabel;
@property (nonatomic, strong) NSTextField *emptyDescLabel;
@property (nonatomic, strong) NSButton *openPrivacyButton;

@property (nonatomic, strong) NSTextField *footerStatusLabel;
@property (nonatomic, strong) NSButton *sendButton;

@end

@implementation PopoverViewController

- (void)loadView {
    NSView *root = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 420, 540)];
    self.view = root;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.items = @[];
    self.selectedIDs = [NSMutableSet set];
    self.airDropCoordinator = [[AirDropCoordinator alloc] init];
    self.airDropCoordinator.delegate = self;

    self.shortDateFormatter = [[NSDateFormatter alloc] init];
    self.shortDateFormatter.dateFormat = @"dd/MM HH:mm";

    self.rowDateFormatter = [[NSDateFormatter alloc] init];
    self.rowDateFormatter.dateFormat = @"dd/MM/yyyy HH:mm:ss";

    [self buildUI];

    __weak typeof(self) weakSelf = self;
    [PhotoLibraryService sharedService].onLibraryChanged = ^{
        [weakSelf reloadDataAndNotify];
    };

    [[PhotoLibraryService sharedService] requestAuthorizationWithCompletion:^(BOOL authorized, PHAuthorizationStatus status) {
        (void)authorized; (void)status;
        [weakSelf reloadDataAndNotify];
    }];
}

- (void)buildUI {
    NSView *root = self.view;

    // 1. Header
    NSTextField *titleLabel = [NSTextField labelWithString:@"SyncPhoto"];
    titleLabel.font = [NSFont systemFontOfSize:15 weight:NSFontWeightBold];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:titleLabel];

    self.headerSubtitleLabel = [NSTextField labelWithString:@"Đang kiểm tra thư viện Photos..."];
    self.headerSubtitleLabel.font = [NSFont systemFontOfSize:11];
    self.headerSubtitleLabel.textColor = [NSColor secondaryLabelColor];
    self.headerSubtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.headerSubtitleLabel];

    self.refreshButton = [self iconButtonWithSymbol:@"arrow.clockwise"
                                      fallbackTitle:@"↻"
                                            toolTip:@"Làm mới danh sách"
                                             action:@selector(onRefresh:)];
    [root addSubview:self.refreshButton];

    self.settingsButton = [self iconButtonWithSymbol:@"gearshape"
                                       fallbackTitle:@"⚙"
                                             toolTip:@"Tuỳ chọn"
                                              action:@selector(onShowSettingsMenu:)];
    [root addSubview:self.settingsButton];

    // 2. Banner xác nhận đã nhận trên iPhone
    self.confirmBannerView = [[NSView alloc] initWithFrame:NSZeroRect];
    self.confirmBannerView.wantsLayer = YES;
    self.confirmBannerView.layer.backgroundColor = [[NSColor systemBlueColor] colorWithAlphaComponent:0.12].CGColor;
    self.confirmBannerView.layer.borderColor = [[NSColor systemBlueColor] colorWithAlphaComponent:0.35].CGColor;
    self.confirmBannerView.layer.borderWidth = 1.0;
    self.confirmBannerView.layer.cornerRadius = 8.0;
    self.confirmBannerView.hidden = YES;
    self.confirmBannerView.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.confirmBannerView];

    self.confirmLabel = [NSTextField wrappingLabelWithString:@""];
    self.confirmLabel.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    self.confirmLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmBannerView addSubview:self.confirmLabel];

    NSButton *confirmDoneBtn = [NSButton buttonWithTitle:@"Đã nhận (Xong)" target:self action:@selector(onConfirmReceived:)];
    confirmDoneBtn.bezelStyle = NSBezelStyleRounded;
    confirmDoneBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmBannerView addSubview:confirmDoneBtn];

    NSButton *resendBtn = [NSButton buttonWithTitle:@"Gửi lại" target:self action:@selector(onResendPending:)];
    resendBtn.bezelStyle = NSBezelStyleRounded;
    resendBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmBannerView addSubview:resendBtn];

    NSButton *dismissConfirmBtn = [NSButton buttonWithTitle:@"Để sau" target:self action:@selector(onDismissConfirmation:)];
    dismissConfirmBtn.bezelStyle = NSBezelStyleRounded;
    dismissConfirmBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmBannerView addSubview:dismissConfirmBtn];

    self.confirmBannerHeightConstraint = [self.confirmBannerView.heightAnchor constraintEqualToConstant:0];

    [NSLayoutConstraint activateConstraints:@[
        [self.confirmLabel.topAnchor constraintEqualToAnchor:self.confirmBannerView.topAnchor constant:8],
        [self.confirmLabel.leadingAnchor constraintEqualToAnchor:self.confirmBannerView.leadingAnchor constant:10],
        [self.confirmLabel.trailingAnchor constraintEqualToAnchor:self.confirmBannerView.trailingAnchor constant:-10],

        [confirmDoneBtn.topAnchor constraintEqualToAnchor:self.confirmLabel.bottomAnchor constant:8],
        [confirmDoneBtn.leadingAnchor constraintEqualToAnchor:self.confirmBannerView.leadingAnchor constant:10],

        [resendBtn.centerYAnchor constraintEqualToAnchor:confirmDoneBtn.centerYAnchor],
        [resendBtn.leadingAnchor constraintEqualToAnchor:confirmDoneBtn.trailingAnchor constant:6],

        [dismissConfirmBtn.centerYAnchor constraintEqualToAnchor:confirmDoneBtn.centerYAnchor],
        [dismissConfirmBtn.leadingAnchor constraintEqualToAnchor:resendBtn.trailingAnchor constant:6],
    ]];

    // 3. Thanh chọn tất cả + bỏ qua
    self.selectAllCheckbox = [NSButton checkboxWithTitle:@"Chọn tất cả" target:self action:@selector(onToggleSelectAll:)];
    self.selectAllCheckbox.allowsMixedState = YES;
    self.selectAllCheckbox.font = [NSFont systemFontOfSize:12];
    self.selectAllCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.selectAllCheckbox];

    self.skipSelectedButton = [NSButton buttonWithTitle:@"Bỏ qua đã chọn" target:self action:@selector(onSkipSelected:)];
    self.skipSelectedButton.bezelStyle = NSBezelStyleRounded;
    self.skipSelectedButton.controlSize = NSControlSizeSmall;
    self.skipSelectedButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.skipSelectedButton];

    // 4. Table view danh sách ảnh
    self.tableScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    self.tableScrollView.hasVerticalScroller = YES;
    self.tableScrollView.borderType = NSBezelBorder;
    self.tableScrollView.translatesAutoresizingMaskIntoConstraints = NO;

    self.tableView = [[NSTableView alloc] initWithFrame:NSZeroRect];
    NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"MediaColumn"];
    col.width = 390;
    [self.tableView addTableColumn:col];
    self.tableView.headerView = nil;
    self.tableView.rowHeight = 58.0;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.target = self;
    self.tableView.action = @selector(onTableRowClicked:);
    self.tableScrollView.documentView = self.tableView;
    [root addSubview:self.tableScrollView];

    // 5. Empty / Permission view
    self.emptyStateView = [[NSView alloc] initWithFrame:NSZeroRect];
    self.emptyStateView.translatesAutoresizingMaskIntoConstraints = NO;
    self.emptyStateView.hidden = YES;
    [root addSubview:self.emptyStateView];

    self.emptyTitleLabel = [NSTextField labelWithString:@""];
    self.emptyTitleLabel.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    self.emptyTitleLabel.alignment = NSTextAlignmentCenter;
    self.emptyTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.emptyStateView addSubview:self.emptyTitleLabel];

    self.emptyDescLabel = [NSTextField wrappingLabelWithString:@""];
    self.emptyDescLabel.font = [NSFont systemFontOfSize:11.5];
    self.emptyDescLabel.textColor = [NSColor secondaryLabelColor];
    self.emptyDescLabel.alignment = NSTextAlignmentCenter;
    self.emptyDescLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.emptyStateView addSubview:self.emptyDescLabel];

    self.openPrivacyButton = [NSButton buttonWithTitle:@"Mở Cài đặt Quyền Photos"
                                                target:self
                                                action:@selector(onOpenPhotosPrivacy:)];
    self.openPrivacyButton.bezelStyle = NSBezelStyleRounded;
    self.openPrivacyButton.hidden = YES;
    self.openPrivacyButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.emptyStateView addSubview:self.openPrivacyButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.emptyTitleLabel.centerXAnchor constraintEqualToAnchor:self.emptyStateView.centerXAnchor],
        [self.emptyTitleLabel.centerYAnchor constraintEqualToAnchor:self.emptyStateView.centerYAnchor constant:-22],
        [self.emptyTitleLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.emptyStateView.leadingAnchor constant:20],
        [self.emptyTitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.emptyStateView.trailingAnchor constant:-20],

        [self.emptyDescLabel.topAnchor constraintEqualToAnchor:self.emptyTitleLabel.bottomAnchor constant:6],
        [self.emptyDescLabel.centerXAnchor constraintEqualToAnchor:self.emptyStateView.centerXAnchor],
        [self.emptyDescLabel.widthAnchor constraintLessThanOrEqualToConstant:340],

        [self.openPrivacyButton.topAnchor constraintEqualToAnchor:self.emptyDescLabel.bottomAnchor constant:12],
        [self.openPrivacyButton.centerXAnchor constraintEqualToAnchor:self.emptyStateView.centerXAnchor],
    ]];

    // 6. Footer
    self.footerStatusLabel = [NSTextField labelWithString:@"Sẵn sàng"];
    self.footerStatusLabel.font = [NSFont systemFontOfSize:11];
    self.footerStatusLabel.textColor = [NSColor secondaryLabelColor];
    self.footerStatusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.footerStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.footerStatusLabel];

    self.sendButton = [NSButton buttonWithTitle:@"Gửi qua AirDrop" target:self action:@selector(onSendAirDrop:)];
    self.sendButton.bezelStyle = NSBezelStyleRounded;
    self.sendButton.keyEquivalent = @"\r";
    self.sendButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.sendButton];

    [NSLayoutConstraint activateConstraints:@[
        [titleLabel.topAnchor constraintEqualToAnchor:root.topAnchor constant:14],
        [titleLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:14],

        [self.headerSubtitleLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:2],
        [self.headerSubtitleLabel.leadingAnchor constraintEqualToAnchor:titleLabel.leadingAnchor],
        [self.headerSubtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.refreshButton.leadingAnchor constant:-8],

        [self.settingsButton.centerYAnchor constraintEqualToAnchor:titleLabel.bottomAnchor],
        [self.settingsButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-14],
        [self.settingsButton.widthAnchor constraintEqualToConstant:28],
        [self.settingsButton.heightAnchor constraintEqualToConstant:26],

        [self.refreshButton.centerYAnchor constraintEqualToAnchor:self.settingsButton.centerYAnchor],
        [self.refreshButton.trailingAnchor constraintEqualToAnchor:self.settingsButton.leadingAnchor constant:-6],
        [self.refreshButton.widthAnchor constraintEqualToConstant:28],
        [self.refreshButton.heightAnchor constraintEqualToConstant:26],

        [self.confirmBannerView.topAnchor constraintEqualToAnchor:self.headerSubtitleLabel.bottomAnchor constant:10],
        [self.confirmBannerView.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:14],
        [self.confirmBannerView.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-14],
        self.confirmBannerHeightConstraint,

        [self.selectAllCheckbox.topAnchor constraintEqualToAnchor:self.confirmBannerView.bottomAnchor constant:8],
        [self.selectAllCheckbox.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:14],

        [self.skipSelectedButton.centerYAnchor constraintEqualToAnchor:self.selectAllCheckbox.centerYAnchor],
        [self.skipSelectedButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-14],

        [self.tableScrollView.topAnchor constraintEqualToAnchor:self.selectAllCheckbox.bottomAnchor constant:8],
        [self.tableScrollView.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:14],
        [self.tableScrollView.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-14],
        [self.tableScrollView.bottomAnchor constraintEqualToAnchor:self.sendButton.topAnchor constant:-12],

        [self.emptyStateView.topAnchor constraintEqualToAnchor:self.tableScrollView.topAnchor],
        [self.emptyStateView.leadingAnchor constraintEqualToAnchor:self.tableScrollView.leadingAnchor],
        [self.emptyStateView.trailingAnchor constraintEqualToAnchor:self.tableScrollView.trailingAnchor],
        [self.emptyStateView.bottomAnchor constraintEqualToAnchor:self.tableScrollView.bottomAnchor],

        [self.sendButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-14],
        [self.sendButton.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-14],

        [self.footerStatusLabel.centerYAnchor constraintEqualToAnchor:self.sendButton.centerYAnchor],
        [self.footerStatusLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:14],
        [self.footerStatusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.sendButton.leadingAnchor constant:-10],
    ]];
}

- (NSButton *)iconButtonWithSymbol:(NSString *)symbolName
                     fallbackTitle:(NSString *)fallback
                           toolTip:(NSString *)toolTip
                            action:(SEL)action {
    NSImage *img = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:toolTip];
    NSButton *btn = img
        ? [NSButton buttonWithImage:img target:self action:action]
        : [NSButton buttonWithTitle:fallback target:self action:action];
    btn.bezelStyle = NSBezelStyleRounded;
    btn.toolTip = toolTip;
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    return btn;
}

#pragma mark - Reload & UI State

- (void)reloadDataAndNotify {
    PhotoLibraryService *photoSvc = [PhotoLibraryService sharedService];
    PHAuthorizationStatus authStatus = [photoSvc currentAuthorizationStatus];
    SyncStore *store = [SyncStore sharedStore];

    if (authStatus != PHAuthorizationStatusAuthorized && authStatus != PHAuthorizationStatusLimited) {
        self.items = @[];
        [self.selectedIDs removeAllObjects];
        [self.tableView reloadData];
        self.headerSubtitleLabel.stringValue = @"Chưa được cấp quyền Photos";
        self.emptyTitleLabel.stringValue = @"Cần quyền truy cập Photos";
        self.emptyDescLabel.stringValue = @"Hãy cấp quyền đọc thư viện ảnh trong System Settings > Privacy & Security > Photos rồi bấm làm mới.";
        self.openPrivacyButton.hidden = NO;
        self.emptyStateView.hidden = NO;
        self.tableScrollView.hidden = YES;
        self.selectAllCheckbox.enabled = NO;
        self.skipSelectedButton.enabled = NO;
        self.sendButton.enabled = NO;
        [self updateConfirmationBanner];
        [self.delegate popoverDidUpdatePendingCount:0 hasPendingConfirmation:(store.pendingConfirmationAssetIDs.count > 0)];
        return;
    }

    self.openPrivacyButton.hidden = YES;

    NSMutableSet<NSString *> *previousItemIDs = [NSMutableSet set];
    for (PendingMediaItem *oldItem in self.items) {
        [previousItemIDs addObject:oldItem.localIdentifier];
    }

    NSArray<PendingMediaItem *> *fetched = [photoSvc fetchPendingItems];
    self.items = fetched;

    // Giữ nguyên lựa chọn cũ, đồng thời tự động tick những ảnh mới chưa bỏ qua vừa xuất hiện.
    NSMutableSet<NSString *> *validIDs = [NSMutableSet setWithCapacity:fetched.count];
    for (PendingMediaItem *item in fetched) {
        [validIDs addObject:item.localIdentifier];
        if (!item.isSkipped && (!self.initializedSelectionOnce || ![previousItemIDs containsObject:item.localIdentifier])) {
            [self.selectedIDs addObject:item.localIdentifier];
        }
    }
    [self.selectedIDs intersectSet:validIDs];
    self.initializedSelectionOnce = YES;

    [self.tableView reloadData];
    [self updateUIStates];
}

- (void)updateConfirmationBanner {
    NSArray<NSString *> *pendingIDs = [SyncStore sharedStore].pendingConfirmationAssetIDs;
    BOOL hasPending = (pendingIDs.count > 0);
    self.confirmBannerView.hidden = !hasPending;
    self.confirmBannerHeightConstraint.constant = hasPending ? 74.0 : 0.0;
    if (hasPending) {
        self.confirmLabel.stringValue = [NSString stringWithFormat:@"Đã đẩy %lu mục qua AirDrop. iPhone đã nhận đủ chưa?",
                                         (unsigned long)pendingIDs.count];
    }
}

- (void)updateUIStates {
    SyncStore *store = [SyncStore sharedStore];
    NSString *sinceText = store.syncSinceDate ? [self.shortDateFormatter stringFromDate:store.syncSinceDate] : @"từ đầu";

    NSUInteger activeCount = 0;
    NSUInteger skippedVisibleCount = 0;
    BOOL hasSelectedSkipped = NO;
    BOOL hasSelectedActive = NO;

    for (PendingMediaItem *item in self.items) {
        BOOL selected = [self.selectedIDs containsObject:item.localIdentifier];
        if (item.isSkipped) {
            skippedVisibleCount++;
            if (selected) hasSelectedSkipped = YES;
        } else {
            activeCount++;
            if (selected) hasSelectedActive = YES;
        }
    }

    if (skippedVisibleCount > 0) {
        self.headerSubtitleLabel.stringValue = [NSString stringWithFormat:@"%lu chờ (%lu bỏ qua) · Mốc %@",
                                                (unsigned long)activeCount,
                                                (unsigned long)skippedVisibleCount,
                                                sinceText];
    } else {
        self.headerSubtitleLabel.stringValue = [NSString stringWithFormat:@"%lu ảnh chờ · Mốc từ %@",
                                                (unsigned long)activeCount, sinceText];
    }

    [self updateConfirmationBanner];

    BOOL isEmpty = (self.items.count == 0);
    self.emptyStateView.hidden = !isEmpty;
    self.tableScrollView.hidden = isEmpty;

    if (isEmpty) {
        self.emptyTitleLabel.stringValue = @"Không có ảnh mới cần đồng bộ";
        self.emptyDescLabel.stringValue = [NSString stringWithFormat:@"App đang theo dõi ảnh mới từ %@. Bạn có thể bấm ⚙ để đổi mốc thời gian hoặc bật hiển thị ảnh đã bỏ qua.", sinceText];
        self.selectAllCheckbox.enabled = NO;
        self.selectAllCheckbox.state = NSControlStateValueOff;
        self.skipSelectedButton.enabled = NO;
        self.skipSelectedButton.title = @"Bỏ qua đã chọn";
        self.sendButton.enabled = NO;
        self.sendButton.title = @"Gửi qua AirDrop";
        if (!self.airDropCoordinator.isBusy) {
            self.footerStatusLabel.stringValue = @"Đã đồng bộ hết";
        }
    } else {
        NSUInteger total = self.items.count;
        NSUInteger selectedCount = self.selectedIDs.count;

        self.selectAllCheckbox.enabled = YES;
        if (selectedCount == 0) {
            self.selectAllCheckbox.state = NSControlStateValueOff;
        } else if (selectedCount == total) {
            self.selectAllCheckbox.state = NSControlStateValueOn;
        } else {
            self.selectAllCheckbox.state = NSControlStateValueMixed;
        }

        BOOL canAct = (selectedCount > 0) && !self.airDropCoordinator.isBusy;
        self.skipSelectedButton.enabled = canAct;
        self.skipSelectedButton.title = (hasSelectedSkipped && !hasSelectedActive)
            ? @"Khôi phục đã chọn"
            : @"Bỏ qua đã chọn";

        self.sendButton.enabled = canAct;
        self.sendButton.title = selectedCount > 0
            ? [NSString stringWithFormat:@"Gửi %lu ảnh qua AirDrop", (unsigned long)selectedCount]
            : @"Chọn ảnh để gửi";

        if (!self.airDropCoordinator.isBusy) {
            self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đã chọn %lu/%lu mục",
                                                  (unsigned long)selectedCount, (unsigned long)total];
        }
    }

    [self.delegate popoverDidUpdatePendingCount:activeCount
                         hasPendingConfirmation:(store.pendingConfirmationAssetIDs.count > 0)];
}

#pragma mark - Actions

- (void)onRefresh:(id)sender {
    (void)sender;
    [self reloadDataAndNotify];
}

- (void)onToggleSelectAll:(id)sender {
    (void)sender;
    if (self.selectedIDs.count == self.items.count) {
        [self.selectedIDs removeAllObjects];
    } else {
        for (PendingMediaItem *item in self.items) {
            [self.selectedIDs addObject:item.localIdentifier];
        }
    }
    [self.tableView reloadData];
    [self updateUIStates];
}

- (void)onRowCheckboxChanged:(NSButton *)checkbox {
    NSInteger row = checkbox.tag;
    if (row < 0 || (NSUInteger)row >= self.items.count) return;
    NSString *aid = self.items[(NSUInteger)row].localIdentifier;
    if (checkbox.state == NSControlStateValueOn) {
        [self.selectedIDs addObject:aid];
    } else {
        [self.selectedIDs removeObject:aid];
    }
    [self updateUIStates];
}

- (void)onTableRowClicked:(id)sender {
    (void)sender;
    NSInteger row = self.tableView.clickedRow;
    if (row < 0 || (NSUInteger)row >= self.items.count) return;
    NSString *aid = self.items[(NSUInteger)row].localIdentifier;
    if ([self.selectedIDs containsObject:aid]) {
        [self.selectedIDs removeObject:aid];
    } else {
        [self.selectedIDs addObject:aid];
    }
    [self.tableView reloadDataForRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger)row]
                              columnIndexes:[NSIndexSet indexSetWithIndex:0]];
    [self updateUIStates];
}

- (void)onSkipSelected:(id)sender {
    (void)sender;
    if (self.selectedIDs.count == 0) return;

    NSMutableArray<NSString *> *skippedSelected = [NSMutableArray array];
    NSMutableArray<NSString *> *activeSelected = [NSMutableArray array];
    for (PendingMediaItem *item in self.items) {
        if ([self.selectedIDs containsObject:item.localIdentifier]) {
            if (item.isSkipped) {
                [skippedSelected addObject:item.localIdentifier];
            } else {
                [activeSelected addObject:item.localIdentifier];
            }
        }
    }

    SyncStore *store = [SyncStore sharedStore];
    if (skippedSelected.count > 0 && activeSelected.count == 0) {
        [store restoreSkippedAssets:skippedSelected];
    } else if (activeSelected.count > 0) {
        [store markAssetsAsSkipped:activeSelected];
        for (NSString *aid in activeSelected) {
            [self.selectedIDs removeObject:aid];
        }
    }
    [self reloadDataAndNotify];
}

- (void)onSendAirDrop:(id)sender {
    (void)sender;
    if (self.airDropCoordinator.isBusy) return;

    NSMutableArray<PHAsset *> *assetsToSend = [NSMutableArray array];
    for (PendingMediaItem *item in self.items) {
        if ([self.selectedIDs containsObject:item.localIdentifier]) {
            [assetsToSend addObject:item.asset];
        }
    }
    if (assetsToSend.count == 0) return;

    [self.delegate popoverWillOpenAirDropSheet];
    [self.airDropCoordinator sendAssetsViaAirDrop:assetsToSend];
}

- (void)onConfirmReceived:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    NSArray<NSString *> *confirmed = [store.pendingConfirmationAssetIDs copy];
    [store markAssetsAsSynced:confirmed];
    [self.airDropCoordinator cleanupAllTemporaryExports];
    self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đã xác nhận sync %lu ảnh", (unsigned long)confirmed.count];
    [self reloadDataAndNotify];
}

- (void)onResendPending:(id)sender {
    (void)sender;
    NSArray<NSString *> *pendingIDs = [SyncStore sharedStore].pendingConfirmationAssetIDs;
    if (pendingIDs.count == 0 || self.airDropCoordinator.isBusy) return;

    PHFetchResult<PHAsset *> *result = [PHAsset fetchAssetsWithLocalIdentifiers:pendingIDs options:nil];
    NSMutableArray<PHAsset *> *assets = [NSMutableArray arrayWithCapacity:result.count];
    [result enumerateObjectsUsingBlock:^(PHAsset * _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
        (void)idx; (void)stop;
        [assets addObject:obj];
    }];

    if (assets.count == 0) {
        [self onDismissConfirmation:nil];
        return;
    }

    [self.delegate popoverWillOpenAirDropSheet];
    [self.airDropCoordinator sendAssetsViaAirDrop:assets];
}

- (void)onDismissConfirmation:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    store.pendingConfirmationAssetIDs = @[];
    [store save];
    [self updateUIStates];
}

- (void)onOpenPhotosPrivacy:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Photos"];
    if (url) {
        [[NSWorkspace sharedWorkspace] openURL:url];
    }
}

#pragma mark - Settings Menu

- (void)onShowSettingsMenu:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    NSMenu *menu = [[NSMenu alloc] init];

    NSMenuItem *shotItem = [[NSMenuItem alloc] initWithTitle:@"Bỏ qua ảnh chụp màn hình (Screenshot)"
                                                      action:@selector(onToggleExcludeScreenshots:)
                                               keyEquivalent:@""];
    shotItem.target = self;
    shotItem.state = store.excludeScreenshots ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:shotItem];

    NSMenuItem *vidItem = [[NSMenuItem alloc] initWithTitle:@"Bao gồm Video thường"
                                                     action:@selector(onToggleIncludeVideos:)
                                              keyEquivalent:@""];
    vidItem.target = self;
    vidItem.state = store.includeVideos ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:vidItem];

    NSMenuItem *showSkippedItem = [[NSMenuItem alloc] initWithTitle:@"Hiển thị ảnh đã bỏ qua"
                                                             action:@selector(onToggleShowSkippedAssets:)
                                                      keyEquivalent:@""];
    showSkippedItem.target = self;
    showSkippedItem.state = store.showSkippedAssets ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:showSkippedItem];

    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *nowItem = [[NSMenuItem alloc] initWithTitle:@"Đặt mốc theo dõi từ lúc này"
                                                     action:@selector(onSetSinceNow:)
                                              keyEquivalent:@""];
    nowItem.target = self;
    [menu addItem:nowItem];

    NSMenuItem *dayItem = [[NSMenuItem alloc] initWithTitle:@"Quét lại 24 giờ gần đây"
                                                     action:@selector(onSetSince24Hours:)
                                              keyEquivalent:@""];
    dayItem.target = self;
    [menu addItem:dayItem];

    NSMenuItem *weekItem = [[NSMenuItem alloc] initWithTitle:@"Quét lại 7 ngày gần đây"
                                                      action:@selector(onSetSince7Days:)
                                               keyEquivalent:@""];
    weekItem.target = self;
    [menu addItem:weekItem];

    NSMenuItem *allTimeItem = [[NSMenuItem alloc] initWithTitle:@"Quét tất cả ảnh chưa sync (từ đầu)"
                                                         action:@selector(onSetSinceAllTime:)
                                                  keyEquivalent:@""];
    allTimeItem.target = self;
    [menu addItem:allTimeItem];

    NSMenuItem *markAllItem = [[NSMenuItem alloc] initWithTitle:@"Đánh dấu tất cả ảnh đang chờ là đã sync"
                                                         action:@selector(onMarkAllCurrentSynced:)
                                                  keyEquivalent:@""];
    markAllItem.target = self;
    [menu addItem:markAllItem];

    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *loginItem = [[NSMenuItem alloc] initWithTitle:@"Khởi động cùng macOS"
                                                       action:@selector(onToggleLaunchAtLogin:)
                                                keyEquivalent:@""];
    loginItem.target = self;
    loginItem.state = ([SMAppService mainAppService].status == SMAppServiceStatusEnabled)
        ? NSControlStateValueOn
        : NSControlStateValueOff;
    [menu addItem:loginItem];

    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"Thoát SyncPhoto"
                                                      action:@selector(terminate:)
                                               keyEquivalent:@"q"];
    quitItem.target = NSApp;
    [menu addItem:quitItem];

    NSPoint pt = NSMakePoint(0, self.settingsButton.bounds.size.height + 4);
    [menu popUpMenuPositioningItem:nil atLocation:pt inView:self.settingsButton];
}

- (void)onToggleExcludeScreenshots:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    store.excludeScreenshots = !store.excludeScreenshots;
    [store save];
    [self reloadDataAndNotify];
}

- (void)onToggleIncludeVideos:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    store.includeVideos = !store.includeVideos;
    [store save];
    [self reloadDataAndNotify];
}

- (void)onToggleShowSkippedAssets:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    store.showSkippedAssets = !store.showSkippedAssets;
    [store save];
    [self reloadDataAndNotify];
}

- (void)onSetSinceNow:(id)sender {
    (void)sender;
    [[SyncStore sharedStore] resetSyncSinceDate:[NSDate date] clearPending:YES];
    [self.selectedIDs removeAllObjects];
    [self reloadDataAndNotify];
}

- (void)onSetSince24Hours:(id)sender {
    (void)sender;
    NSDate *date = [NSDate dateWithTimeIntervalSinceNow:-24 * 3600];
    [[SyncStore sharedStore] resetSyncSinceDate:date clearPending:NO];
    [self reloadDataAndNotify];
}

- (void)onSetSince7Days:(id)sender {
    (void)sender;
    NSDate *date = [NSDate dateWithTimeIntervalSinceNow:-7 * 24 * 3600];
    [[SyncStore sharedStore] resetSyncSinceDate:date clearPending:NO];
    [self reloadDataAndNotify];
}

- (void)onSetSinceAllTime:(id)sender {
    (void)sender;
    [[SyncStore sharedStore] resetSyncSinceDate:nil clearPending:NO];
    [self reloadDataAndNotify];
}

- (void)onMarkAllCurrentSynced:(id)sender {
    (void)sender;
    NSMutableArray<NSString *> *allIDs = [NSMutableArray arrayWithCapacity:self.items.count];
    for (PendingMediaItem *item in self.items) {
        [allIDs addObject:item.localIdentifier];
    }
    [[SyncStore sharedStore] markAssetsAsSynced:allIDs];
    [self.selectedIDs removeAllObjects];
    [self reloadDataAndNotify];
}

- (void)onToggleLaunchAtLogin:(id)sender {
    (void)sender;
    SMAppService *svc = [SMAppService mainAppService];
    NSError *err = nil;
    if (svc.status == SMAppServiceStatusEnabled) {
        [svc unregisterAndReturnError:&err];
    } else {
        [svc registerAndReturnError:&err];
    }
    if (err) {
        self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Login item: %@", err.localizedDescription];
    }
}

#pragma mark - NSTableViewDataSource & NSTableViewDelegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    (void)tableView;
    return (NSInteger)self.items.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    (void)tableColumn;
    static NSString *cellID = @"MediaRowCell";
    MediaRowCellView *cell = [tableView makeViewWithIdentifier:cellID owner:self];
    if (!cell) {
        cell = [[MediaRowCellView alloc] initWithFrame:NSMakeRect(0, 0, 390, 58)];
        cell.identifier = cellID;
    }

    PendingMediaItem *item = self.items[(NSUInteger)row];
    cell.assetID = item.localIdentifier;
    cell.checkbox.tag = row;
    cell.checkbox.target = self;
    cell.checkbox.action = @selector(onRowCheckboxChanged:);
    cell.checkbox.state = [self.selectedIDs containsObject:item.localIdentifier]
        ? NSControlStateValueOn
        : NSControlStateValueOff;

    cell.titleField.stringValue = item.displayName;
    cell.titleField.textColor = item.isSkipped ? [NSColor secondaryLabelColor] : [NSColor labelColor];

    if (item.isSkipped) {
        cell.badgeField.stringValue = [NSString stringWithFormat:@" BỎ QUA · %@ ", item.kindLabel];
        cell.badgeField.textColor = [NSColor systemYellowColor];
        cell.badgeField.layer.backgroundColor = [[NSColor systemYellowColor] colorWithAlphaComponent:0.15].CGColor;
    } else {
        cell.badgeField.stringValue = [NSString stringWithFormat:@" %@ ", item.kindLabel];
        if (item.isLivePhoto) {
            cell.badgeField.textColor = [NSColor systemPurpleColor];
            cell.badgeField.layer.backgroundColor = [[NSColor systemPurpleColor] colorWithAlphaComponent:0.14].CGColor;
        } else if (item.isVideo) {
            cell.badgeField.textColor = [NSColor systemOrangeColor];
            cell.badgeField.layer.backgroundColor = [[NSColor systemOrangeColor] colorWithAlphaComponent:0.14].CGColor;
        } else {
            cell.badgeField.textColor = [NSColor secondaryLabelColor];
            cell.badgeField.layer.backgroundColor = [[NSColor secondaryLabelColor] colorWithAlphaComponent:0.12].CGColor;
        }
    }

    NSString *dateStr = item.creationDate ? [self.rowDateFormatter stringFromDate:item.creationDate] : @"Không rõ ngày";
    cell.subtitleField.stringValue = [NSString stringWithFormat:@"%@ · %lux%lu",
                                      dateStr,
                                      (unsigned long)item.asset.pixelWidth,
                                      (unsigned long)item.asset.pixelHeight];

    cell.thumbView.image = nil;
    NSString *expectedID = item.localIdentifier;
    [[PhotoLibraryService sharedService] requestThumbnailForAsset:item.asset
                                                       targetSize:CGSizeMake(96, 96)
                                                       completion:^(NSImage * _Nullable image) {
        if (image && [cell.assetID isEqualToString:expectedID]) {
            cell.thumbView.image = image;
        }
    }];

    return cell;
}

#pragma mark - AirDropCoordinatorDelegate

- (nullable NSWindow *)airDropAnchorWindow {
    return self.view.window;
}

- (void)airDropDidStartExportingCount:(NSUInteger)count {
    self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đang đóng gói %lu mục...", (unsigned long)count];
    self.sendButton.enabled = NO;
    self.skipSelectedButton.enabled = NO;
}

- (void)airDropDidOpenSheetForCount:(NSUInteger)count {
    self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đang mở AirDrop (%lu mục)...", (unsigned long)count];
}

- (void)airDropDidFinishHandoffWithAssetIDs:(NSArray<NSString *> *)assetIDs {
    self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đã chuyển %lu mục sang AirDrop, chờ bạn xác nhận.",
                                          (unsigned long)assetIDs.count];
    [self updateUIStates];
    [self.delegate popoverDidFinishAirDropInteraction];
}

- (void)airDropDidCancelOrFailWithError:(nullable NSError *)error {
    if (error && error.code != NSUserCancelledError) {
        self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"AirDrop chưa gửi: %@", error.localizedDescription];
    } else {
        self.footerStatusLabel.stringValue = @"Đã huỷ gửi AirDrop.";
    }
    [self updateUIStates];
    [self.delegate popoverDidFinishAirDropInteraction];
}

@end
