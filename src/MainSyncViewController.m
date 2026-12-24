#import "MainSyncViewController.h"
#import "PhotoLibraryService.h"
#import "AirDropCoordinator.h"
#import "ScreenRecorderService.h"
#import "SyncStore.h"
#import "SyncLogStore.h"
#import "SyncTheme.h"

#pragma mark - SyncMediaCardView

@interface SyncMediaCardView : NSView
@property (nonatomic, assign) BOOL isItemSelected;
@property (nonatomic, assign) BOOL isItemSkipped;
@property (nonatomic, strong) NSImageView *thumbView;
@property (nonatomic, strong) NSTextField *badgeLabel;
@property (nonatomic, strong) NSImageView *checkIconView;
@property (nonatomic, strong) NSButton *previewPlayButton;
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@end

@implementation SyncMediaCardView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.wantsLayer = YES;
        self.layer.cornerRadius = 10.0;
        self.layer.masksToBounds = YES;
        self.layer.borderWidth = 1.0;

        _thumbView = [[NSImageView alloc] initWithFrame:NSZeroRect];
        _thumbView.imageScaling = NSImageScaleProportionallyUpOrDown;
        _thumbView.wantsLayer = YES;
        _thumbView.layer.cornerRadius = 7.0;
        _thumbView.layer.masksToBounds = YES;
        _thumbView.layer.backgroundColor = [NSColor colorWithWhite:0.06 alpha:1.0].CGColor;
        _thumbView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_thumbView];

        _checkIconView = [[NSImageView alloc] initWithFrame:NSZeroRect];
        _checkIconView.wantsLayer = YES;
        _checkIconView.layer.cornerRadius = 10.0;
        _checkIconView.layer.masksToBounds = YES;
        _checkIconView.imageScaling = NSImageScaleProportionallyDown;
        _checkIconView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_checkIconView];

        _badgeLabel = [NSTextField labelWithString:@""];
        _badgeLabel.font = [NSFont systemFontOfSize:9.5 weight:NSFontWeightBold];
        _badgeLabel.alignment = NSTextAlignmentCenter;
        _badgeLabel.wantsLayer = YES;
        _badgeLabel.layer.cornerRadius = 5.0;
        _badgeLabel.layer.masksToBounds = YES;
        _badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_badgeLabel];

        NSImage *playImg = [NSImage imageWithSystemSymbolName:@"play.fill" accessibilityDescription:@"Xem lại video"];
        _previewPlayButton = playImg
            ? [NSButton buttonWithImage:playImg target:nil action:nil]
            : [NSButton buttonWithTitle:@"▶" target:nil action:nil];
        _previewPlayButton.bordered = NO;
        _previewPlayButton.wantsLayer = YES;
        _previewPlayButton.layer.cornerRadius = 12.0;
        _previewPlayButton.layer.backgroundColor = [NSColor colorWithWhite:0.0 alpha:0.65].CGColor;
        _previewPlayButton.contentTintColor = [NSColor whiteColor];
        _previewPlayButton.toolTip = @"Mở xem lại video";
        _previewPlayButton.hidden = YES;
        _previewPlayButton.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_previewPlayButton];

        _titleLabel = [NSTextField labelWithString:@""];
        _titleLabel.font = [NSFont systemFontOfSize:11.5 weight:NSFontWeightMedium];
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_titleLabel];

        _subtitleLabel = [NSTextField labelWithString:@""];
        _subtitleLabel.font = [NSFont systemFontOfSize:10.5];
        _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_subtitleLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_thumbView.topAnchor constraintEqualToAnchor:self.topAnchor constant:7],
            [_thumbView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:7],
            [_thumbView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-7],
            [_thumbView.heightAnchor constraintEqualToConstant:116],

            [_checkIconView.topAnchor constraintEqualToAnchor:_thumbView.topAnchor constant:6],
            [_checkIconView.leadingAnchor constraintEqualToAnchor:_thumbView.leadingAnchor constant:6],
            [_checkIconView.widthAnchor constraintEqualToConstant:20],
            [_checkIconView.heightAnchor constraintEqualToConstant:20],

            [_badgeLabel.topAnchor constraintEqualToAnchor:_thumbView.topAnchor constant:6],
            [_badgeLabel.trailingAnchor constraintEqualToAnchor:_thumbView.trailingAnchor constant:-6],
            [_badgeLabel.heightAnchor constraintEqualToConstant:18],

            [_previewPlayButton.bottomAnchor constraintEqualToAnchor:_thumbView.bottomAnchor constant:-6],
            [_previewPlayButton.trailingAnchor constraintEqualToAnchor:_thumbView.trailingAnchor constant:-6],
            [_previewPlayButton.widthAnchor constraintEqualToConstant:24],
            [_previewPlayButton.heightAnchor constraintEqualToConstant:24],

            [_titleLabel.topAnchor constraintEqualToAnchor:_thumbView.bottomAnchor constant:8],
            [_titleLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
            [_titleLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],

            [_subtitleLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:2],
            [_subtitleLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
            [_subtitleLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],
        ]];

        [self updateVisualStyle];
    }
    return self;
}

- (void)updateVisualStyle {
    self.layer.backgroundColor = [SyncTheme cardBackgroundColor].CGColor;
    if (self.isItemSelected) {
        self.layer.borderColor = [SyncTheme accentColor].CGColor;
        self.layer.borderWidth = 1.6;
        NSImage *chk = [NSImage imageWithSystemSymbolName:@"checkmark.circle.fill" accessibilityDescription:@"Đã chọn"];
        self.checkIconView.image = chk;
        self.checkIconView.contentTintColor = [SyncTheme accentColor];
        self.checkIconView.layer.backgroundColor = [NSColor colorWithWhite:1.0 alpha:0.95].CGColor;
    } else {
        self.layer.borderColor = [SyncTheme borderColor].CGColor;
        self.layer.borderWidth = 1.0;
        NSImage *circle = [NSImage imageWithSystemSymbolName:@"circle" accessibilityDescription:@"Chưa chọn"];
        self.checkIconView.image = circle;
        self.checkIconView.contentTintColor = [NSColor colorWithWhite:1.0 alpha:0.85];
        self.checkIconView.layer.backgroundColor = [NSColor colorWithWhite:0.0 alpha:0.38].CGColor;
    }
    self.titleLabel.textColor = self.isItemSkipped ? [SyncTheme secondaryTextColor] : [SyncTheme primaryTextColor];
    self.subtitleLabel.textColor = [SyncTheme mutedTextColor];
}

@end

#pragma mark - SyncMediaGridItem

@interface SyncMediaGridItem : NSCollectionViewItem
@property (nonatomic, copy) NSString *assetID;
@property (nonatomic, strong) SyncMediaCardView *cardView;
@property (nonatomic, copy, nullable) void (^onToggleSelection)(NSString *assetID);
@property (nonatomic, copy, nullable) void (^onPreviewRecording)(NSString *assetID);
@end

@implementation SyncMediaGridItem

- (void)loadView {
    SyncMediaCardView *card = [[SyncMediaCardView alloc] initWithFrame:NSMakeRect(0, 0, 156, 178)];
    self.cardView = card;
    self.view = card;

    card.previewPlayButton.target = self;
    card.previewPlayButton.action = @selector(onPlayClicked:);

    NSClickGestureRecognizer *click = [[NSClickGestureRecognizer alloc] initWithTarget:self action:@selector(onCardClicked:)];
    click.numberOfClicksRequired = 1;
    [card addGestureRecognizer:click];
}

- (void)onCardClicked:(NSClickGestureRecognizer *)gr {
    if (gr.state != NSGestureRecognizerStateEnded) return;
    NSPoint pt = [gr locationInView:self.cardView];
    if (!self.cardView.previewPlayButton.hidden && NSPointInRect(pt, self.cardView.previewPlayButton.frame)) {
        return;
    }
    if (self.onToggleSelection && self.assetID.length > 0) {
        self.onToggleSelection(self.assetID);
    }
}

- (void)onPlayClicked:(id)sender {
    (void)sender;
    if (self.onPreviewRecording && self.assetID.length > 0) {
        self.onPreviewRecording(self.assetID);
    }
}

@end

#pragma mark - MainSyncViewController

static NSString * const kSyncMediaGridItemIdentifier = @"SyncMediaGridItem";

@interface MainSyncViewController () <NSCollectionViewDataSource, NSCollectionViewDelegate, AirDropCoordinatorDelegate>

@property (nonatomic, strong) AirDropCoordinator *airDropCoordinator;
@property (nonatomic, strong) NSArray<PendingMediaItem *> *items;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedIDs;
@property (nonatomic, assign) BOOL initializedSelectionOnce;
@property (nonatomic, strong) NSDateFormatter *shortDateFormatter;
@property (nonatomic, strong) NSDateFormatter *rowDateFormatter;

// Confirm Banner
@property (nonatomic, strong) NSView *confirmBanner;
@property (nonatomic, strong) NSTextField *confirmLabel;
@property (nonatomic, strong) NSLayoutConstraint *confirmBannerHeightConstraint;
@property (nonatomic, strong) NSLayoutConstraint *confirmBannerTopConstraint;

// Hero State (Empty / Permission)
@property (nonatomic, strong) NSView *heroContainer;
@property (nonatomic, strong) SyncHeroArtworkView *heroArtwork;
@property (nonatomic, strong) NSTextField *heroTitleLabel;
@property (nonatomic, strong) NSTextField *heroSubtitleLabel;
@property (nonatomic, strong) SyncPillButton *heroActionButton;
@property (nonatomic, strong) NSTextField *heroScopeTitleLabel;
@property (nonatomic, strong) NSPopUpButton *heroScopePopup;

// Grid State (Has pending items)
@property (nonatomic, strong) NSView *gridContainer;
@property (nonatomic, strong) NSTextField *gridHeaderLabel;
@property (nonatomic, strong) NSButton *selectAllCheckbox;
@property (nonatomic, strong) NSButton *skipButton;
@property (nonatomic, strong) NSPopUpButton *gridScopePopup;
@property (nonatomic, strong) NSButton *refreshButton;
@property (nonatomic, strong) NSScrollView *collectionScrollView;
@property (nonatomic, strong) NSCollectionView *collectionView;
@property (nonatomic, strong) NSView *bottomActionBar;
@property (nonatomic, strong) NSTextField *footerStatusLabel;
@property (nonatomic, strong) SyncPillButton *sendAirDropButton;

@property (nonatomic, assign) BOOL isPhotosUnauthorizedEmpty;

@end

@implementation MainSyncViewController

- (void)loadView {
    NSView *root = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 640, 540)];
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
    self.rowDateFormatter.dateFormat = @"dd/MM HH:mm";

    [self buildUI];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onExternalDataChanged:)
                                                 name:SyncStoreDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onExternalDataChanged:)
                                                 name:PhotoLibraryDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onRecorderDidFinish:)
                                                 name:SyncPhotoRecorderDidFinishNotification
                                               object:nil];

    [self reloadDataAndNotify];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onExternalDataChanged:(NSNotification *)note {
    (void)note;
    [self reloadDataAndNotify];
}

- (void)onRecorderDidFinish:(NSNotification *)note {
    (void)note;
    [self reloadDataAndNotify];
}

#pragma mark - UI Setup

- (void)buildUI {
    NSView *root = self.view;

    // 1. Confirm Banner
    self.confirmBanner = [[NSView alloc] initWithFrame:NSZeroRect];
    self.confirmBanner.wantsLayer = YES;
    self.confirmBanner.layer.cornerRadius = 10.0;
    self.confirmBanner.layer.borderWidth = 1.0;
    self.confirmBanner.hidden = YES;
    self.confirmBanner.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.confirmBanner];

    self.confirmLabel = [NSTextField labelWithString:@""];
    self.confirmLabel.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
    self.confirmLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.confirmLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmBanner addSubview:self.confirmLabel];

    SyncPillButton *confirmBtn = [SyncPillButton buttonWithTitle:@"Đã nhận (Xong)"
                                                           style:SyncPillButtonStylePrimary
                                                          target:self
                                                          action:@selector(onConfirmReceived:)];
    confirmBtn.font = [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold];
    [self.confirmBanner addSubview:confirmBtn];

    NSButton *resendBtn = [NSButton buttonWithTitle:@"Gửi lại" target:self action:@selector(onResendPending:)];
    resendBtn.bezelStyle = NSBezelStyleRounded;
    resendBtn.controlSize = NSControlSizeSmall;
    resendBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmBanner addSubview:resendBtn];

    NSButton *laterBtn = [NSButton buttonWithTitle:@"Để sau" target:self action:@selector(onDismissConfirmation:)];
    laterBtn.bezelStyle = NSBezelStyleRounded;
    laterBtn.controlSize = NSControlSizeSmall;
    laterBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.confirmBanner addSubview:laterBtn];

    self.confirmBannerHeightConstraint = [self.confirmBanner.heightAnchor constraintEqualToConstant:0.0];
    self.confirmBannerTopConstraint = [self.confirmBanner.topAnchor constraintEqualToAnchor:root.topAnchor constant:26.0];

    [NSLayoutConstraint activateConstraints:@[
        self.confirmBannerTopConstraint,
        [self.confirmBanner.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:20],
        [self.confirmBanner.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-20],
        self.confirmBannerHeightConstraint,

        [self.confirmLabel.centerYAnchor constraintEqualToAnchor:self.confirmBanner.centerYAnchor],
        [self.confirmLabel.leadingAnchor constraintEqualToAnchor:self.confirmBanner.leadingAnchor constant:14],
        [self.confirmLabel.trailingAnchor constraintLessThanOrEqualToAnchor:confirmBtn.leadingAnchor constant:-10],

        [laterBtn.centerYAnchor constraintEqualToAnchor:self.confirmBanner.centerYAnchor],
        [laterBtn.trailingAnchor constraintEqualToAnchor:self.confirmBanner.trailingAnchor constant:-12],

        [resendBtn.centerYAnchor constraintEqualToAnchor:self.confirmBanner.centerYAnchor],
        [resendBtn.trailingAnchor constraintEqualToAnchor:laterBtn.leadingAnchor constant:-6],

        [confirmBtn.centerYAnchor constraintEqualToAnchor:self.confirmBanner.centerYAnchor],
        [confirmBtn.trailingAnchor constraintEqualToAnchor:resendBtn.leadingAnchor constant:-8],
        [confirmBtn.heightAnchor constraintEqualToConstant:28],
    ]];

    // 2. Hero Container (Empty / Unauthorized state chuẩn Cloudflare WARP)
    self.heroContainer = [[NSView alloc] initWithFrame:NSZeroRect];
    self.heroContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.heroContainer];

    self.heroArtwork = [[SyncHeroArtworkView alloc] initWithFrame:NSMakeRect(0, 0, 220, 148)];
    [self.heroContainer addSubview:self.heroArtwork];

    self.heroTitleLabel = [NSTextField labelWithString:@"Đã đồng bộ hết"];
    self.heroTitleLabel.font = [NSFont systemFontOfSize:28 weight:NSFontWeightBold];
    self.heroTitleLabel.alignment = NSTextAlignmentCenter;
    self.heroTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroContainer addSubview:self.heroTitleLabel];

    self.heroSubtitleLabel = [NSTextField wrappingLabelWithString:@"Đang theo dõi ảnh mới trong thư viện Photos."];
    self.heroSubtitleLabel.font = [NSFont systemFontOfSize:13.5];
    self.heroSubtitleLabel.alignment = NSTextAlignmentCenter;
    self.heroSubtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroContainer addSubview:self.heroSubtitleLabel];

    self.heroActionButton = [SyncPillButton buttonWithTitle:@"Quay màn hình"
                                                      style:SyncPillButtonStylePrimary
                                                     target:self
                                                     action:@selector(onHeroAction:)];
    [self.heroContainer addSubview:self.heroActionButton];

    self.heroScopeTitleLabel = [NSTextField labelWithString:@"Phạm vi quét"];
    self.heroScopeTitleLabel.font = [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    self.heroScopeTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroContainer addSubview:self.heroScopeTitleLabel];

    self.heroScopePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.heroScopePopup.target = self;
    self.heroScopePopup.action = @selector(onScopePopupChanged:);
    self.heroScopePopup.controlSize = NSControlSizeLarge;
    self.heroScopePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.heroContainer addSubview:self.heroScopePopup];

    [NSLayoutConstraint activateConstraints:@[
        [self.heroContainer.topAnchor constraintEqualToAnchor:self.confirmBanner.bottomAnchor constant:8],
        [self.heroContainer.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [self.heroContainer.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],
        [self.heroContainer.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],

        [self.heroArtwork.centerXAnchor constraintEqualToAnchor:self.heroContainer.centerXAnchor],
        [self.heroArtwork.centerYAnchor constraintEqualToAnchor:self.heroContainer.centerYAnchor constant:-98],
        [self.heroArtwork.widthAnchor constraintEqualToConstant:220],
        [self.heroArtwork.heightAnchor constraintEqualToConstant:148],

        [self.heroTitleLabel.topAnchor constraintEqualToAnchor:self.heroArtwork.bottomAnchor constant:4],
        [self.heroTitleLabel.centerXAnchor constraintEqualToAnchor:self.heroContainer.centerXAnchor],

        [self.heroSubtitleLabel.topAnchor constraintEqualToAnchor:self.heroTitleLabel.bottomAnchor constant:8],
        [self.heroSubtitleLabel.centerXAnchor constraintEqualToAnchor:self.heroContainer.centerXAnchor],
        [self.heroSubtitleLabel.widthAnchor constraintLessThanOrEqualToConstant:380],

        [self.heroActionButton.topAnchor constraintEqualToAnchor:self.heroSubtitleLabel.bottomAnchor constant:22],
        [self.heroActionButton.centerXAnchor constraintEqualToAnchor:self.heroContainer.centerXAnchor],
        [self.heroActionButton.heightAnchor constraintEqualToConstant:38],

        [self.heroScopeTitleLabel.topAnchor constraintEqualToAnchor:self.heroActionButton.bottomAnchor constant:34],
        [self.heroScopeTitleLabel.leadingAnchor constraintEqualToAnchor:self.heroScopePopup.leadingAnchor constant:2],

        [self.heroScopePopup.topAnchor constraintEqualToAnchor:self.heroScopeTitleLabel.bottomAnchor constant:6],
        [self.heroScopePopup.centerXAnchor constraintEqualToAnchor:self.heroContainer.centerXAnchor],
        [self.heroScopePopup.widthAnchor constraintEqualToConstant:270],
    ]];

    // 3. Grid Container (Khi có ảnh/video chờ gửi)
    self.gridContainer = [[NSView alloc] initWithFrame:NSZeroRect];
    self.gridContainer.hidden = YES;
    self.gridContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.gridContainer];

    self.gridHeaderLabel = [NSTextField labelWithString:@"Chờ đồng bộ"];
    self.gridHeaderLabel.font = [NSFont systemFontOfSize:20 weight:NSFontWeightBold];
    self.gridHeaderLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.gridContainer addSubview:self.gridHeaderLabel];

    self.selectAllCheckbox = [NSButton checkboxWithTitle:@"Chọn tất cả" target:self action:@selector(onToggleSelectAll:)];
    self.selectAllCheckbox.allowsMixedState = YES;
    self.selectAllCheckbox.font = [NSFont systemFontOfSize:12];
    self.selectAllCheckbox.translatesAutoresizingMaskIntoConstraints = NO;
    [self.gridContainer addSubview:self.selectAllCheckbox];

    self.skipButton = [NSButton buttonWithTitle:@"Bỏ qua đã chọn" target:self action:@selector(onSkipSelected:)];
    self.skipButton.bezelStyle = NSBezelStyleRounded;
    self.skipButton.controlSize = NSControlSizeSmall;
    self.skipButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.gridContainer addSubview:self.skipButton];

    self.gridScopePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.gridScopePopup.controlSize = NSControlSizeSmall;
    self.gridScopePopup.target = self;
    self.gridScopePopup.action = @selector(onScopePopupChanged:);
    self.gridScopePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [self.gridContainer addSubview:self.gridScopePopup];

    NSImage *refreshImg = [NSImage imageWithSystemSymbolName:@"arrow.clockwise" accessibilityDescription:@"Làm mới"];
    self.refreshButton = refreshImg
        ? [NSButton buttonWithImage:refreshImg target:self action:@selector(onRefresh:)]
        : [NSButton buttonWithTitle:@"↻" target:self action:@selector(onRefresh:)];
    self.refreshButton.bezelStyle = NSBezelStyleRounded;
    self.refreshButton.controlSize = NSControlSizeSmall;
    self.refreshButton.toolTip = @"Làm mới danh sách";
    self.refreshButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.gridContainer addSubview:self.refreshButton];

    NSCollectionViewFlowLayout *layout = [[NSCollectionViewFlowLayout alloc] init];
    layout.itemSize = NSMakeSize(156, 178);
    layout.minimumInteritemSpacing = 12;
    layout.minimumLineSpacing = 12;
    layout.sectionInset = NSEdgeInsetsMake(12, 20, 12, 20);

    self.collectionView = [[NSCollectionView alloc] initWithFrame:NSZeroRect];
    self.collectionView.collectionViewLayout = layout;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.selectable = NO;
    self.collectionView.backgroundColors = @[[NSColor clearColor]];
    [self.collectionView registerClass:[SyncMediaGridItem class] forItemWithIdentifier:kSyncMediaGridItemIdentifier];

    self.collectionScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    self.collectionScrollView.hasVerticalScroller = YES;
    self.collectionScrollView.drawsBackground = NO;
    self.collectionScrollView.borderType = NSNoBorder;
    self.collectionScrollView.documentView = self.collectionView;
    self.collectionScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.gridContainer addSubview:self.collectionScrollView];

    self.bottomActionBar = [[NSView alloc] initWithFrame:NSZeroRect];
    self.bottomActionBar.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.bottomActionBar cornerRadius:12.0];
    [self.gridContainer addSubview:self.bottomActionBar];

    self.footerStatusLabel = [NSTextField labelWithString:@"Đã chọn 0 mục"];
    self.footerStatusLabel.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
    self.footerStatusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.footerStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.bottomActionBar addSubview:self.footerStatusLabel];

    self.sendAirDropButton = [SyncPillButton buttonWithTitle:@"Gửi qua AirDrop"
                                                       style:SyncPillButtonStylePrimary
                                                      target:self
                                                      action:@selector(onSendAirDrop:)];
    [self.bottomActionBar addSubview:self.sendAirDropButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.gridContainer.topAnchor constraintEqualToAnchor:self.confirmBanner.bottomAnchor constant:8],
        [self.gridContainer.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [self.gridContainer.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],
        [self.gridContainer.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],

        [self.gridHeaderLabel.topAnchor constraintEqualToAnchor:self.gridContainer.topAnchor constant:8],
        [self.gridHeaderLabel.leadingAnchor constraintEqualToAnchor:self.gridContainer.leadingAnchor constant:20],

        [self.refreshButton.centerYAnchor constraintEqualToAnchor:self.gridHeaderLabel.centerYAnchor],
        [self.refreshButton.trailingAnchor constraintEqualToAnchor:self.gridContainer.trailingAnchor constant:-20],
        [self.refreshButton.widthAnchor constraintEqualToConstant:28],

        [self.gridScopePopup.centerYAnchor constraintEqualToAnchor:self.gridHeaderLabel.centerYAnchor],
        [self.gridScopePopup.trailingAnchor constraintEqualToAnchor:self.refreshButton.leadingAnchor constant:-8],
        [self.gridScopePopup.widthAnchor constraintLessThanOrEqualToConstant:190],

        [self.selectAllCheckbox.topAnchor constraintEqualToAnchor:self.gridHeaderLabel.bottomAnchor constant:10],
        [self.selectAllCheckbox.leadingAnchor constraintEqualToAnchor:self.gridContainer.leadingAnchor constant:20],

        [self.skipButton.centerYAnchor constraintEqualToAnchor:self.selectAllCheckbox.centerYAnchor],
        [self.skipButton.leadingAnchor constraintEqualToAnchor:self.selectAllCheckbox.trailingAnchor constant:14],

        [self.collectionScrollView.topAnchor constraintEqualToAnchor:self.selectAllCheckbox.bottomAnchor constant:6],
        [self.collectionScrollView.leadingAnchor constraintEqualToAnchor:self.gridContainer.leadingAnchor],
        [self.collectionScrollView.trailingAnchor constraintEqualToAnchor:self.gridContainer.trailingAnchor],
        [self.collectionScrollView.bottomAnchor constraintEqualToAnchor:self.bottomActionBar.topAnchor constant:-10],

        [self.bottomActionBar.leadingAnchor constraintEqualToAnchor:self.gridContainer.leadingAnchor constant:20],
        [self.bottomActionBar.trailingAnchor constraintEqualToAnchor:self.gridContainer.trailingAnchor constant:-20],
        [self.bottomActionBar.bottomAnchor constraintEqualToAnchor:self.gridContainer.bottomAnchor constant:-10],
        [self.bottomActionBar.heightAnchor constraintEqualToConstant:56],

        [self.footerStatusLabel.centerYAnchor constraintEqualToAnchor:self.bottomActionBar.centerYAnchor],
        [self.footerStatusLabel.leadingAnchor constraintEqualToAnchor:self.bottomActionBar.leadingAnchor constant:16],
        [self.footerStatusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.sendAirDropButton.leadingAnchor constant:-12],

        [self.sendAirDropButton.centerYAnchor constraintEqualToAnchor:self.bottomActionBar.centerYAnchor],
        [self.sendAirDropButton.trailingAnchor constraintEqualToAnchor:self.bottomActionBar.trailingAnchor constant:-12],
        [self.sendAirDropButton.heightAnchor constraintEqualToConstant:36],
    ]];

    [self refreshScopePopups];
    [self refreshTheme];
}

- (void)refreshScopePopups {
    SyncStore *store = [SyncStore sharedStore];
    NSString *sinceText = store.syncSinceDate ? [self.shortDateFormatter stringFromDate:store.syncSinceDate] : @"từ đầu";
    NSArray<NSString *> *titles = @[
        [NSString stringWithFormat:@"Mốc hiện tại (%@)", sinceText],
        @"Quét lại 24 giờ gần đây",
        @"Quét lại 7 ngày gần đây",
        @"Quét tất cả ảnh chưa sync",
        @"Đặt mốc theo dõi từ lúc này"
    ];
    for (NSPopUpButton *popup in @[self.heroScopePopup, self.gridScopePopup]) {
        [popup removeAllItems];
        [popup addItemsWithTitles:titles];
        [popup selectItemAtIndex:0];
    }
}

- (void)refreshTheme {
    self.heroTitleLabel.textColor = [SyncTheme primaryTextColor];
    self.heroSubtitleLabel.textColor = [SyncTheme secondaryTextColor];
    self.heroScopeTitleLabel.textColor = [SyncTheme primaryTextColor];
    self.gridHeaderLabel.textColor = [SyncTheme primaryTextColor];
    self.footerStatusLabel.textColor = [SyncTheme primaryTextColor];
    self.confirmLabel.textColor = [SyncTheme primaryTextColor];

    self.confirmBanner.layer.backgroundColor = [[SyncTheme accentColor] colorWithAlphaComponent:0.12].CGColor;
    self.confirmBanner.layer.borderColor = [[SyncTheme accentColor] colorWithAlphaComponent:0.42].CGColor;

    [SyncTheme applyCardStyleToView:self.bottomActionBar cornerRadius:12.0];
    [self.heroArtwork setNeedsDisplay:YES];
    [self.heroActionButton setNeedsDisplay:YES];
    [self.sendAirDropButton setNeedsDisplay:YES];
    [self.collectionView reloadData];
}

#pragma mark - Reload & State

- (void)reloadDataAndNotify {
    PhotoLibraryService *photoSvc = [PhotoLibraryService sharedService];
    PHAuthorizationStatus authStatus = [photoSvc currentAuthorizationStatus];
    SyncStore *store = [SyncStore sharedStore];
    BOOL photosAuthorized = (authStatus == PHAuthorizationStatusAuthorized || authStatus == PHAuthorizationStatusLimited);

    NSMutableSet<NSString *> *prevIDs = [NSMutableSet set];
    for (PendingMediaItem *oldItem in self.items) {
        [prevIDs addObject:oldItem.localIdentifier];
    }

    NSArray<PendingMediaItem *> *fetched = [photoSvc fetchPendingItems];
    [self refreshScopePopups];

    if (!photosAuthorized && fetched.count == 0) {
        self.items = @[];
        [self.selectedIDs removeAllObjects];
        self.isPhotosUnauthorizedEmpty = YES;
        [self updateUIStates];
        [self.delegate mainSyncDidUpdatePendingCount:0 hasPendingConfirmation:(store.pendingConfirmationAssetIDs.count > 0)];
        return;
    }

    self.isPhotosUnauthorizedEmpty = NO;
    self.items = fetched;

    NSMutableSet<NSString *> *validIDs = [NSMutableSet setWithCapacity:fetched.count];
    for (PendingMediaItem *item in fetched) {
        [validIDs addObject:item.localIdentifier];
        if (!item.isSkipped && (!self.initializedSelectionOnce || ![prevIDs containsObject:item.localIdentifier])) {
            [self.selectedIDs addObject:item.localIdentifier];
        }
    }
    [self.selectedIDs intersectSet:validIDs];
    self.initializedSelectionOnce = YES;

    [self.collectionView reloadData];
    [self updateUIStates];
}

- (void)updateConfirmationBanner {
    NSArray<NSString *> *pendingIDs = [SyncStore sharedStore].pendingConfirmationAssetIDs;
    BOOL hasPending = (pendingIDs.count > 0);
    self.confirmBanner.hidden = !hasPending;
    self.confirmBannerHeightConstraint.constant = hasPending ? 48.0 : 0.0;
    self.confirmBannerTopConstraint.constant = hasPending ? 36.0 : 20.0;
    if (hasPending) {
        self.confirmLabel.stringValue = [NSString stringWithFormat:@"Đã đẩy %lu mục qua AirDrop. iPhone đã nhận đủ chưa?",
                                         (unsigned long)pendingIDs.count];
    }
}

- (void)updateUIStates {
    SyncStore *store = [SyncStore sharedStore];
    NSString *sinceText = store.syncSinceDate ? [self.shortDateFormatter stringFromDate:store.syncSinceDate] : @"từ đầu";

    [self updateConfirmationBanner];

    NSUInteger activeCount = 0;
    NSUInteger liveCount = 0;
    NSUInteger recCount = 0;
    BOOL hasSelectedSkipped = NO;
    BOOL hasSelectedActive = NO;

    for (PendingMediaItem *item in self.items) {
        BOOL sel = [self.selectedIDs containsObject:item.localIdentifier];
        if (item.isSkipped) {
            if (sel) hasSelectedSkipped = YES;
        } else {
            activeCount++;
            if (sel) hasSelectedActive = YES;
        }
        if (sel) {
            if (item.isLivePhoto) liveCount++;
            if (item.isRecordingItem) recCount++;
        }
    }

    BOOL showHero = (self.items.count == 0);
    self.heroContainer.hidden = !showHero;
    self.gridContainer.hidden = showHero;

    if (showHero) {
        if (self.isPhotosUnauthorizedEmpty) {
            self.heroArtwork.artworkStyle = SyncHeroArtworkStyleWarning;
            self.heroTitleLabel.stringValue = @"Cần quyền Photos";
            self.heroSubtitleLabel.stringValue = @"Cấp quyền Allow Full Access trong System Settings để phát hiện ảnh mới tự động và gửi qua AirDrop.";
            self.heroActionButton.title = @"Mở Cài đặt Quyền Photos";
            self.heroScopeTitleLabel.hidden = YES;
            self.heroScopePopup.hidden = YES;
        } else {
            self.heroArtwork.artworkStyle = SyncHeroArtworkStyleSynced;
            self.heroTitleLabel.stringValue = @"Đã đồng bộ hết";
            self.heroSubtitleLabel.stringValue = [NSString stringWithFormat:@"Đang theo dõi ảnh & Live Photo mới từ %@.", sinceText];
            self.heroActionButton.title = @"Quay màn hình";
            self.heroScopeTitleLabel.hidden = NO;
            self.heroScopePopup.hidden = NO;
        }
    } else {
        NSUInteger total = self.items.count;
        NSUInteger selectedCount = self.selectedIDs.count;
        self.gridHeaderLabel.stringValue = [NSString stringWithFormat:@"Chờ đồng bộ (%lu)", (unsigned long)total];

        if (selectedCount == 0) {
            self.selectAllCheckbox.state = NSControlStateValueOff;
        } else if (selectedCount == total) {
            self.selectAllCheckbox.state = NSControlStateValueOn;
        } else {
            self.selectAllCheckbox.state = NSControlStateValueMixed;
        }

        BOOL canAct = (selectedCount > 0) && !self.airDropCoordinator.isBusy;
        self.skipButton.enabled = canAct;
        self.skipButton.title = (hasSelectedSkipped && !hasSelectedActive)
            ? @"Khôi phục đã chọn"
            : @"Bỏ qua đã chọn";

        self.sendAirDropButton.enabled = canAct;
        self.sendAirDropButton.title = selectedCount > 0
            ? [NSString stringWithFormat:@"Gửi %lu mục qua AirDrop", (unsigned long)selectedCount]
            : @"Chọn mục để gửi";

        if (!self.airDropCoordinator.isBusy) {
            NSMutableArray<NSString *> *parts = [NSMutableArray array];
            if (liveCount > 0) [parts addObject:[NSString stringWithFormat:@"%lu Live", (unsigned long)liveCount]];
            if (recCount > 0) [parts addObject:[NSString stringWithFormat:@"%lu REC", (unsigned long)recCount]];
            if (parts.count > 0) {
                self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đã chọn %lu/%lu mục (%@)",
                                                      (unsigned long)selectedCount, (unsigned long)total,
                                                      [parts componentsJoinedByString:@", "]];
            } else {
                self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đã chọn %lu/%lu mục",
                                                      (unsigned long)selectedCount, (unsigned long)total];
            }
        }
    }

    [self.delegate mainSyncDidUpdatePendingCount:activeCount
                          hasPendingConfirmation:(store.pendingConfirmationAssetIDs.count > 0)];
}

#pragma mark - Actions

- (void)onHeroAction:(id)sender {
    (void)sender;
    if (self.isPhotosUnauthorizedEmpty) {
        NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Photos"];
        if (url) [[NSWorkspace sharedWorkspace] openURL:url];
        return;
    }
    [self.delegate mainSyncDidRequestOpenRecorderTab];
}

- (void)onScopePopupChanged:(NSPopUpButton *)sender {
    NSInteger idx = sender.indexOfSelectedItem;
    SyncStore *store = [SyncStore sharedStore];
    if (idx == 1) {
        [store resetSyncSinceDate:[NSDate dateWithTimeIntervalSinceNow:-24 * 3600] clearPending:NO];
        [[SyncLogStore sharedStore] logCategory:@"SYNC" message:@"Đổi mốc quét: 24 giờ gần đây."];
    } else if (idx == 2) {
        [store resetSyncSinceDate:[NSDate dateWithTimeIntervalSinceNow:-7 * 24 * 3600] clearPending:NO];
        [[SyncLogStore sharedStore] logCategory:@"SYNC" message:@"Đổi mốc quét: 7 ngày gần đây."];
    } else if (idx == 3) {
        [store resetSyncSinceDate:nil clearPending:NO];
        [[SyncLogStore sharedStore] logCategory:@"SYNC" message:@"Đổi mốc quét: Tất cả ảnh chưa sync."];
    } else if (idx == 4) {
        [store resetSyncSinceDate:[NSDate date] clearPending:YES];
        [self.selectedIDs removeAllObjects];
        [[SyncLogStore sharedStore] logCategory:@"SYNC" message:@"Đặt mốc theo dõi từ lúc này."];
    }
    [self reloadDataAndNotify];
}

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
    [self.collectionView reloadData];
    [self updateUIStates];
}

- (void)onSkipSelected:(id)sender {
    (void)sender;
    if (self.selectedIDs.count == 0) return;

    NSMutableArray<NSString *> *skippedSelected = [NSMutableArray array];
    NSMutableArray<NSString *> *activeSelected = [NSMutableArray array];
    for (PendingMediaItem *item in self.items) {
        if ([self.selectedIDs containsObject:item.localIdentifier]) {
            if (item.isSkipped) [skippedSelected addObject:item.localIdentifier];
            else [activeSelected addObject:item.localIdentifier];
        }
    }

    SyncStore *store = [SyncStore sharedStore];
    if (skippedSelected.count > 0 && activeSelected.count == 0) {
        [store restoreSkippedAssets:skippedSelected];
        [[SyncLogStore sharedStore] logCategory:@"SYNC" message:[NSString stringWithFormat:@"Khôi phục %lu mục đã bỏ qua.", (unsigned long)skippedSelected.count]];
    } else if (activeSelected.count > 0) {
        [store markAssetsAsSkipped:activeSelected];
        for (NSString *aid in activeSelected) [self.selectedIDs removeObject:aid];
        [[SyncLogStore sharedStore] logCategory:@"SYNC" message:[NSString stringWithFormat:@"Bỏ qua %lu mục.", (unsigned long)activeSelected.count]];
    }
    [self reloadDataAndNotify];
}

- (void)onSendAirDrop:(id)sender {
    (void)sender;
    if (self.airDropCoordinator.isBusy) return;
    NSMutableArray<PendingMediaItem *> *toSend = [NSMutableArray array];
    for (PendingMediaItem *item in self.items) {
        if ([self.selectedIDs containsObject:item.localIdentifier]) {
            [toSend addObject:item];
        }
    }
    if (toSend.count == 0) return;
    [self.airDropCoordinator sendPendingItemsViaAirDrop:toSend];
}

- (void)onConfirmReceived:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    NSArray<NSString *> *confirmed = [store.pendingConfirmationAssetIDs copy];

    NSMutableArray<NSString *> *photoIDs = [NSMutableArray array];
    NSMutableArray<NSString *> *recordingIDs = [NSMutableArray array];
    unsigned long long totalRecBytes = 0;

    for (NSString *aid in confirmed) {
        if ([SyncStore isRecordingItemID:aid]) {
            [recordingIDs addObject:aid];
            NSURL *url = [store recordingFileURLForItemID:aid];
            if (url) {
                NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:url.path error:nil];
                totalRecBytes += [attrs[NSFileSize] unsignedLongLongValue];
            }
        } else {
            [photoIDs addObject:aid];
        }
    }

    if (photoIDs.count > 0) [store markAssetsAsSynced:photoIDs];
    [self.airDropCoordinator cleanupAllTemporaryExports];

    if (recordingIDs.count > 0) {
        double totalMB = (double)totalRecBytes / (1024.0 * 1024.0);
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Xoá video quay tạm trên máy Mac?";
        alert.informativeText = [NSString stringWithFormat:@"Bạn đã xác nhận iPhone nhận xong %lu video quay (tổng %.1f MB). Bạn có muốn xoá các file này khỏi máy Mac cho nhẹ ổ cứng không?",
                                 (unsigned long)recordingIDs.count, totalMB];
        [alert addButtonWithTitle:@"Xoá cho nhẹ máy"];
        [alert addButtonWithTitle:@"Giữ lại trong Recordings"];
        alert.alertStyle = NSAlertStyleInformational;

        NSModalResponse resp = [alert runModal];
        if (resp == NSAlertFirstButtonReturn) {
            [store deleteRecordingFilesForItemIDs:recordingIDs];
            [[SyncLogStore sharedStore] logCategory:@"REC" message:[NSString stringWithFormat:@"Đã xoá %lu file quay tạm sau khi sync.", (unsigned long)recordingIDs.count]];
        } else {
            [store markAssetsAsSynced:recordingIDs];
        }
    }

    [[SyncLogStore sharedStore] logCategory:@"SYNC" message:[NSString stringWithFormat:@"Xác nhận đã nhận %lu mục trên iPhone.", (unsigned long)confirmed.count]];
    [self reloadDataAndNotify];
}

- (void)onResendPending:(id)sender {
    (void)sender;
    NSArray<NSString *> *pendingIDs = [SyncStore sharedStore].pendingConfirmationAssetIDs;
    if (pendingIDs.count == 0 || self.airDropCoordinator.isBusy) return;

    NSSet<NSString *> *pendingSet = [NSSet setWithArray:pendingIDs];
    NSMutableArray<PendingMediaItem *> *toResend = [NSMutableArray array];
    NSMutableArray<NSString *> *missingAssetIDs = [NSMutableArray array];

    for (PendingMediaItem *item in [[PhotoLibraryService sharedService] fetchPendingItems]) {
        if ([pendingSet containsObject:item.localIdentifier]) [toResend addObject:item];
    }

    NSMutableSet<NSString *> *foundIDs = [NSMutableSet set];
    for (PendingMediaItem *m in toResend) [foundIDs addObject:m.localIdentifier];
    for (NSString *pid in pendingIDs) {
        if (![foundIDs containsObject:pid] && ![SyncStore isRecordingItemID:pid]) [missingAssetIDs addObject:pid];
    }
    if (missingAssetIDs.count > 0) {
        PHFetchResult<PHAsset *> *result = [PHAsset fetchAssetsWithLocalIdentifiers:missingAssetIDs options:nil];
        [result enumerateObjectsUsingBlock:^(PHAsset * _Nonnull asset, NSUInteger idx, BOOL * _Nonnull stop) {
            (void)idx; (void)stop;
            PendingMediaItem *m = [[PendingMediaItem alloc] init];
            m.asset = asset;
            m.localIdentifier = asset.localIdentifier;
            m.creationDate = asset.creationDate;
            [toResend addObject:m];
        }];
    }

    if (toResend.count == 0) {
        [self onDismissConfirmation:nil];
        return;
    }
    [self.airDropCoordinator sendPendingItemsViaAirDrop:toResend];
}

- (void)onDismissConfirmation:(id)sender {
    (void)sender;
    SyncStore *store = [SyncStore sharedStore];
    store.pendingConfirmationAssetIDs = @[];
    [store save];
    [self updateUIStates];
}

#pragma mark - NSCollectionViewDataSource

- (NSInteger)collectionView:(NSCollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    (void)collectionView; (void)section;
    return (NSInteger)self.items.count;
}

- (NSCollectionViewItem *)collectionView:(NSCollectionView *)collectionView
     itemForRepresentedObjectAtIndexPath:(NSIndexPath *)indexPath {
    SyncMediaGridItem *gridItem = [collectionView makeItemWithIdentifier:kSyncMediaGridItemIdentifier forIndexPath:indexPath];
    PendingMediaItem *item = self.items[(NSUInteger)indexPath.item];
    SyncMediaCardView *card = gridItem.cardView;

    gridItem.assetID = item.localIdentifier;
    card.isItemSelected = [self.selectedIDs containsObject:item.localIdentifier];
    card.isItemSkipped = item.isSkipped;
    [card updateVisualStyle];

    card.titleLabel.stringValue = item.displayName;

    if (item.isSkipped) {
        card.badgeLabel.stringValue = [NSString stringWithFormat:@" BỎ QUA "];
        card.badgeLabel.textColor = [NSColor systemYellowColor];
        card.badgeLabel.layer.backgroundColor = [NSColor colorWithWhite:0.08 alpha:0.82].CGColor;
    } else if (item.isRecordingItem) {
        card.badgeLabel.stringValue = @" REC ";
        card.badgeLabel.textColor = [NSColor whiteColor];
        card.badgeLabel.layer.backgroundColor = [[SyncTheme dangerColor] colorWithAlphaComponent:0.92].CGColor;
    } else if (item.isLivePhoto) {
        card.badgeLabel.stringValue = @" LIVE ";
        card.badgeLabel.textColor = [NSColor whiteColor];
        card.badgeLabel.layer.backgroundColor = [[NSColor systemPurpleColor] colorWithAlphaComponent:0.90].CGColor;
    } else if (item.isVideo) {
        card.badgeLabel.stringValue = @" VIDEO ";
        card.badgeLabel.textColor = [NSColor whiteColor];
        card.badgeLabel.layer.backgroundColor = [[SyncTheme accentColor] colorWithAlphaComponent:0.92].CGColor;
    } else {
        card.badgeLabel.stringValue = @" ẢNH ";
        card.badgeLabel.textColor = [NSColor whiteColor];
        card.badgeLabel.layer.backgroundColor = [NSColor colorWithWhite:0.12 alpha:0.82].CGColor;
    }

    NSString *dateStr = item.creationDate ? [self.rowDateFormatter stringFromDate:item.creationDate] : @"Không rõ";
    if (item.isRecordingItem) {
        double mb = (double)item.fileSizeBytes / (1024.0 * 1024.0);
        if (item.durationSeconds >= 0) {
            NSInteger durSec = (NSInteger)llround(item.durationSeconds);
            card.subtitleLabel.stringValue = [NSString stringWithFormat:@"%02ld:%02ld · %.1f MB",
                                              (long)(durSec / 60), (long)(durSec % 60), mb];
        } else {
            card.subtitleLabel.stringValue = [NSString stringWithFormat:@"MP4 · %.1f MB", mb];
        }
    } else {
        card.subtitleLabel.stringValue = dateStr;
    }

    card.previewPlayButton.hidden = !item.isRecordingItem;

    __weak typeof(self) weakSelf = self;
    gridItem.onToggleSelection = ^(NSString *assetID) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        if ([strongSelf.selectedIDs containsObject:assetID]) {
            [strongSelf.selectedIDs removeObject:assetID];
        } else {
            [strongSelf.selectedIDs addObject:assetID];
        }
        [strongSelf.collectionView reloadItemsAtIndexPaths:[NSSet setWithObject:indexPath]];
        [strongSelf updateUIStates];
    };

    gridItem.onPreviewRecording = ^(NSString *assetID) {
        NSURL *url = [[SyncStore sharedStore] recordingFileURLForItemID:assetID];
        if (url && [[NSFileManager defaultManager] fileExistsAtPath:url.path]) {
            [[NSWorkspace sharedWorkspace] openURL:url];
        }
    };

    card.thumbView.image = nil;
    NSString *expectedID = item.localIdentifier;
    [[PhotoLibraryService sharedService] requestThumbnailForItem:item
                                                      targetSize:CGSizeMake(320, 320)
                                                      completion:^(NSImage * _Nullable image) {
        if ([gridItem.assetID isEqualToString:expectedID]) {
            if (image) card.thumbView.image = image;
            if (item.isRecordingItem && item.durationSeconds >= 0) {
                NSInteger durSec = (NSInteger)llround(item.durationSeconds);
                double mb = (double)item.fileSizeBytes / (1024.0 * 1024.0);
                card.subtitleLabel.stringValue = [NSString stringWithFormat:@"%02ld:%02ld · %.1f MB",
                                                  (long)(durSec / 60), (long)(durSec % 60), mb];
            }
        }
    }];

    return gridItem;
}

#pragma mark - AirDropCoordinatorDelegate

- (nullable NSWindow *)airDropAnchorWindow {
    return self.view.window;
}

- (void)airDropDidStartExportingCount:(NSUInteger)count {
    self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đang đóng gói %lu mục...", (unsigned long)count];
    self.sendAirDropButton.enabled = NO;
    self.skipButton.enabled = NO;
}

- (void)airDropDidOpenSheetForCount:(NSUInteger)count {
    self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đang mở AirDrop (%lu mục)...", (unsigned long)count];
}

- (void)airDropDidFinishHandoffWithAssetIDs:(NSArray<NSString *> *)assetIDs {
    self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"Đã chuyển %lu mục sang AirDrop, chờ bạn xác nhận.", (unsigned long)assetIDs.count];
    [self updateUIStates];
}

- (void)airDropDidCancelOrFailWithError:(nullable NSError *)error {
    if (error && error.code != NSUserCancelledError) {
        self.footerStatusLabel.stringValue = [NSString stringWithFormat:@"AirDrop chưa gửi: %@", error.localizedDescription];
    } else {
        self.footerStatusLabel.stringValue = @"Đã huỷ gửi AirDrop.";
    }
    [self updateUIStates];
}

@end
