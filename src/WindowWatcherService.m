#import "WindowWatcherService.h"
#import "ScreenRecorderService.h"
#import <CoreGraphics/CoreGraphics.h>

NSNotificationName const SyncWindowWatcherDidChangeNotification = @"SyncWindowWatcherDidChangeNotification";

@implementation SyncSuggestedWindow

- (NSString *)signatureKey {
    return [NSString stringWithFormat:@"%@:%u", self.preset.presetID ?: @"", (unsigned int)self.windowID];
}

@end

@interface WindowWatcherService ()
@property (nonatomic, strong, nullable) SyncSuggestedWindow *currentSuggestion;
@property (nonatomic, strong, nullable) NSTimer *pollTimer;
@property (nonatomic, strong) NSMutableSet<NSString *> *dismissedKeys;
@end

@implementation WindowWatcherService

+ (instancetype)sharedService {
    static WindowWatcherService *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[WindowWatcherService alloc] initPrivate];
    });
    return instance;
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _dismissedKeys = [NSMutableSet set];
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(onExternalStateChange:) name:SyncStoreDidChangeNotification object:nil];
        [nc addObserver:self selector:@selector(onExternalStateChange:) name:SyncPhotoRecorderDidStartNotification object:nil];
        [nc addObserver:self selector:@selector(onExternalStateChange:) name:SyncPhotoRecorderDidFinishNotification object:nil];
    }
    return self;
}

- (void)dealloc {
    [self stopWatching];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)startWatching {
    if (self.pollTimer) return;
    self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:2.5
                                                      target:self
                                                    selector:@selector(onPollTimer:)
                                                    userInfo:nil
                                                     repeats:YES];
    self.pollTimer.tolerance = 0.6;
    [self scanOnce];
}

- (void)stopWatching {
    [self.pollTimer invalidate];
    self.pollTimer = nil;
}

- (void)refreshNow {
    [self scanOnce];
}

- (void)dismissCurrentSuggestion {
    SyncSuggestedWindow *cur = self.currentSuggestion;
    if (!cur) return;
    [self.dismissedKeys addObject:[cur signatureKey]];
    [self updateSuggestion:nil];
}

- (void)onExternalStateChange:(NSNotification *)note {
    (void)note;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self scanOnce];
        });
        return;
    }
    [self scanOnce];
}

- (void)onPollTimer:(NSTimer *)timer {
    (void)timer;
    [self scanOnce];
}

- (void)updateSuggestion:(nullable SyncSuggestedWindow *)next {
    NSString *oldKey = self.currentSuggestion ? [self.currentSuggestion signatureKey] : nil;
    NSString *newKey = next ? [next signatureKey] : nil;
    BOOL changed = NO;
    if ((oldKey == nil) != (newKey == nil)) {
        changed = YES;
    } else if (oldKey && newKey && ![oldKey isEqualToString:newKey]) {
        changed = YES;
    } else if (self.currentSuggestion && next) {
        if (![self.currentSuggestion.preset.name isEqualToString:next.preset.name] ||
            ![self.currentSuggestion.windowTitle isEqualToString:next.windowTitle]) {
            changed = YES;
        }
    }
    self.currentSuggestion = next;
    if (changed) {
        [[NSNotificationCenter defaultCenter] postNotificationName:SyncWindowWatcherDidChangeNotification object:self];
    }
}

- (BOOL)runningApp:(NSRunningApplication *)app matchesPreset:(SyncRecorderPreset *)preset {
    if (preset.bundleIdentifier.length > 0 && app.bundleIdentifier.length > 0) {
        if ([preset.bundleIdentifier caseInsensitiveCompare:app.bundleIdentifier] == NSOrderedSame) {
            return YES;
        }
        return NO;
    }
    if (preset.appName.length > 0 && app.localizedName.length > 0) {
        NSStringCompareOptions opts = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
        return ([app.localizedName rangeOfString:preset.appName options:opts].location != NSNotFound);
    }
    return NO;
}

- (void)scanOnce {
    ScreenRecorderService *rec = [ScreenRecorderService sharedService];
    if (rec.isRecording || rec.isStopping) {
        [self updateSuggestion:nil];
        return;
    }

    NSMutableArray<SyncRecorderPreset *> *enabledPresets = [NSMutableArray array];
    for (SyncRecorderPreset *p in [SyncStore sharedStore].recPresets) {
        if (p.autoSuggestEnabled) {
            [enabledPresets addObject:p];
        }
    }
    if (enabledPresets.count == 0) {
        [self updateSuggestion:nil];
        return;
    }

    // Tối ưu CPU: kiểm tra danh sách tiến trình trước, chỉ gọi CGWindowListCopyWindowInfo khi có app khớp đang chạy
    NSArray<NSRunningApplication *> *runningApps = [NSWorkspace sharedWorkspace].runningApplications;
    NSMutableDictionary<NSNumber *, NSRunningApplication *> *candidateAppsByPID = [NSMutableDictionary dictionary];
    pid_t selfPID = [NSProcessInfo processInfo].processIdentifier;

    for (NSRunningApplication *app in runningApps) {
        pid_t pid = app.processIdentifier;
        if (pid <= 0 || pid == selfPID) continue;
        for (SyncRecorderPreset *p in enabledPresets) {
            if ([self runningApp:app matchesPreset:p]) {
                candidateAppsByPID[@(pid)] = app;
                break;
            }
        }
    }

    if (candidateAppsByPID.count == 0) {
        [self.dismissedKeys removeAllObjects];
        [self updateSuggestion:nil];
        return;
    }

    CFArrayRef rawList = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements,
                                                    kCGNullWindowID);
    if (!rawList) {
        [self updateSuggestion:nil];
        return;
    }
    NSArray<NSDictionary *> *winList = CFBridgingRelease(rawList);

    NSMutableDictionary<NSNumber *, NSNumber *> *windowCountByPID = [NSMutableDictionary dictionary];
    NSMutableArray<NSDictionary *> *candidateWindows = [NSMutableArray array];
    NSMutableSet<NSString *> *activeWindowIDStrings = [NSMutableSet set];

    for (NSDictionary *info in winList) {
        NSNumber *layerNum = info[(id)kCGWindowLayer];
        if (![layerNum isKindOfClass:[NSNumber class]] || layerNum.integerValue != 0) continue;

        NSNumber *winIDNum = info[(id)kCGWindowNumber];
        if (![winIDNum isKindOfClass:[NSNumber class]]) continue;
        NSNumber *pidNum = info[(id)kCGWindowOwnerPID];
        if (![pidNum isKindOfClass:[NSNumber class]]) continue;

        NSRunningApplication *app = candidateAppsByPID[pidNum];
        if (!app) continue;

        NSDictionary *boundsDict = info[(id)kCGWindowBounds];
        CGRect bounds = CGRectZero;
        if (![boundsDict isKindOfClass:[NSDictionary class]] ||
            !CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)boundsDict, &bounds)) {
            continue;
        }
        if (bounds.size.width < 160.0 || bounds.size.height < 120.0) continue;

        NSNumber *prevCount = windowCountByPID[pidNum];
        windowCountByPID[pidNum] = @(prevCount.integerValue + 1);
        [candidateWindows addObject:info];
        [activeWindowIDStrings addObject:[NSString stringWithFormat:@":%u", (unsigned int)winIDNum.unsignedIntValue]];
    }

    // Dọn bớt dismissedKeys của các cửa sổ đã đóng
    if (self.dismissedKeys.count > 0) {
        NSMutableSet<NSString *> *stillAlive = [NSMutableSet set];
        for (NSString *key in self.dismissedKeys) {
            NSRange colon = [key rangeOfString:@":" options:NSBackwardsSearch];
            if (colon.location != NSNotFound) {
                NSString *suffix = [key substringFromIndex:colon.location];
                if ([activeWindowIDStrings containsObject:suffix]) {
                    [stillAlive addObject:key];
                }
            }
        }
        self.dismissedKeys = stillAlive;
    }

    SyncSuggestedWindow *bestMatch = nil;
    for (SyncRecorderPreset *p in enabledPresets) {
        SyncSuggestedWindow *matchForPreset = nil;
        for (NSDictionary *info in candidateWindows) {
            NSNumber *pidNum = info[(id)kCGWindowOwnerPID];
            NSRunningApplication *app = candidateAppsByPID[pidNum];
            if (!app) continue;
            if (![self runningApp:app matchesPreset:p]) continue;

            NSInteger winCount = windowCountByPID[pidNum].integerValue;
            if (p.requireMultipleWindows && winCount < 2) continue;

            NSString *ownerName = info[(id)kCGWindowOwnerName];
            NSString *appName = app.localizedName ?: (ownerName ?: @"App");
            NSString *title = [info[(id)kCGWindowName] isKindOfClass:[NSString class]] ? info[(id)kCGWindowName] : @"";

            if (![p matchesBundleID:app.bundleIdentifier appName:appName title:title]) {
                continue;
            }

            CGWindowID winID = (CGWindowID)((NSNumber *)info[(id)kCGWindowNumber]).unsignedIntValue;
            NSString *sigKey = [NSString stringWithFormat:@"%@:%u", p.presetID ?: @"", (unsigned int)winID];
            if ([self.dismissedKeys containsObject:sigKey]) {
                continue;
            }

            CGRect bounds = CGRectZero;
            NSDictionary *boundsDict = info[(id)kCGWindowBounds];
            if ([boundsDict isKindOfClass:[NSDictionary class]]) {
                CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)boundsDict, &bounds);
            }

            // Ưu tiên cửa sổ có tiêu đề khớp hoặc cửa sổ mới tạo hơn (windowID cao hơn — thường là cửa sổ cuộc gọi)
            if (!matchForPreset || winID > matchForPreset.windowID) {
                SyncSuggestedWindow *cand = [[SyncSuggestedWindow alloc] init];
                cand.windowID = winID;
                cand.ownerPID = app.processIdentifier;
                cand.bundleIdentifier = app.bundleIdentifier;
                cand.appName = appName;
                cand.windowTitle = title;
                cand.preset = p;
                cand.bounds = bounds;
                matchForPreset = cand;
            }
        }

        if (matchForPreset) {
            bestMatch = matchForPreset;
            break;
        }
    }

    [self updateSuggestion:bestMatch];
}

@end
