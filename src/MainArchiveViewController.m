#import "MainArchiveViewController.h"
#import "PhotoLibraryService.h"
#import "AirDropCoordinator.h"
#import "ScreenRecorderService.h"
#import "SyncStore.h"
#import "SyncLogStore.h"
#import "SyncTheme.h"

@interface ArchiveRowCellView : NSTableCellView
@property (nonatomic, strong) NSImageView *thumbView;
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@property (nonatomic, strong) NSTextField *badgeLabel;
@property (nonatomic, strong) NSButton *primaryBtn;
@property (nonatomic, strong) NSButton *secondaryBtn;
@property (nonatomic, copy) NSString *itemID;
@end

@implementation ArchiveRowCellView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _thumbView = [[NSImageView alloc] initWithFrame:NSZeroRect];
        _thumbView.imageScaling = NSImageScaleProportionallyUpOrDown;
        _thumbView.wantsLayer = YES;
        _thumbView.layer.cornerRadius = 6.0;
        _thumbView.layer.masksToBounds = YES;
        _thumbView.layer.backgroundColor = [NSColor colorWithWhite:0.08 alpha:1.0].CGColor;
        _thumbView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_thumbView];

        _titleLabel = [NSTextField labelWithString:@""];
        _titleLabel.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_titleLabel];

        _subtitleLabel = [NSTextField labelWithString:@""];
        _subtitleLabel.font = [NSFont systemFontOfSize:11];
        _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_subtitleLabel];

        _badgeLabel = [NSTextField labelWithString:@""];
        _badgeLabel.font = [NSFont systemFontOfSize:10 weight:NSFontWeightBold];
        _badgeLabel.alignment = NSTextAlignmentCenter;
        _badgeLabel.wantsLayer = YES;
        _badgeLabel.layer.cornerRadius = 4.0;
        _badgeLabel.layer.masksToBounds = YES;
        _badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_badgeLabel];

        _primaryBtn = [NSButton buttonWithTitle:@"" target:nil action:nil];
        _primaryBtn.bezelStyle = NSBezelStyleRounded;
        _primaryBtn.controlSize = NSControlSizeSmall;
        _primaryBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_primaryBtn];

        _secondaryBtn = [NSButton buttonWithTitle:@"" target:nil action:nil];
        _secondaryBtn.bezelStyle = NSBezelStyleRounded;
        _secondaryBtn.controlSize = NSControlSizeSmall;
        _secondaryBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_secondaryBtn];

        [NSLayoutConstraint activateConstraints:@[
            [_thumbView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
            [_thumbView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_thumbView.widthAnchor constraintEqualToConstant:44],
            [_thumbView.heightAnchor constraintEqualToConstant:44],

            [_titleLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:10],
            [_titleLabel.leadingAnchor constraintEqualToAnchor:_thumbView.trailingAnchor constant:12],
            [_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_badgeLabel.leadingAnchor constant:-8],

            [_subtitleLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:3],
            [_subtitleLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_subtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_primaryBtn.leadingAnchor constant:-10],

            [_secondaryBtn.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_secondaryBtn.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10],

            [_primaryBtn.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_primaryBtn.trailingAnchor constraintEqualToAnchor:_secondaryBtn.leadingAnchor constant:-6],

            [_badgeLabel.centerYAnchor constraintEqualToAnchor:_titleLabel.centerYAnchor],
            [_badgeLabel.trailingAnchor constraintEqualToAnchor:_primaryBtn.leadingAnchor constant:-10],
            [_badgeLabel.heightAnchor constraintEqualToConstant:18],
        ]];
    }
    return self;
}

@end

@interface MainArchiveViewController () <NSTableViewDataSource, NSTableViewDelegate, AirDropCoordinatorDelegate>

@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSSegmentedControl *segmentControl;
@property (nonatomic, strong) NSButton *openFinderButton;
@property (nonatomic, strong) NSButton *cleanupSyncedButton;
@property (nonatomic, strong) NSTextField *summaryLabel;

@property (nonatomic, strong) NSView *tableCard;
@property (nonatomic, strong) NSScrollView *scrollView;
@property (nonatomic, strong) NSTableView *tableView;
@property (nonatomic, strong) NSTextField *emptyLabel;

@property (nonatomic, strong) NSArray<PendingMediaItem *> *skippedItems;
@property (nonatomic, strong) NSArray<PendingMediaItem *> *recordingItems;
@property (nonatomic, strong) NSDateFormatter *dateFormatter;
@property (nonatomic, strong) AirDropCoordinator *airDropCoordinator;

@end

@implementation MainArchiveViewController

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 640, 540)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.skippedItems = @[];
    self.recordingItems = @[];
    self.dateFormatter = [[NSDateFormatter alloc] init];
    self.dateFormatter.dateFormat = @"dd/MM/yyyy HH:mm";
    self.airDropCoordinator = [[AirDropCoordinator alloc] init];
    self.airDropCoordinator.delegate = self;

    [self buildUI];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onExternalUpdate:) name:SyncStoreDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onExternalUpdate:) name:PhotoLibraryDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onExternalUpdate:) name:SyncPhotoRecorderDidFinishNotification object:nil];

    [self reloadData];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onExternalUpdate:(NSNotification *)note {
    (void)note;
    [self reloadData];
}

- (void)buildUI {
    NSView *root = self.view;

    self.titleLabel = [NSTextField labelWithString:@"Thư viện & Tệp"];
    self.titleLabel.font = [NSFont systemFontOfSize:22 weight:NSFontWeightBold];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.titleLabel];

    self.segmentControl = [NSSegmentedControl segmentedControlWithLabels:@[@"Ảnh đã bỏ qua", @"Video đã quay"]
                                                            trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                  target:self
                                                                  action:@selector(onSegmentChanged:)];
    self.segmentControl.selectedSegment = 0;
    self.segmentControl.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.segmentControl];

    self.openFinderButton = [NSButton buttonWithTitle:@"Mở Finder" target:self action:@selector(onOpenRecordingsFolder:)];
    self.openFinderButton.bezelStyle = NSBezelStyleRounded;
    self.openFinderButton.controlSize = NSControlSizeSmall;
    self.openFinderButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.openFinderButton];

    self.cleanupSyncedButton = [NSButton buttonWithTitle:@"Dọn video đã sync" target:self action:@selector(onCleanupSyncedRecordings:)];
    self.cleanupSyncedButton.bezelStyle = NSBezelStyleRounded;
    self.cleanupSyncedButton.controlSize = NSControlSizeSmall;
    self.cleanupSyncedButton.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.cleanupSyncedButton];

    self.summaryLabel = [NSTextField labelWithString:@""];
    self.summaryLabel.font = [NSFont systemFontOfSize:12];
    self.summaryLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.summaryLabel];

    self.tableCard = [[NSView alloc] initWithFrame:NSZeroRect];
    self.tableCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SyncTheme applyCardStyleToView:self.tableCard cornerRadius:12.0];
    [root addSubview:self.tableCard];

    self.tableView = [[NSTableView alloc] initWithFrame:NSZeroRect];
    NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"ArchiveCol"];
    col.width = 560;
    [self.tableView addTableColumn:col];
    self.tableView.headerView = nil;
    self.tableView.rowHeight = 60.0;
    self.tableView.backgroundColor = [NSColor clearColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;

    self.scrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    self.scrollView.hasVerticalScroller = YES;
    self.scrollView.drawsBackground = NO;
    self.scrollView.borderType = NSNoBorder;
    self.scrollView.documentView = self.tableView;
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tableCard addSubview:self.scrollView];

    self.emptyLabel = [NSTextField labelWithString:@"Không có mục nào."];
    self.emptyLabel.font = [NSFont systemFontOfSize:13];
    self.emptyLabel.alignment = NSTextAlignmentCenter;
    self.emptyLabel.hidden = YES;
    self.emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tableCard addSubview:self.emptyLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.titleLabel.topAnchor constraintEqualToAnchor:root.topAnchor constant:24],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],

        [self.segmentControl.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:12],
        [self.segmentControl.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],

        [self.openFinderButton.centerYAnchor constraintEqualToAnchor:self.segmentControl.centerYAnchor],
        [self.openFinderButton.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.cleanupSyncedButton.centerYAnchor constraintEqualToAnchor:self.segmentControl.centerYAnchor],
        [self.cleanupSyncedButton.trailingAnchor constraintEqualToAnchor:self.openFinderButton.leadingAnchor constant:-8],

        [self.summaryLabel.topAnchor constraintEqualToAnchor:self.segmentControl.bottomAnchor constant:10],
        [self.summaryLabel.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.summaryLabel.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],

        [self.tableCard.topAnchor constraintEqualToAnchor:self.summaryLabel.bottomAnchor constant:10],
        [self.tableCard.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:22],
        [self.tableCard.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-22],
        [self.tableCard.bottomAnchor constraintEqualToAnchor:root.bottomAnchor constant:-16],

        [self.scrollView.topAnchor constraintEqualToAnchor:self.tableCard.topAnchor constant:4],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.tableCard.leadingAnchor constant:4],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.tableCard.trailingAnchor constant:-4],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.tableCard.bottomAnchor constant:-4],

        [self.emptyLabel.centerXAnchor constraintEqualToAnchor:self.tableCard.centerXAnchor],
        [self.emptyLabel.centerYAnchor constraintEqualToAnchor:self.tableCard.centerYAnchor],
    ]];

    [self refreshTheme];
}

- (void)refreshTheme {
    self.titleLabel.textColor = [SyncTheme primaryTextColor];
    self.summaryLabel.textColor = [SyncTheme secondaryTextColor];
    self.emptyLabel.textColor = [SyncTheme mutedTextColor];
    [SyncTheme applyCardStyleToView:self.tableCard cornerRadius:12.0];
    [self.tableView reloadData];
}

- (NSArray<PendingMediaItem *> *)currentItems {
    return (self.segmentControl.selectedSegment == 0) ? self.skippedItems : self.recordingItems;
}

- (void)reloadData {
    PhotoLibraryService *svc = [PhotoLibraryService sharedService];
    self.skippedItems = [svc fetchSkippedItems];
    self.recordingItems = [svc fetchAllRecordingItems];

    unsigned long long totalBytes = 0;
    NSUInteger syncedRecCount = 0;
    for (PendingMediaItem *item in self.recordingItems) {
        totalBytes += item.fileSizeBytes;
        if (item.isSynced) syncedRecCount++;
    }
    double totalMB = (double)totalBytes / (1024.0 * 1024.0);

    [self.segmentControl setLabel:[NSString stringWithFormat:@"Ảnh đã bỏ qua (%lu)", (unsigned long)self.skippedItems.count] forSegment:0];
    [self.segmentControl setLabel:[NSString stringWithFormat:@"Video đã quay (%lu)", (unsigned long)self.recordingItems.count] forSegment:1];

    BOOL isRecTab = (self.segmentControl.selectedSegment == 1);
    self.openFinderButton.hidden = !isRecTab;
    self.cleanupSyncedButton.hidden = !isRecTab;
    self.cleanupSyncedButton.enabled = (syncedRecCount > 0);

    if (isRecTab) {
        self.summaryLabel.stringValue = [NSString stringWithFormat:@"%lu tệp video trong Recordings · Tổng dung lượng %.1f MB (%lu đã sync)",
                                         (unsigned long)self.recordingItems.count, totalMB, (unsigned long)syncedRecCount];
        self.emptyLabel.stringValue = @"Chưa có video quay tạm nào trong thư mục Recordings.";
    } else {
        self.summaryLabel.stringValue = [NSString stringWithFormat:@"%lu mục đang được bỏ qua — bạn có thể khôi phục hoặc gửi lại qua AirDrop.",
                                         (unsigned long)self.skippedItems.count];
        self.emptyLabel.stringValue = @"Chưa có ảnh hay video nào bị bỏ qua.";
    }

    BOOL empty = ([self currentItems].count == 0);
    self.emptyLabel.hidden = !empty;
    self.scrollView.hidden = empty;
    [self.tableView reloadData];
}

#pragma mark - Actions

- (void)onSegmentChanged:(id)sender {
    (void)sender;
    [self reloadData];
}

- (void)onOpenRecordingsFolder:(id)sender {
    (void)sender;
    [[NSWorkspace sharedWorkspace] openURL:[[SyncStore sharedStore] recordingsDirectoryURL]];
}

- (void)onCleanupSyncedRecordings:(id)sender {
    (void)sender;
    NSMutableArray<NSString *> *syncedIDs = [NSMutableArray array];
    unsigned long long bytes = 0;
    for (PendingMediaItem *item in self.recordingItems) {
        if (item.isSynced) {
            [syncedIDs addObject:item.localIdentifier];
            bytes += item.fileSizeBytes;
        }
    }
    if (syncedIDs.count == 0) return;

    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"Dọn các video đã đồng bộ?";
    alert.informativeText = [NSString stringWithFormat:@"Sẽ xoá vĩnh viễn %lu tệp video đã xác nhận sync (giải phóng %.1f MB).",
                             (unsigned long)syncedIDs.count, (double)bytes / (1024.0 * 1024.0)];
    [alert addButtonWithTitle:@"Xoá cho nhẹ máy"];
    [alert addButtonWithTitle:@"Huỷ"];
    alert.alertStyle = NSAlertStyleWarning;

    if ([alert runModal] == NSAlertFirstButtonReturn) {
        [[SyncStore sharedStore] deleteRecordingFilesForItemIDs:syncedIDs];
        [[SyncLogStore sharedStore] logCategory:@"REC" message:[NSString stringWithFormat:@"Dọn %lu video đã sync.", (unsigned long)syncedIDs.count]];
        [self reloadData];
    }
}

- (void)onPrimaryRowAction:(NSButton *)sender {
    NSInteger row = sender.tag;
    NSArray<PendingMediaItem *> *list = [self currentItems];
    if (row < 0 || (NSUInteger)row >= list.count) return;
    PendingMediaItem *item = list[(NSUInteger)row];

    if (self.segmentControl.selectedSegment == 0) {
        // Khôi phục ảnh đã bỏ qua
        [[SyncStore sharedStore] restoreSkippedAssets:@[item.localIdentifier]];
        [[SyncLogStore sharedStore] logCategory:@"SYNC" message:[NSString stringWithFormat:@"Khôi phục: %@", item.displayName]];
        [self reloadData];
    } else {
        // Xem video
        if (item.recordingFileURL && [[NSFileManager defaultManager] fileExistsAtPath:item.recordingFileURL.path]) {
            [[NSWorkspace sharedWorkspace] openURL:item.recordingFileURL];
        }
    }
}

- (void)onSecondaryRowAction:(NSButton *)sender {
    NSInteger row = sender.tag;
    NSArray<PendingMediaItem *> *list = [self currentItems];
    if (row < 0 || (NSUInteger)row >= list.count) return;
    PendingMediaItem *item = list[(NSUInteger)row];

    if (self.segmentControl.selectedSegment == 0) {
        if (!self.airDropCoordinator.isBusy) {
            [self.airDropCoordinator sendPendingItemsViaAirDrop:@[item]];
        }
    } else {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Xoá tệp video này?";
        alert.informativeText = [NSString stringWithFormat:@"Tệp \"%@\" (%.1f MB) sẽ bị xoá khỏi thư mục Recordings.",
                                 item.displayName, (double)item.fileSizeBytes / (1024.0 * 1024.0)];
        [alert addButtonWithTitle:@"Xoá"];
        [alert addButtonWithTitle:@"Huỷ"];
        alert.alertStyle = NSAlertStyleWarning;
        if ([alert runModal] == NSAlertFirstButtonReturn) {
            [[SyncStore sharedStore] deleteRecordingFilesForItemIDs:@[item.localIdentifier]];
            [[SyncLogStore sharedStore] logCategory:@"REC" message:[NSString stringWithFormat:@"Đã xoá: %@", item.displayName]];
            [self reloadData];
        }
    }
}

#pragma mark - NSTableView

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    (void)tableView;
    return (NSInteger)[self currentItems].count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    (void)tableColumn;
    static NSString *cellID = @"ArchiveRowCell";
    ArchiveRowCellView *cell = [tableView makeViewWithIdentifier:cellID owner:self];
    if (!cell) {
        cell = [[ArchiveRowCellView alloc] initWithFrame:NSMakeRect(0, 0, 560, 60)];
        cell.identifier = cellID;
    }

    BOOL isRecTab = (self.segmentControl.selectedSegment == 1);
    PendingMediaItem *item = [self currentItems][(NSUInteger)row];
    cell.itemID = item.localIdentifier;
    cell.titleLabel.stringValue = item.displayName;
    cell.titleLabel.textColor = [SyncTheme primaryTextColor];
    cell.subtitleLabel.textColor = [SyncTheme mutedTextColor];

    NSString *dateStr = item.creationDate ? [self.dateFormatter stringFromDate:item.creationDate] : @"Không rõ";
    if (isRecTab) {
        double mb = (double)item.fileSizeBytes / (1024.0 * 1024.0);
        if (item.durationSeconds >= 0) {
            NSInteger dur = (NSInteger)llround(item.durationSeconds);
            cell.subtitleLabel.stringValue = [NSString stringWithFormat:@"%@ · %02ld:%02ld · %.1f MB", dateStr, (long)(dur / 60), (long)(dur % 60), mb];
        } else {
            cell.subtitleLabel.stringValue = [NSString stringWithFormat:@"%@ · %.1f MB", dateStr, mb];
        }
        if (item.isSynced) {
            cell.badgeLabel.stringValue = @" ĐÃ SYNC ";
            cell.badgeLabel.textColor = [NSColor systemGreenColor];
            cell.badgeLabel.layer.backgroundColor = [[NSColor systemGreenColor] colorWithAlphaComponent:0.15].CGColor;
        } else if (item.isSkipped) {
            cell.badgeLabel.stringValue = @" BỎ QUA ";
            cell.badgeLabel.textColor = [NSColor systemYellowColor];
            cell.badgeLabel.layer.backgroundColor = [[NSColor systemYellowColor] colorWithAlphaComponent:0.15].CGColor;
        } else {
            cell.badgeLabel.stringValue = @" CHỜ GỬI ";
            cell.badgeLabel.textColor = [SyncTheme accentColor];
            cell.badgeLabel.layer.backgroundColor = [SyncTheme accentPillBackgroundColor].CGColor;
        }
        cell.primaryBtn.title = @"▶ Xem";
        cell.secondaryBtn.title = @"Xoá";
    } else {
        cell.subtitleLabel.stringValue = dateStr;
        cell.badgeLabel.stringValue = [NSString stringWithFormat:@" %@ ", item.kindLabel];
        cell.badgeLabel.textColor = [NSColor systemYellowColor];
        cell.badgeLabel.layer.backgroundColor = [[NSColor systemYellowColor] colorWithAlphaComponent:0.15].CGColor;
        cell.primaryBtn.title = @"Khôi phục";
        cell.secondaryBtn.title = @"Gửi AirDrop";
    }

    cell.primaryBtn.tag = row;
    cell.primaryBtn.target = self;
    cell.primaryBtn.action = @selector(onPrimaryRowAction:);

    cell.secondaryBtn.tag = row;
    cell.secondaryBtn.target = self;
    cell.secondaryBtn.action = @selector(onSecondaryRowAction:);

    cell.thumbView.image = nil;
    NSString *expectedID = item.localIdentifier;
    [[PhotoLibraryService sharedService] requestThumbnailForItem:item
                                                      targetSize:CGSizeMake(96, 96)
                                                      completion:^(NSImage * _Nullable image) {
        if ([cell.itemID isEqualToString:expectedID] && image) {
            cell.thumbView.image = image;
        }
    }];

    return cell;
}

#pragma mark - AirDropCoordinatorDelegate

- (nullable NSWindow *)airDropAnchorWindow { return self.view.window; }
- (void)airDropDidStartExportingCount:(NSUInteger)count {
    self.summaryLabel.stringValue = [NSString stringWithFormat:@"Đang đóng gói %lu mục gửi AirDrop...", (unsigned long)count];
}
- (void)airDropDidOpenSheetForCount:(NSUInteger)count { (void)count; }
- (void)airDropDidFinishHandoffWithAssetIDs:(NSArray<NSString *> *)assetIDs {
    (void)assetIDs;
    [self reloadData];
}
- (void)airDropDidCancelOrFailWithError:(nullable NSError *)error {
    if (error && error.code != NSUserCancelledError) {
        self.summaryLabel.stringValue = [NSString stringWithFormat:@"AirDrop lỗi: %@", error.localizedDescription];
    } else {
        [self reloadData];
    }
}

@end
