#import "MainDiagnosticsViewController.h"
#import "PhotoLibraryService.h"
#import "SyncStore.h"
#import "SyncLogStore.h"
#import "SyncTheme.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreGraphics/CoreGraphics.h>

@interface MainDiagnosticsViewController ()

@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@property (nonatomic, strong) NSButton *recheckButton;

@property (nonatomic, strong) NSView *permCard;
@property (nonatomic, strong) NSView *photosDot;
@property (nonatomic, strong) NSTextField *photosStatusLabel;
@property (nonatomic, strong) NSView *screenDot;
@property (nonatomic, strong) NSTextField *screenStatusLabel;
@property (nonatomic, strong) NSView *micDot;
@property (nonatomic, strong) NSTextField *micStatusLabel;

@property (nonatomic, strong) NSView *statsCard;
@property (nonatomic, strong) NSTextField *statsSummaryLabel;
@property (nonatomic, strong) NSTextField *airDropStatusLabel;
@property (nonatomic, strong) NSTextField *storePathLabel;

@property (nonatomic, strong) NSView *logCard;
@property (nonatomic, strong) NSTextView *logTextView;

@end

@implementation MainDiagnosticsViewController

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 640, 540)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildUI];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onLogUpdated:) name:SyncLogStoreDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onStoreUpdated:) name:SyncStoreDidChangeNotification object:nil];

    [self reloadDiagnostics];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onLogUpdated:(NSNotification *)note {
    (void)note;
    self.logTextView.string = [[SyncLogStore sharedStore] formattedLogText];
    [self.logTextView scrollToEndOfDocument:nil];
}

- (void)onStoreUpdated:(NSNotification *)note {
    (void)note;
    [self reloadDiagnostics];
}

- (NSView *)makePermissionRowInCard:(NSView *)card
                              title:(NSString *)title
                                dot:(NSView * __strong *)outDot
                        statusLabel:(NSTextField * __strong *)outStatus
                        buttonTitle:(NSString *)btnTitle
                             action:(SEL)action
                          topAnchor:(NSLayoutYAxisAnchor *)topAnchor
                        topConstant:(CGFloat)topConst {
    NSView *row = [[NSView alloc] initWithFrame:NSZeroRect];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:row];

    NSView *dot = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 10, 10)];
    dot.wantsLayer = YES;
    dot.layer.cornerRadius = 5.0;
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:dot];

    NSTextField *titleLbl = [NSTextField labelWithString:title];
    titleLbl.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:titleLbl];

    NSTextField *statusLbl = [NSTextField labelWithString:@""];
    statusLbl.font = [NSFont systemFontOfSize:11.5];
    statusLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:statusLbl];

    NSButton *btn = [NSButton buttonWithTitle:btnTitle target:self action:action];
    btn.bezelStyle = NSBezelStyleRounded;
    btn.controlSize = NSControlSizeSmall;
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:btn];

    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:topAnchor constant:topConst],
        [row.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [row.heightAnchor constraintEqualToConstant:40],

        [dot.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
        [dot.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [dot.widthAnchor constraintEqualToConstant:10],
        [dot.heightAnchor constraintEqualToConstant:10],

        [titleLbl.topAnchor constraintEqualToAnchor:row.topAnchor constant:3],
        [titleLbl.leadingAnchor constraintEqualToAnchor:dot.trailingAnchor constant:10],
        [titleLbl.trailingAnchor constraintLessThanOrEqualToAnchor:btn.leadingAnchor constant:-10],

        [statusLbl.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:1],
        [statusLbl.leadingAnchor constraintEqualToAnchor:titleLbl.leadingAnchor],
        [statusLbl.trailingAnchor constraintLessThanOrEqualToAnchor:btn.leadingAnchor constant:-10],

        [btn.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [btn.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
    ]];

    *outDot = dot;
    *outStatus = statusLbl;
    return row;
}

- (void)buildUI {
    NSView *root = self.view;

    self.titleLabel = [NSTextField labelWithString:@"Quyền & Chẩn đoán"];
    self.titleLabel.font = [NSFont systemFontOfSize:22 weight:NSFontWeightBold];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.titleLabel];

    self.subtitleLabel = [NSTextField labelWithString:@"Kiểm tra nhanh 3 quyền macOS, dữ liệu đồng bộ và nhật ký hoạt động"];
    self.subtitleLabel.font = [NSFont systemFontOfSize:12];
    self.subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.subtitleLabel];

    self.recheckButton = [NSButton buttonWithTitle:@"Kiểm tra lại" target:self action:@selector(onRecheck:)];
    self.recheckButton.bezelStyle = NSBezelStyleRounded;
    self.recheckButton.controlSize = NSControlSizeSmall;
    self.recheckButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.recheckButton];

    // 1. Permission Card
    self.permCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.permCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.permCard cornerRadius:12.0];
    [root addSubview:self.permCard];

    NSTextField *permHdr = [NSTextField labelWithString:@"QUYỀN HỆ THỐNG MACOS"];
    permHdr.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    permHdr.textColor = [SyncTheme mutedTextColor];
    permHdr.translatesAutoresizingMaskIntoConstraints = NO;
    [self.permCard addSubview:permHdr];

    NSView *dot1 = nil, *dot2 = nil, *dot3 = nil;
    NSTextField *st1 = nil, *st2 = nil, *st3 = nil;
    NSView *r1 = [self makePermissionRowInCard:self.permCard
                                         title:@"Thư viện Photos"
                                           dot:&dot1
                                   statusLabel:&st1
                                   buttonTitle:@"Mở Cài đặt"
                                        action:@selector(onOpenPhotosPrivacy:)
                                     topAnchor:permHdr.bottomAnchor
                                   topConstant:6];
    NSView *r2 = [self makePermissionRowInCard:self.permCard
                                         title:@"Quay màn hình & Âm thanh hệ thống"
                                           dot:&dot2
                                   statusLabel:&st2
                                   buttonTitle:@"Mở Cài đặt"
                                        action:@selector(onOpenScreenPrivacy:)
                                     topAnchor:r1.bottomAnchor
                                   topConstant:4];
    NSView *r3 = [self makePermissionRowInCard:self.permCard
                                         title:@"Microphone"
                                           dot:&dot3
                                   statusLabel:&st3
                                   buttonTitle:@"Mở Cài đặt"
                                        action:@selector(onOpenMicPrivacy:)
                                     topAnchor:r2.bottomAnchor
                                   topConstant:4];
    self.photosDot = dot1; self.photosStatusLabel = st1;
    self.screenDot = dot2; self.screenStatusLabel = st2;
    self.micDot = dot3; self.micStatusLabel = st3;

    [NSLayoutConstraint activateConstraints:@[
        [permHdr.topAnchor constraintEqualToAnchor:self.permCard.topAnchor constant:12],
        [permHdr.leadingAnchor constraintEqualToAnchor:self.permCard.leadingAnchor constant:16],
        [r3.bottomAnchor constraintEqualToAnchor:self.permCard.bottomAnchor constant:-10],
    ]];

    // 2. Stats Card
    self.statsCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.statsCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.statsCard cornerRadius:12.0];
    [root addSubview:self.statsCard];

    NSTextField *statsHdr = [NSTextField labelWithString:@"TRẠNG THÁI & LƯU TRỮ"];
    statsHdr.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    statsHdr.textColor = [SyncTheme mutedTextColor];
    statsHdr.translatesAutoresizingMaskIntoConstraints = NO;
    [self.statsCard addSubview:statsHdr];

    self.statsSummaryLabel = [NSTextField labelWithString:@""];
    self.statsSummaryLabel.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
    self.statsSummaryLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.statsCard addSubview:self.statsSummaryLabel];

    self.airDropStatusLabel = [NSTextField labelWithString:@""];
    self.airDropStatusLabel.font = [NSFont systemFontOfSize:11.5];
    self.airDropStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.statsCard addSubview:self.airDropStatusLabel];

    self.storePathLabel = [NSTextField labelWithString:@""];
    self.storePathLabel.font = [NSFont monospacedSystemFontOfSize:10.5 weight:NSFontWeightRegular];
    self.storePathLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    self.storePathLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.statsCard addSubview:self.storePathLabel];

    NSButton *openDataBtn = [NSButton buttonWithTitle:@"Mở thư mục dữ liệu" target:self action:@selector(onOpenDataDir:)];
    openDataBtn.bezelStyle = NSBezelStyleRounded;
    openDataBtn.controlSize = NSControlSizeSmall;
    openDataBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.statsCard addSubview:openDataBtn];

    [NSLayoutConstraint activateConstraints:@[
        [statsHdr.topAnchor constraintEqualToAnchor:self.statsCard.topAnchor constant:12],
        [statsHdr.leadingAnchor constraintEqualToAnchor:self.statsCard.leadingAnchor constant:16],

        [self.statsSummaryLabel.topAnchor constraintEqualToAnchor:statsHdr.bottomAnchor constant:8],
        [self.statsSummaryLabel.leadingAnchor constraintEqualToAnchor:self.statsCard.leadingAnchor constant:16],
        [self.statsSummaryLabel.trailingAnchor constraintLessThanOrEqualToAnchor:openDataBtn.leadingAnchor constant:-10],

        [self.airDropStatusLabel.topAnchor constraintEqualToAnchor:self.statsSummaryLabel.bottomAnchor constant:4],
        [self.airDropStatusLabel.leadingAnchor constraintEqualToAnchor:self.statsCard.leadingAnchor constant:16],

        [self.storePathLabel.topAnchor constraintEqualToAnchor:self.airDropStatusLabel.bottomAnchor constant:4],
        [self.storePathLabel.leadingAnchor constraintEqualToAnchor:self.statsCard.leadingAnchor constant:16],
        [self.storePathLabel.trailingAnchor constraintEqualToAnchor:self.statsCard.trailingAnchor constant:-16],
        [self.storePathLabel.bottomAnchor constraintEqualToAnchor:self.statsCard.bottomAnchor constant:-12],

        [openDataBtn.centerYAnchor constraintEqualToAnchor:self.statsSummaryLabel.centerYAnchor],
        [openDataBtn.trailingAnchor constraintEqualToAnchor:self.statsCard.trailingAnchor constant:-16],
    ]];

    // 3. Log Card
    self.logCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.logCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.logCard cornerRadius:12.0];
    [root addSubview:self.logCard];

    NSTextField *logHdr = [NSTextField labelWithString:@"NHẬT KÝ HOẠT ĐỘNG GẦN ĐÂY"];
    logHdr.font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightBold];
    logHdr.textColor = [SyncTheme mutedTextColor];
    logHdr.translatesAutoresizingMaskIntoConstraints = NO;
    [self.logCard addSubview:logHdr];

    NSButton *copyLogBtn = [NSButton buttonWithTitle:@"Sao chép" target:self action:@selector(onCopyLog:)];
    copyLogBtn.bezelStyle = NSBezelStyleRounded;
    copyLogBtn.controlSize = NSControlSizeSmall;
    copyLogBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.logCard addSubview:copyLogBtn];

    NSButton *clearLogBtn = [NSButton buttonWithTitle:@"Xoá log" target:self action:@selector(onClearLog:)];
    clearLogBtn.bezelStyle = NSBezelStyleRounded;
    clearLogBtn.controlSize = NSControlSizeSmall;
    clearLogBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [self.logCard addSubview:clearLogBtn];

    NSScrollView *logScroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    logScroll.hasVerticalScroller = YES;
    logScroll.drawsBackground = NO;
    logScroll.borderType = NSNoBorder;
    logScroll.translatesAutoresizingMaskIntoConstraints = NO;

    self.logTextView = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 500, 120)];
    self.logTextView.editable = NO;
    self.logTextView.drawsBackground = NO;
    self.logTextView.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular];
    self.logTextView.textContainerInset = NSMakeSize(2, 4);
    self.logTextView.autoresizingMask = NSViewWidthSizable;
    logScroll.documentView = self.logTextView;
    [self.logCard addSubview:logScroll];

    [NSLayoutConstraint activateConstraints:@[
        [logHdr.topAnchor constraintEqualToAnchor:self.logCard.topAnchor constant:12],
        [logHdr.leadingAnchor constraintEqualToAnchor:self.logCard.leadingAnchor constant:16],

        [clearLogBtn.centerYAnchor constraintEqualToAnchor:logHdr.centerYAnchor],
        [clearLogBtn.trailingAnchor constraintEqualToAnchor:self.logCard.trailingAnchor constant:-16],

        [copyLogBtn.centerYAnchor constraintEqualToAnchor:logHdr.centerYAnchor],
        [copyLogBtn.trailingAnchor constraintEqualToAnchor:clearLogBtn.leadingAnchor constant:-6],

        [logScroll.topAnchor constraintEqualToAnchor:logHdr.bottomAnchor constant:8],
        [logScroll.leadingAnchor constraintEqualToAnchor:self.logCard.leadingAnchor constant:14],
        [logScroll.trailingAnchor constraintEqualToAnchor:self.logCard.trailingAnchor constant:-14],
        [logScroll.bottomAnchor constraintEqualToAnchor:self.logCard.bottomAnchor constant:-10],
    ]];

    [NSLayoutConstraint activateConstraints:@[
        [self.titleLabel.topAnchor constraintEqualToAnchor:root.topAnchor constant:24],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],

        [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:2],
        [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],

        [self.recheckButton.centerYAnchor constraintEqualToAnchor:self.titleLabel.centerYAnchor],
        [self.recheckButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.permCard.topAnchor constraintEqualToAnchor:self.subtitleLabel.bottomAnchor constant:14],
        [self.permCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.permCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.statsCard.topAnchor constraintEqualToAnchor:self.permCard.bottomAnchor constant:12],
        [self.statsCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.statsCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.logCard.topAnchor constraintEqualToAnchor:self.statsCard.bottomAnchor constant:12],
        [self.logCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.logCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
        [self.logCard.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-14],
    ]];

    [self refreshTheme];
}

- (void)refreshTheme {
    self.titleLabel.textColor = [SyncTheme primaryTextColor];
    self.subtitleLabel.textColor = [SyncTheme secondaryTextColor];
    self.statsSummaryLabel.textColor = [SyncTheme primaryTextColor];
    self.airDropStatusLabel.textColor = [SyncTheme secondaryTextColor];
    self.storePathLabel.textColor = [SyncTheme mutedTextColor];
    self.logTextView.textColor = [SyncTheme secondaryTextColor];
    [SyncTheme applyCardStyleToView:self.permCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.statsCard cornerRadius:12.0];
    [SyncTheme applyCardStyleToView:self.logCard cornerRadius:12.0];
}

- (void)reloadDiagnostics {
    // 1. Photos
    PHAuthorizationStatus ph = [[PhotoLibraryService sharedService] currentAuthorizationStatus];
    if (ph == PHAuthorizationStatusAuthorized) {
        self.photosDot.layer.backgroundColor = [NSColor systemGreenColor].CGColor;
        self.photosStatusLabel.stringValue = @"Đã cấp toàn quyền (Full Access)";
        self.photosStatusLabel.textColor = [NSColor systemGreenColor];
    } else if (ph == PHAuthorizationStatusLimited) {
        self.photosDot.layer.backgroundColor = [NSColor systemYellowColor].CGColor;
        self.photosStatusLabel.stringValue = @"Quyền giới hạn (Limited Access) — nên chuyển sang Full Access";
        self.photosStatusLabel.textColor = [NSColor systemYellowColor];
    } else {
        self.photosDot.layer.backgroundColor = [SyncTheme dangerColor].CGColor;
        self.photosStatusLabel.stringValue = @"Chưa cấp quyền đọc thư viện Photos";
        self.photosStatusLabel.textColor = [SyncTheme dangerColor];
    }

    // 2. Screen Capture
    BOOL scOk = CGPreflightScreenCaptureAccess();
    self.screenDot.layer.backgroundColor = scOk ? [NSColor systemGreenColor].CGColor : [SyncTheme dangerColor].CGColor;
    self.screenStatusLabel.stringValue = scOk ? @"Đã cấp quyền quay màn hình & âm thanh hệ thống" : @"Chưa cấp quyền (cần cho tính năng Quay màn hình)";
    self.screenStatusLabel.textColor = scOk ? [NSColor systemGreenColor] : [SyncTheme dangerColor];

    // 3. Mic
    AVAuthorizationStatus mic = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
    if (mic == AVAuthorizationStatusAuthorized) {
        self.micDot.layer.backgroundColor = [NSColor systemGreenColor].CGColor;
        self.micStatusLabel.stringValue = @"Đã cấp quyền Microphone";
        self.micStatusLabel.textColor = [NSColor systemGreenColor];
    } else if (mic == AVAuthorizationStatusNotDetermined) {
        self.micDot.layer.backgroundColor = [NSColor systemYellowColor].CGColor;
        self.micStatusLabel.stringValue = @"Chưa yêu cầu (macOS sẽ hỏi khi bắt đầu quay)";
        self.micStatusLabel.textColor = [NSColor systemYellowColor];
    } else {
        self.micDot.layer.backgroundColor = [SyncTheme dangerColor].CGColor;
        self.micStatusLabel.stringValue = @"Đã từ chối quyền Microphone";
        self.micStatusLabel.textColor = [SyncTheme dangerColor];
    }

    // 4. Stats
    SyncStore *store = [SyncStore sharedStore];
    NSArray<PendingMediaItem *> *recs = [[PhotoLibraryService sharedService] fetchAllRecordingItems];
    unsigned long long recBytes = 0;
    for (PendingMediaItem *r in recs) recBytes += r.fileSizeBytes;
    self.statsSummaryLabel.stringValue = [NSString stringWithFormat:@"Đã sync: %lu · Bỏ qua: %lu · Recordings: %lu file (%.1f MB)",
                                          (unsigned long)store.syncedAssetIDs.count,
                                          (unsigned long)store.skippedAssetIDs.count,
                                          (unsigned long)recs.count,
                                          (double)recBytes / (1024.0 * 1024.0)];

    NSSharingService *airDrop = [NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
    self.airDropStatusLabel.stringValue = airDrop
        ? @"Dịch vụ AirDrop: Sẵn sàng"
        : @"Dịch vụ AirDrop: Không khả dụng trên máy này";

    self.storePathLabel.stringValue = store.stateFileURL.path;
    self.logTextView.string = [[SyncLogStore sharedStore] formattedLogText];
}

#pragma mark - Actions

- (void)onRecheck:(id)sender {
    (void)sender;
    [self reloadDiagnostics];
}

- (void)onOpenPhotosPrivacy:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Photos"];
    if (url) [[NSWorkspace sharedWorkspace] openURL:url];
}

- (void)onOpenScreenPrivacy:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"];
    if (url) [[NSWorkspace sharedWorkspace] openURL:url];
}

- (void)onOpenMicPrivacy:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"];
    if (url) [[NSWorkspace sharedWorkspace] openURL:url];
}

- (void)onOpenDataDir:(id)sender {
    (void)sender;
    [[NSWorkspace sharedWorkspace] openURL:[[SyncStore sharedStore] appSupportDirectoryURL]];
}

- (void)onCopyLog:(id)sender {
    (void)sender;
    NSPasteboard *pb = [NSPasteboard generalPasteboard];
    [pb clearContents];
    [pb setString:[[SyncLogStore sharedStore] formattedLogText] forType:NSPasteboardTypeString];
}

- (void)onClearLog:(id)sender {
    (void)sender;
    [[SyncLogStore sharedStore] clear];
}

@end
