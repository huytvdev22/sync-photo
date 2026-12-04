#import "AppDelegate.h"
#import "PopoverViewController.h"

@interface AppDelegate () <PopoverViewControllerDelegate>
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) NSPopover *popover;
@property (nonatomic, strong) PopoverViewController *popoverVC;
@property (nonatomic, strong, nullable) id globalClickMonitor;
@property (nonatomic, assign) BOOL isAirDropActive;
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

#pragma mark - PopoverViewControllerDelegate

- (void)popoverDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation {
    NSStatusBarButton *btn = self.statusItem.button;
    if (!btn) return;

    if (hasPendingConfirmation) {
        btn.title = pendingCount > 0
            ? [NSString stringWithFormat:@" %lu?", (unsigned long)pendingCount]
            : @" ?";
    } else if (pendingCount > 0) {
        btn.title = [NSString stringWithFormat:@" %lu", (unsigned long)pendingCount];
    } else {
        btn.title = btn.image ? @"" : @"SyncPhoto";
    }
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

@end
