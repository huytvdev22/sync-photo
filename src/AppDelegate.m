#import "AppDelegate.h"
#import "PopoverViewController.h"
#import "RecorderPreviewWindowController.h"

@interface AppDelegate () <PopoverViewControllerDelegate, RecorderPreviewWindowDelegate>
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) NSPopover *popover;
@property (nonatomic, strong) PopoverViewController *popoverVC;
@property (nonatomic, strong, nullable) RecorderPreviewWindowController *recorderWindowVC;
@property (nonatomic, strong, nullable) id globalClickMonitor;
@property (nonatomic, assign) BOOL isAirDropActive;

@property (nonatomic, assign) NSUInteger lastPendingCount;
@property (nonatomic, assign) BOOL lastHasPendingConfirmation;
@property (nonatomic, assign) BOOL isRecordingActive;
@property (nonatomic, assign) NSTimeInterval recordingElapsed;
@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;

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
        btn.action = @selector(togglePopover:);
    }

    self.popoverVC = [[PopoverViewController alloc] init];
    self.popoverVC.delegate = self;

    self.popover = [[NSPopover alloc] init];
    self.popover.contentSize = NSMakeSize(420, 540);
    self.popover.behavior = NSPopoverBehaviorApplicationDefined;
    self.popover.animates = YES;
    self.popover.contentViewController = self.popoverVC;

    // Trigger loadView/viewDidLoad sớm để bắt đầu theo dõi Photos và cập nhật badge ngay khi mở app.
    (void)self.popoverVC.view;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [self stopGlobalClickMonitor];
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

    if (self.isRecordingActive) {
        NSInteger sec = (NSInteger)self.recordingElapsed;
        btn.title = [NSString stringWithFormat:@" ● %02ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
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

#pragma mark - PopoverViewControllerDelegate

- (void)popoverDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation {
    self.lastPendingCount = pendingCount;
    self.lastHasPendingConfirmation = hasPendingConfirmation;
    [self refreshStatusBarTitle];
}

- (void)popoverWillOpenAirDropSheet {
    self.isAirDropActive = YES;
}

- (void)popoverDidFinishAirDropInteraction {
    self.isAirDropActive = NO;
    if (!self.popover.isShown) {
        [self showPopover];
    } else {
        [NSApp activateIgnoringOtherApps:YES];
    }
}

- (void)popoverDidRequestOpenRecorderWindow {
    [self closePopover];
    if (!self.recorderWindowVC) {
        self.recorderWindowVC = [[RecorderPreviewWindowController alloc] init];
        self.recorderWindowVC.delegate = self;
    }
    [self.recorderWindowVC showAndRefresh];
}

- (void)popoverDidUpdateRecordingState:(BOOL)isRecording elapsed:(NSTimeInterval)elapsed {
    self.isRecordingActive = isRecording;
    self.recordingElapsed = elapsed;
    [self refreshStatusBarTitle];
}

#pragma mark - RecorderPreviewWindowDelegate

- (void)recorderWindowDidStartRecording {
    [self.popoverVC updateRecordingBannerWithState:YES elapsed:0.0];
}

- (void)recorderWindowDidUpdateElapsed:(NSTimeInterval)elapsed {
    [self.popoverVC updateRecordingBannerWithState:YES elapsed:elapsed];
}

- (void)recorderWindowDidFinishWithFileURL:(nullable NSURL *)fileURL error:(nullable NSError *)error {
    (void)error;
    [self.popoverVC updateRecordingBannerWithState:NO elapsed:0.0];
    [self.popoverVC reloadDataAndNotify];
    if (fileURL) {
        [self showPopover];
    }
}

@end
