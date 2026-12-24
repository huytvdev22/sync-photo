#import "MainWindowController.h"
#import "MainSyncViewController.h"
#import "MainRecorderViewController.h"
#import "MainArchiveViewController.h"
#import "MainDiagnosticsViewController.h"
#import "MainSettingsViewController.h"
#import "MainAboutViewController.h"
#import "ScreenRecorderService.h"
#import "SyncStore.h"
#import "SyncTheme.h"

#pragma mark - SidebarNavButton

@interface SidebarNavButton : NSView
@property (nonatomic, assign) SyncMainTab tab;
@property (nonatomic, copy) NSString *titleText;
@property (nonatomic, copy) NSString *symbolName;
@property (nonatomic, assign) BOOL isActive;
@property (nonatomic, assign) BOOL isCollapsed;
@property (nonatomic, assign) BOOL isHovering;
@property (nonatomic, assign) NSUInteger badgeCount;
@property (nonatomic, assign) BOOL showLiveDot;
@property (nonatomic, copy, nullable) void (^onSelect)(SyncMainTab tab);
@property (nonatomic, strong, nullable) NSTrackingArea *trackingAreaRef;
@end

@implementation SidebarNavButton

- (instancetype)initWithTab:(SyncMainTab)tab title:(NSString *)title symbol:(NSString *)symbol {
    self = [super initWithFrame:NSMakeRect(0, 0, 180, 38)];
    if (self) {
        _tab = tab;
        _titleText = [title copy];
        _symbolName = [symbol copy];
        self.wantsLayer = YES;
        self.toolTip = title;
        self.translatesAutoresizingMaskIntoConstraints = NO;
    }
    return self;
}

- (NSSize)intrinsicContentSize {
    return NSMakeSize(NSViewNoIntrinsicMetric, 38.0);
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.trackingAreaRef) {
        [self removeTrackingArea:self.trackingAreaRef];
    }
    self.trackingAreaRef = [[NSTrackingArea alloc] initWithRect:self.bounds
                                                        options:(NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect)
                                                          owner:self
                                                       userInfo:nil];
    [self addTrackingArea:self.trackingAreaRef];
}

- (void)mouseEntered:(NSEvent *)event {
    (void)event;
    self.isHovering = YES;
    [self setNeedsDisplay:YES];
}

- (void)mouseExited:(NSEvent *)event {
    (void)event;
    self.isHovering = NO;
    [self setNeedsDisplay:YES];
}

- (void)mouseDown:(NSEvent *)event {
    (void)event;
    if (self.onSelect) {
        self.onSelect(self.tab);
    }
}

- (BOOL)isAccessibilityElement {
    return YES;
}

- (NSAccessibilityRole)accessibilityRole {
    return NSAccessibilityButtonRole;
}

- (NSString *)accessibilityLabel {
    return self.titleText;
}

- (BOOL)accessibilityPerformPress {
    if (self.onSelect) {
        self.onSelect(self.tab);
    }
    return YES;
}

- (void)setIsActive:(BOOL)isActive {
    _isActive = isActive;
    [self setNeedsDisplay:YES];
}

- (void)setIsCollapsed:(BOOL)isCollapsed {
    _isCollapsed = isCollapsed;
    [self setNeedsDisplay:YES];
}

- (void)setBadgeCount:(NSUInteger)badgeCount {
    _badgeCount = badgeCount;
    [self setNeedsDisplay:YES];
}

- (void)setShowLiveDot:(BOOL)showLiveDot {
    _showLiveDot = showLiveDot;
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect pillRect = NSInsetRect(self.bounds, 0, 1);
    NSBezierPath *pill = [NSBezierPath bezierPathWithRoundedRect:pillRect xRadius:10.0 yRadius:10.0];

    BOOL dark = [SyncTheme isDarkAppearanceForView:self];
    if (self.isActive) {
        [[SyncTheme accentPillBackgroundColor] setFill];
        [pill fill];
    } else if (self.isHovering) {
        [(dark ? [NSColor colorWithWhite:1.0 alpha:0.06] : [NSColor colorWithWhite:0.0 alpha:0.05]) setFill];
        [pill fill];
    }

    NSColor *fg = self.isActive
        ? [SyncTheme accentColor]
        : (dark ? [NSColor colorWithWhite:0.86 alpha:1.0] : [NSColor colorWithWhite:0.20 alpha:1.0]);

    NSImage *icon = [NSImage imageWithSystemSymbolName:self.symbolName accessibilityDescription:self.titleText];
    if (icon) {
        NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration configurationWithPointSize:14.0 weight:(self.isActive ? NSFontWeightSemibold : NSFontWeightRegular)];
        NSImage *configured = [icon imageWithSymbolConfiguration:cfg] ?: icon;
        configured.template = YES;

        CGFloat iconSize = 18.0;
        CGFloat iconX = self.isCollapsed ? (self.bounds.size.width - iconSize) / 2.0 : 12.0;
        CGFloat iconY = (self.bounds.size.height - iconSize) / 2.0;
        NSRect iconRect = NSMakeRect(iconX, iconY, iconSize, iconSize);

        // Vẽ tinted SF Symbol chuẩn không bị mờ
        NSImage *tinted = [[NSImage alloc] initWithSize:NSMakeSize(iconSize, iconSize)];
        [tinted lockFocus];
        [configured drawInRect:NSMakeRect(0, 0, iconSize, iconSize) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
        [fg set];
        NSRectFillUsingOperation(NSMakeRect(0, 0, iconSize, iconSize), NSCompositingOperationSourceAtop);
        [tinted unlockFocus];
        [tinted drawInRect:iconRect];
    }

    if (!self.isCollapsed) {
        NSFont *font = [NSFont systemFontOfSize:13.0 weight:(self.isActive ? NSFontWeightSemibold : NSFontWeightMedium)];
        NSDictionary *attrs = @{
            NSFontAttributeName: font,
            NSForegroundColorAttributeName: fg,
        };
        NSSize sz = [self.titleText sizeWithAttributes:attrs];
        CGFloat textX = 38.0;
        CGFloat textY = (self.bounds.size.height - sz.height) / 2.0 + 0.5;
        CGFloat maxTextW = self.bounds.size.width - textX - ((self.badgeCount > 0 || self.showLiveDot) ? 32.0 : 10.0);
        [self.titleText drawInRect:NSMakeRect(textX, textY, MAX(20.0, maxTextW), sz.height) withAttributes:attrs];

        if (self.showLiveDot) {
            NSBezierPath *dot = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(self.bounds.size.width - 18.0, (self.bounds.size.height - 8.0) / 2.0, 8.0, 8.0)];
            [[SyncTheme dangerColor] setFill];
            [dot fill];
        } else if (self.badgeCount > 0) {
            NSString *badgeStr = (self.badgeCount > 99) ? @"99+" : [NSString stringWithFormat:@"%lu", (unsigned long)self.badgeCount];
            NSDictionary *bAttrs = @{
                NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:10.5 weight:NSFontWeightBold],
                NSForegroundColorAttributeName: self.isActive ? [NSColor whiteColor] : fg,
            };
            NSSize bsz = [badgeStr sizeWithAttributes:bAttrs];
            CGFloat bw = MAX(20.0, bsz.width + 10.0);
            CGFloat bh = 18.0;
            NSRect brect = NSMakeRect(self.bounds.size.width - bw - 8.0, (self.bounds.size.height - bh) / 2.0, bw, bh);
            NSBezierPath *bp = [NSBezierPath bezierPathWithRoundedRect:brect xRadius:bh / 2.0 yRadius:bh / 2.0];
            [(self.isActive ? [SyncTheme accentColor] : (dark ? [NSColor colorWithWhite:1.0 alpha:0.14] : [NSColor colorWithWhite:0.0 alpha:0.10])) setFill];
            [bp fill];
            [badgeStr drawInRect:NSMakeRect(brect.origin.x + (bw - bsz.width) / 2.0, brect.origin.y + (bh - bsz.height) / 2.0, bsz.width, bsz.height) withAttributes:bAttrs];
        }
    } else if (self.showLiveDot) {
        NSBezierPath *dot = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(self.bounds.size.width - 12.0, self.bounds.size.height - 12.0, 7.0, 7.0)];
        [[SyncTheme dangerColor] setFill];
        [dot fill];
    } else if (self.badgeCount > 0) {
        NSBezierPath *dot = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(self.bounds.size.width - 12.0, self.bounds.size.height - 12.0, 7.0, 7.0)];
        [[SyncTheme accentColor] setFill];
        [dot fill];
    }
}

@end

#pragma mark - MainWindowController

@interface MainWindowController () <NSWindowDelegate, MainSyncViewControllerDelegate, MainSettingsViewControllerDelegate>

@property (nonatomic, assign, readwrite) SyncMainTab currentTab;
@property (nonatomic, assign) BOOL isSidebarCollapsed;

@property (nonatomic, strong) NSView *sidebarView;
@property (nonatomic, strong) NSLayoutConstraint *sidebarWidthConstraint;
@property (nonatomic, strong) NSView *sidebarDivider;
@property (nonatomic, strong) NSView *rightContainerView;
@property (nonatomic, strong) NSView *contentContainerView;
@property (nonatomic, strong) NSTextField *footerLabel;

@property (nonatomic, strong) NSImageView *brandIconView;
@property (nonatomic, strong) NSButton *collapseButton;
@property (nonatomic, strong) NSButton *quickLogButton;
@property (nonatomic, strong) NSArray<SidebarNavButton *> *navButtons;

@property (nonatomic, strong) MainSyncViewController *syncVC;
@property (nonatomic, strong) MainRecorderViewController *recorderVC;
@property (nonatomic, strong) MainArchiveViewController *archiveVC;
@property (nonatomic, strong) MainDiagnosticsViewController *diagnosticsVC;
@property (nonatomic, strong) MainSettingsViewController *settingsVC;
@property (nonatomic, strong) MainAboutViewController *aboutVC;

@property (nonatomic, weak, nullable) NSViewController *activeVC;

@end

@implementation MainWindowController

- (instancetype)init {
    NSWindowStyleMask mask = (NSWindowStyleMaskTitled |
                              NSWindowStyleMaskClosable |
                              NSWindowStyleMaskMiniaturizable |
                              NSWindowStyleMaskResizable |
                              NSWindowStyleMaskFullSizeContentView);
    NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 940, 710)
                                                styleMask:mask
                                                  backing:NSBackingStoreBuffered
                                                    defer:NO];
    win.minSize = NSMakeSize(820, 670);
    win.title = @"SyncPhoto";
    win.titleVisibility = NSWindowTitleHidden;
    win.titlebarAppearsTransparent = YES;
    win.movableByWindowBackground = YES;
    win.releasedWhenClosed = NO;
    [win center];

    self = [super initWithWindow:win];
    if (self) {
        _currentTab = SyncMainTabHome;
        win.delegate = self;

        _syncVC = [[MainSyncViewController alloc] init];
        _syncVC.delegate = self;

        _recorderVC = [[MainRecorderViewController alloc] init];

        _archiveVC = [[MainArchiveViewController alloc] init];
        _diagnosticsVC = [[MainDiagnosticsViewController alloc] init];

        _settingsVC = [[MainSettingsViewController alloc] init];
        _settingsVC.delegate = self;

        _aboutVC = [[MainAboutViewController alloc] init];

        [self buildLayout];
        [self applyThemeFromStore];
        [self switchToTab:SyncMainTabHome];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(onRecorderStateDidUpdate:)
                                                     name:SyncPhotoRecorderDidUpdateNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)buildLayout {
    NSView *root = self.window.contentView;
    root.wantsLayer = YES;

    // 1. Sidebar
    self.sidebarView = [[NSView alloc] initWithFrame:NSZeroRect];
    self.sidebarView.wantsLayer = YES;
    self.sidebarView.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.sidebarView];

    self.sidebarWidthConstraint = [self.sidebarView.widthAnchor constraintEqualToConstant:208.0];

    // Brand row (né 3 nút traffic lights)
    NSImage *brandImg = [NSImage imageWithSystemSymbolName:@"photo.on.rectangle.angled" accessibilityDescription:@"SyncPhoto"];
    self.brandIconView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    self.brandIconView.image = brandImg;
    self.brandIconView.contentTintColor = [SyncTheme accentColor];
    self.brandIconView.imageScaling = NSImageScaleProportionallyUpOrDown;
    self.brandIconView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.sidebarView addSubview:self.brandIconView];

    NSImage *toggleImg = [NSImage imageWithSystemSymbolName:@"sidebar.left" accessibilityDescription:@"Thu gọn thanh bên"];
    self.collapseButton = toggleImg
        ? [NSButton buttonWithImage:toggleImg target:self action:@selector(onToggleSidebar:)]
        : [NSButton buttonWithTitle:@"◫" target:self action:@selector(onToggleSidebar:)];
    self.collapseButton.bordered = NO;
    self.collapseButton.toolTip = @"Thu gọn / mở rộng thanh bên";
    self.collapseButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.sidebarView addSubview:self.collapseButton];

    // Nav stack
    NSStackView *navStack = [[NSStackView alloc] initWithFrame:NSZeroRect];
    navStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    navStack.alignment = NSLayoutAttributeLeading;
    navStack.spacing = 4.0;
    navStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.sidebarView addSubview:navStack];

    __weak typeof(self) weakSelf = self;
    NSArray<NSDictionary *> *specs = @[
        @{@"tab": @(SyncMainTabHome), @"title": @"Đồng bộ", @"symbol": @"globe"},
        @{@"tab": @(SyncMainTabRecorder), @"title": @"Quay màn hình", @"symbol": @"video"},
        @{@"tab": @(SyncMainTabArchive), @"title": @"Thư viện & Tệp", @"symbol": @"tray.full"},
        @{@"tab": @(SyncMainTabDiagnostics), @"title": @"Chẩn đoán", @"symbol": @"waveform.path.ecg"},
        @{@"tab": @(SyncMainTabSettings), @"title": @"Cài đặt", @"symbol": @"gearshape"},
        @{@"tab": @(SyncMainTabAbout), @"title": @"Thông tin", @"symbol": @"cloud"},
    ];

    NSMutableArray<SidebarNavButton *> *btns = [NSMutableArray array];
    for (NSDictionary *sp in specs) {
        SidebarNavButton *b = [[SidebarNavButton alloc] initWithTab:(SyncMainTab)[sp[@"tab"] integerValue]
                                                              title:sp[@"title"]
                                                             symbol:sp[@"symbol"]];
        b.onSelect = ^(SyncMainTab tab) {
            [weakSelf switchToTab:tab];
        };
        [navStack addArrangedSubview:b];
        [NSLayoutConstraint activateConstraints:@[
            [b.widthAnchor constraintEqualToAnchor:navStack.widthAnchor],
            [b.heightAnchor constraintEqualToConstant:38.0],
        ]];
        [btns addObject:b];
    }
    self.navButtons = btns;

    // Quick log circle button bottom-left (giống nút góc dưới trái ảnh mẫu)
    NSImage *logImg = [NSImage imageWithSystemSymbolName:@"text.bubble" accessibilityDescription:@"Nhật ký & Chẩn đoán"];
    self.quickLogButton = logImg
        ? [NSButton buttonWithImage:logImg target:self action:@selector(onQuickLogClicked:)]
        : [NSButton buttonWithTitle:@"≡" target:self action:@selector(onQuickLogClicked:)];
    self.quickLogButton.bordered = NO;
    self.quickLogButton.wantsLayer = YES;
    self.quickLogButton.layer.cornerRadius = 16.0;
    self.quickLogButton.layer.borderWidth = 1.0;
    self.quickLogButton.toolTip = @"Mở nhanh Chẩn đoán & Nhật ký";
    self.quickLogButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.sidebarView addSubview:self.quickLogButton];

    // 2. Vertical divider
    self.sidebarDivider = [[NSView alloc] initWithFrame:NSZeroRect];
    self.sidebarDivider.wantsLayer = YES;
    self.sidebarDivider.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.sidebarDivider];

    // 3. Right container
    self.rightContainerView = [[NSView alloc] initWithFrame:NSZeroRect];
    self.rightContainerView.wantsLayer = YES;
    self.rightContainerView.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.rightContainerView];

    self.contentContainerView = [[NSView alloc] initWithFrame:NSZeroRect];
    self.contentContainerView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.rightContainerView addSubview:self.contentContainerView];

    NSString *ver = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.3.0";
    self.footerLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"v%@  |  SyncPhoto for macOS", ver]];
    self.footerLabel.font = [NSFont systemFontOfSize:11];
    self.footerLabel.alignment = NSTextAlignmentCenter;
    self.footerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.rightContainerView addSubview:self.footerLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.sidebarView.topAnchor constraintEqualToAnchor:root.topAnchor],
        [self.sidebarView.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [self.sidebarView.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
        self.sidebarWidthConstraint,

        [self.brandIconView.topAnchor constraintEqualToAnchor:self.sidebarView.topAnchor constant:44],
        [self.brandIconView.leadingAnchor constraintEqualToAnchor:self.sidebarView.leadingAnchor constant:18],
        [self.brandIconView.widthAnchor constraintEqualToConstant:26],
        [self.brandIconView.heightAnchor constraintEqualToConstant:22],

        [self.collapseButton.centerYAnchor constraintEqualToAnchor:self.brandIconView.centerYAnchor],
        [self.collapseButton.trailingAnchor constraintEqualToAnchor:self.sidebarView.trailingAnchor constant:-14],
        [self.collapseButton.widthAnchor constraintEqualToConstant:26],
        [self.collapseButton.heightAnchor constraintEqualToConstant:26],

        [navStack.topAnchor constraintEqualToAnchor:self.brandIconView.bottomAnchor constant:20],
        [navStack.leadingAnchor constraintEqualToAnchor:self.sidebarView.leadingAnchor constant:10],
        [navStack.trailingAnchor constraintEqualToAnchor:self.sidebarView.trailingAnchor constant:-10],

        [self.quickLogButton.leadingAnchor constraintEqualToAnchor:self.sidebarView.leadingAnchor constant:16],
        [self.quickLogButton.bottomAnchor constraintEqualToAnchor:self.sidebarView.bottomAnchor constant:-14],
        [self.quickLogButton.widthAnchor constraintEqualToConstant:32],
        [self.quickLogButton.heightAnchor constraintEqualToConstant:32],

        [self.sidebarDivider.topAnchor constraintEqualToAnchor:root.topAnchor],
        [self.sidebarDivider.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
        [self.sidebarDivider.leadingAnchor constraintEqualToAnchor:self.sidebarView.trailingAnchor],
        [self.sidebarDivider.widthAnchor constraintEqualToConstant:1.0],

        [self.rightContainerView.topAnchor constraintEqualToAnchor:root.topAnchor],
        [self.rightContainerView.leadingAnchor constraintEqualToAnchor:self.sidebarDivider.trailingAnchor],
        [self.rightContainerView.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],
        [self.rightContainerView.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],

        [self.contentContainerView.topAnchor constraintEqualToAnchor:self.rightContainerView.topAnchor],
        [self.contentContainerView.leadingAnchor constraintEqualToAnchor:self.rightContainerView.leadingAnchor],
        [self.contentContainerView.trailingAnchor constraintEqualToAnchor:self.rightContainerView.trailingAnchor],
        [self.contentContainerView.bottomAnchor constraintEqualToAnchor:self.footerLabel.topAnchor constant:-2],

        [self.footerLabel.leadingAnchor constraintEqualToAnchor:self.rightContainerView.leadingAnchor constant:16],
        [self.footerLabel.trailingAnchor constraintEqualToAnchor:self.rightContainerView.trailingAnchor constant:-16],
        [self.footerLabel.bottomAnchor constraintEqualToAnchor:self.rightContainerView.bottomAnchor constant:-10],
        [self.footerLabel.heightAnchor constraintEqualToConstant:18],
    ]];
}

#pragma mark - Public API

- (void)showWindowWithTab:(SyncMainTab)tab {
    [self applyThemeFromStore];
    [self switchToTab:tab];
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)showWindowWithRecorderPreselectingWindowID:(CGWindowID)windowID {
    [self.recorderVC preselectWindowID:windowID];
    [self showWindowWithTab:SyncMainTabRecorder];
}

- (void)reloadSyncData {
    [self.syncVC reloadDataAndNotify];
}

- (void)updatePendingBadge:(NSUInteger)count {
    for (SidebarNavButton *b in self.navButtons) {
        if (b.tab == SyncMainTabHome) {
            b.badgeCount = count;
        }
    }
}

- (void)onRecorderStateDidUpdate:(NSNotification *)note {
    (void)note;
    BOOL recording = [ScreenRecorderService sharedService].isRecording;
    for (SidebarNavButton *b in self.navButtons) {
        if (b.tab == SyncMainTabRecorder) {
            b.showLiveDot = recording;
        }
    }
}

- (void)applyThemeFromStore {
    [SyncTheme applyAppearanceToWindow:self.window];
    NSView *root = self.window.contentView;
    root.layer.backgroundColor = [SyncTheme windowBackgroundColor].CGColor;
    self.sidebarView.layer.backgroundColor = [SyncTheme sidebarBackgroundColor].CGColor;
    self.sidebarDivider.layer.backgroundColor = [SyncTheme borderColor].CGColor;
    self.rightContainerView.layer.backgroundColor = [SyncTheme windowBackgroundColor].CGColor;
    self.footerLabel.textColor = [SyncTheme mutedTextColor];
    self.collapseButton.contentTintColor = [SyncTheme secondaryTextColor];
    self.quickLogButton.contentTintColor = [SyncTheme secondaryTextColor];
    self.quickLogButton.layer.borderColor = [SyncTheme borderColor].CGColor;
    self.quickLogButton.layer.backgroundColor = [SyncTheme cardBackgroundColor].CGColor;

    for (SidebarNavButton *b in self.navButtons) {
        [b setNeedsDisplay:YES];
    }

    [self.syncVC refreshTheme];
    [self.recorderVC refreshTheme];
    [self.archiveVC refreshTheme];
    [self.diagnosticsVC refreshTheme];
    [self.settingsVC refreshTheme];
    [self.aboutVC refreshTheme];
}

#pragma mark - Navigation

- (NSViewController *)viewControllerForTab:(SyncMainTab)tab {
    switch (tab) {
        case SyncMainTabHome: return self.syncVC;
        case SyncMainTabRecorder: return self.recorderVC;
        case SyncMainTabArchive: return self.archiveVC;
        case SyncMainTabDiagnostics: return self.diagnosticsVC;
        case SyncMainTabSettings: return self.settingsVC;
        case SyncMainTabAbout: return self.aboutVC;
    }
}

- (void)switchToTab:(SyncMainTab)tab {
    NSViewController *nextVC = [self viewControllerForTab:tab];
    if (self.activeVC == nextVC) {
        if (tab == SyncMainTabHome) [self.syncVC reloadDataAndNotify];
        else if (tab == SyncMainTabRecorder) [self.recorderVC tabDidBecomeVisible];
        else if (tab == SyncMainTabArchive) [self.archiveVC reloadData];
        else if (tab == SyncMainTabDiagnostics) [self.diagnosticsVC reloadDiagnostics];
        else if (tab == SyncMainTabSettings) [self.settingsVC reloadFromStore];
        return;
    }

    if (self.activeVC == self.recorderVC) {
        [self.recorderVC tabDidBecomeHidden];
    }
    if (self.activeVC) {
        [self.activeVC.view removeFromSuperview];
    }

    self.currentTab = tab;
    self.activeVC = nextVC;

    NSView *v = nextVC.view;
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentContainerView addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [v.topAnchor constraintEqualToAnchor:self.contentContainerView.topAnchor],
        [v.leadingAnchor constraintEqualToAnchor:self.contentContainerView.leadingAnchor],
        [v.trailingAnchor constraintEqualToAnchor:self.contentContainerView.trailingAnchor],
        [v.bottomAnchor constraintEqualToAnchor:self.contentContainerView.bottomAnchor],
    ]];

    for (SidebarNavButton *b in self.navButtons) {
        b.isActive = (b.tab == tab);
    }

    if (tab == SyncMainTabHome) [self.syncVC reloadDataAndNotify];
    else if (tab == SyncMainTabRecorder) [self.recorderVC tabDidBecomeVisible];
    else if (tab == SyncMainTabArchive) [self.archiveVC reloadData];
    else if (tab == SyncMainTabDiagnostics) [self.diagnosticsVC reloadDiagnostics];
    else if (tab == SyncMainTabSettings) [self.settingsVC reloadFromStore];
}

- (void)onToggleSidebar:(id)sender {
    (void)sender;
    self.isSidebarCollapsed = !self.isSidebarCollapsed;
    CGFloat targetW = self.isSidebarCollapsed ? 68.0 : 208.0;
    self.brandIconView.hidden = self.isSidebarCollapsed;
    for (SidebarNavButton *b in self.navButtons) {
        b.isCollapsed = self.isSidebarCollapsed;
    }
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0.16;
        self.sidebarWidthConstraint.animator.constant = targetW;
    }];
}

- (void)onQuickLogClicked:(id)sender {
    (void)sender;
    [self switchToTab:SyncMainTabDiagnostics];
}

#pragma mark - Delegates

- (void)mainSyncDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation {
    [self updatePendingBadge:pendingCount];
    [self.delegate mainWindowDidUpdatePendingCount:pendingCount hasPendingConfirmation:hasPendingConfirmation];
}

- (void)mainSyncDidRequestOpenRecorderTab {
    [self switchToTab:SyncMainTabRecorder];
}

- (void)mainSettingsDidChangeTheme {
    [self applyThemeFromStore];
}

- (void)windowWillClose:(NSNotification *)notification {
    (void)notification;
    [self.recorderVC tabDidBecomeHidden];
    [self.delegate mainWindowDidClose];
}

@end
