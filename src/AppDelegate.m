#import "AppDelegate.h"
#import "PopoverViewController.h"
#import "MainWindowController.h"
#import "ScreenRecorderService.h"
#import "WindowWatcherService.h"
#import "SyncStore.h"

@interface AppDelegate () <PopoverViewControllerDelegate, MainWindowControllerDelegate>
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) NSPopover *popover;
@property (nonatomic, strong) PopoverViewController *popoverVC;
@property (nonatomic, strong, nullable) MainWindowController *mainWindowController;
@property (nonatomic, strong, nullable) id globalClickMonitor;
@property (nonatomic, assign) BOOL isAirDropActive;

@property (nonatomic, assign) NSUInteger lastPendingCount;
@property (nonatomic, assign) BOOL lastHasPendingConfirmation;
@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;

    [self setupMainMenuForShortcuts];

    self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    NSStatusBarButton *btn = self.statusItem.button;
    if (btn) {
        NSImage *img = [NSImage imageWithSystemSymbolName:@"photo.on.rectangle.angled"
                                 accessibilityDescription:@"SyncPhoto"];
        if (img) {
            img.template = YES;
            btn.image = img;
            btn.imagePosition = NSImageLeft;
        } else {
            btn.title = @"SyncPhoto";
        }
        btn.target = self;
        btn.action = @selector(onStatusBarClicked:);
        [btn sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];
    }

    self.popoverVC = [[PopoverViewController alloc] init];
    self.popoverVC.delegate = self;

    self.popover = [[NSPopover alloc] init];
    self.popover.contentSize = NSMakeSize(420, 560);
    self.popover.behavior = NSPopoverBehaviorApplicationDefined;
    self.popover.animates = YES;
    self.popover.contentViewController = self.popoverVC;

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self
           selector:@selector(onRecorderDidUpdate:)
               name:SyncPhotoRecorderDidUpdateNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(onRecorderDidFinish:)
               name:SyncPhotoRecorderDidFinishNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(onWindowSuggestionChanged:)
               name:SyncWindowWatcherDidChangeNotification
             object:nil];

    // Trigger loadView/viewDidLoad sớm để bắt đầu theo dõi Photos và cập nhật badge ngay khi mở app.
    (void)self.popoverVC.view;

    // Theo dõi nhẹ cửa sổ khớp preset để gợi ý quay nhanh trên Menu Bar
    [[WindowWatcherService sharedService] startWatching];
}

- (void)setupMainMenuForShortcuts {
    NSMenu *mainMenu = [[NSMenu alloc] init];
    NSMenuItem *appItem = [[NSMenuItem alloc] init];
    [mainMenu addItem:appItem];
    NSMenu *appMenu = [[NSMenu alloc] init];

    NSMenuItem *openMain = [[NSMenuItem alloc] initWithTitle:@"Mở cửa sổ chính SyncPhoto"
                                                      action:@selector(openMainWindow)
                                               keyEquivalent:@"1"];
    openMain.target = self;
    [appMenu addItem:openMain];

    NSMenuItem *settingsItem = [[NSMenuItem alloc] initWithTitle:@"Cài đặt..."
                                                          action:@selector(openMainSettings)
                                                   keyEquivalent:@","];
    settingsItem.target = self;
    [appMenu addItem:settingsItem];

    [appMenu addItem:[NSMenuItem separatorItem]];

    [appMenu addItem:[[NSMenuItem alloc] initWithTitle:@"Thoát SyncPhoto"
                                                action:@selector(terminate:)
                                         keyEquivalent:@"q"]];
    [appItem setSubmenu:appMenu];

    NSMenuItem *windowItem = [[NSMenuItem alloc] init];
    [mainMenu addItem:windowItem];
    NSMenu *windowMenu = [[NSMenu alloc] initWithTitle:@"Cửa sổ"];
    [windowMenu addItem:[[NSMenuItem alloc] initWithTitle:@"Đóng cửa sổ"
                                                   action:@selector(performClose:)
                                            keyEquivalent:@"w"]];
    [windowItem setSubmenu:windowMenu];

    [NSApp setMainMenu:mainMenu];
}

- (void)ensureMainWindowController {
    if (!self.mainWindowController) {
        self.mainWindowController = [[MainWindowController alloc] init];
        self.mainWindowController.delegate = self;
        [self.mainWindowController updatePendingBadge:self.lastPendingCount];
    }
}

- (void)openMainWindow {
    [self openMainWindowWithTab:SyncMainTabHome];
}

- (void)openMainSettings {
    [self openMainWindowWithTab:SyncMainTabSettings];
}

- (void)openMainWindowWithTab:(SyncMainTab)tab {
    if (self.popover.isShown) {
        [self closePopover];
    }
    [self ensureMainWindowController];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [self.mainWindowController showWindowWithTab:tab];
}

- (void)openMainWindowWithRecorderPreselectingWindowID:(CGWindowID)windowID {
    if (self.popover.isShown) {
        [self closePopover];
    }
    [self ensureMainWindowController];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [self.mainWindowController showWindowWithRecorderPreselectingWindowID:windowID];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    (void)sender; (void)flag;
    [self openMainWindow];
    return YES;
}

- (void)updateActivationPolicyIfNeeded {
    if (!self.mainWindowController.window.isVisible) {
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    }
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[WindowWatcherService sharedService] stopWatching];
    [[ScreenRecorderService sharedService] forceStopForTermination];
    [self stopGlobalClickMonitor];
}

- (void)onStatusBarClicked:(id)sender {
    (void)sender;
    NSEvent *event = [NSApp currentEvent];
    BOOL isRightClick = (event.type == NSEventTypeRightMouseUp) ||
                        ((event.modifierFlags & NSEventModifierFlagControl) != 0);
    if (isRightClick) {
        [self showStatusBarContextMenu];
        return;
    }
    [self togglePopover:sender];
}

- (void)showStatusBarContextMenu {
    if (self.popover.isShown) {
        [self closePopover];
    }

    NSMenu *menu = [[NSMenu alloc] init];
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    SyncSuggestedWindow *sug = [WindowWatcherService sharedService].currentSuggestion;

    if (!rec.isRecording && !rec.isStopping && sug) {
        NSString *name = sug.preset.name.length > 0 ? sug.preset.name : sug.appName;
        NSString *quickTitle = [NSString stringWithFormat:@"● Quay ngay (%@)", name];
        NSMenuItem *quickItem = [[NSMenuItem alloc] initWithTitle:quickTitle
                                                           action:@selector(onQuickRecordFromMenu:)
                                                    keyEquivalent:@""];
        quickItem.target = self;
        quickItem.tag = (NSInteger)sug.windowID;
        [menu addItem:quickItem];

        NSMenuItem *dismissItem = [[NSMenuItem alloc] initWithTitle:@"Bỏ qua gợi ý hiện tại"
                                                             action:@selector(onDismissSuggestionFromMenu)
                                                      keyEquivalent:@""];
        dismissItem.target = self;
        [menu addItem:dismissItem];

        [menu addItem:[NSMenuItem separatorItem]];
    }

    NSMenuItem *openMainItem = [[NSMenuItem alloc] initWithTitle:@"Mở cửa sổ chính SyncPhoto"
                                                          action:@selector(openMainWindow)
                                                   keyEquivalent:@"1"];
    openMainItem.target = self;
    [menu addItem:openMainItem];

    NSMenuItem *openListItem = [[NSMenuItem alloc] initWithTitle:@"Mở Popover nhanh"
                                                          action:@selector(showPopover)
                                                   keyEquivalent:@""];
    openListItem.target = self;
    [menu addItem:openListItem];

    NSMenuItem *openRecItem = [[NSMenuItem alloc] initWithTitle:@"Mở tab Quay màn hình"
                                                         action:@selector(popoverDidRequestOpenRecorderWindow)
                                                  keyEquivalent:@""];
    openRecItem.target = self;
    [menu addItem:openRecItem];

    if (rec.isRecording && !rec.isStopping) {
        NSInteger sec = (NSInteger)rec.elapsedSeconds;
        NSString *stopTitle = [NSString stringWithFormat:@"■ Dừng quay (%02ld:%02ld)",
                               (long)(sec / 60), (long)(sec % 60)];
        NSMenuItem *stopItem = [[NSMenuItem alloc] initWithTitle:stopTitle
                                                          action:@selector(onStopRecordingFromMenu)
                                                   keyEquivalent:@""];
        stopItem.target = self;
        [menu addItem:stopItem];
    }

    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *openDirItem = [[NSMenuItem alloc] initWithTitle:@"Mở thư mục Recordings"
                                                         action:@selector(onOpenRecordingsDirFromMenu)
                                                  keyEquivalent:@""];
    openDirItem.target = self;
    [menu addItem:openDirItem];

    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"Thoát SyncPhoto"
                                                      action:@selector(terminate:)
                                               keyEquivalent:@"q"];
    quitItem.target = NSApp;
    [menu addItem:quitItem];

    NSStatusBarButton *btn = self.statusItem.button;
    if (btn) {
        [menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(0, btn.bounds.size.height + 4) inView:btn];
    }
}

- (void)onQuickRecordFromMenu:(NSMenuItem *)sender {
    CGWindowID winID = (CGWindowID)sender.tag;
    [self startQuickRecordingWindowID:winID];
}

- (void)onDismissSuggestionFromMenu {
    [[WindowWatcherService sharedService] dismissCurrentSuggestion];
    [self refreshStatusBarTitle];
}

- (void)onStopRecordingFromMenu {
    [[ScreenRecorderService sharedService] stopRecording];
}

- (void)onOpenRecordingsDirFromMenu {
    [[NSWorkspace sharedWorkspace] openURL:[[SyncStore sharedStore] recordingsDirectoryURL]];
}

- (void)startQuickRecordingWindowID:(CGWindowID)windowID {
    if (self.popover.isShown) {
        [self closePopover];
    }
    __weak typeof(self) weakSelf = self;
    [[ScreenRecorderService sharedService] startRecordingWindowID:windowID completion:^(NSError * _Nullable error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        if (error) {
            [strongSelf openMainWindowWithRecorderPreselectingWindowID:windowID];
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = @"Không thể bắt đầu quay nhanh";
            alert.informativeText = error.localizedDescription ?: @"Vui lòng kiểm tra quyền quay màn hình và thử lại.";
            [alert addButtonWithTitle:@"Đã hiểu"];
            [alert runModal];
        }
    }];
}

- (void)togglePopover:(id)sender {
    (void)sender;
    if (self.popover.isShown) {
        [self closePopover];
    } else {
        [self showPopover];
    }
}

- (void)showPopover {
    NSStatusBarButton *btn = self.statusItem.button;
    if (!btn) return;
    [self.popoverVC reloadDataAndNotify];
    [self.popover showRelativeToRect:btn.bounds ofView:btn preferredEdge:NSRectEdgeMinY];
    [NSApp activateIgnoringOtherApps:YES];
    [self startGlobalClickMonitor];
}

- (void)closePopover {
    [self.popover performClose:nil];
    [self stopGlobalClickMonitor];
}

- (void)startGlobalClickMonitor {
    if (self.globalClickMonitor) return;
    __weak typeof(self) weakSelf = self;
    NSEventMask mask = NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown;
    self.globalClickMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:mask handler:^(NSEvent * _Nonnull event) {
        (void)event;
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || strongSelf.isAirDropActive) return;
        if (strongSelf.popover.isShown) {
            [strongSelf closePopover];
        }
    }];
}

- (void)stopGlobalClickMonitor {
    if (self.globalClickMonitor) {
        [NSEvent removeMonitor:self.globalClickMonitor];
        self.globalClickMonitor = nil;
    }
}

- (void)refreshStatusBarTitle {
    NSStatusBarButton *btn = self.statusItem.button;
    if (!btn) return;

    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    if (rec.isStopping) {
        btn.title = @" Đang lưu...";
        return;
    }
    if (rec.isRecording) {
        NSInteger sec = (NSInteger)rec.elapsedSeconds;
        btn.title = [NSString stringWithFormat:@" ● %02ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
        return;
    }

    SyncSuggestedWindow *sug = [WindowWatcherService sharedService].currentSuggestion;
    if (sug) {
        NSString *name = sug.preset.name.length > 0 ? sug.preset.name : sug.appName;
        if (name.length > 18) {
            name = [[name substringToIndex:17] stringByAppendingString:@"…"];
        }
        btn.title = [NSString stringWithFormat:@" ● Quay %@?", name];
        return;
    }

    if (self.lastHasPendingConfirmation) {
        btn.title = self.lastPendingCount > 0
            ? [NSString stringWithFormat:@" %lu?", (unsigned long)self.lastPendingCount]
            : @" ?";
    } else if (self.lastPendingCount > 0) {
        btn.title = [NSString stringWithFormat:@" %lu", (unsigned long)self.lastPendingCount];
    } else {
        btn.title = btn.image ? @"" : @"SyncPhoto";
    }
}

#pragma mark - Recorder & Watcher Notifications

- (void)onWindowSuggestionChanged:(NSNotification *)note {
    (void)note;
    [self refreshStatusBarTitle];
}

- (void)onRecorderDidUpdate:(NSNotification *)note {
    (void)note;
    [self refreshStatusBarTitle];
}

- (void)onRecorderDidFinish:(NSNotification *)note {
    [self refreshStatusBarTitle];
    [self.popoverVC reloadDataAndNotify];
    NSURL *fileURL = note.userInfo[@"fileURL"];
    if (fileURL && !self.popover.isShown) {
        [self showPopover];
    }
}

#pragma mark - PopoverViewControllerDelegate

- (void)popoverDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation {
    self.lastPendingCount = pendingCount;
    self.lastHasPendingConfirmation = hasPendingConfirmation;
    [self.mainWindowController updatePendingBadge:pendingCount];
    [self refreshStatusBarTitle];
}

- (void)popoverDidRequestOpenMainWindow {
    [self openMainWindowWithTab:SyncMainTabHome];
}

- (void)popoverDidRequestOpenRecorderWindow {
    [self openMainWindowWithTab:SyncMainTabRecorder];
}

- (void)popoverDidRequestOpenRecorderWithWindowID:(CGWindowID)windowID {
    [self openMainWindowWithRecorderPreselectingWindowID:windowID];
}

- (void)popoverDidRequestQuickRecordWindowID:(CGWindowID)windowID {
    [self startQuickRecordingWindowID:windowID];
}

- (void)popoverWillOpenAirDropSheet {
    self.isAirDropActive = YES;
}

- (void)popoverDidFinishAirDropInteraction {
    self.isAirDropActive = NO;
    if (self.mainWindowController.window.isVisible) {
        [NSApp activateIgnoringOtherApps:YES];
        return;
    }
    if (!self.popover.isShown) {
        [self showPopover];
    } else {
        [NSApp activateIgnoringOtherApps:YES];
    }
}

- (void)popoverDidUpdateRecordingState:(BOOL)isRecording elapsed:(NSTimeInterval)elapsed {
    (void)isRecording; (void)elapsed;
    [self refreshStatusBarTitle];
}

#pragma mark - MainWindowControllerDelegate

- (void)mainWindowDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation {
    self.lastPendingCount = pendingCount;
    self.lastHasPendingConfirmation = hasPendingConfirmation;
    [self refreshStatusBarTitle];
}

- (void)mainWindowDidClose {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self updateActivationPolicyIfNeeded];
    });
}

@end
