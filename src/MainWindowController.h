#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SyncMainTab) {
    SyncMainTabHome = 0,
    SyncMainTabRecorder = 1,
    SyncMainTabArchive = 2,
    SyncMainTabDiagnostics = 3,
    SyncMainTabSettings = 4,
    SyncMainTabAbout = 5,
};

@protocol MainWindowControllerDelegate <NSObject>
- (void)mainWindowDidUpdatePendingCount:(NSUInteger)pendingCount hasPendingConfirmation:(BOOL)hasPendingConfirmation;
- (void)mainWindowDidRequestPopOutMiniRecorder;
- (void)mainWindowDidClose;
@end

@interface MainWindowController : NSWindowController

@property (nonatomic, weak, nullable) id<MainWindowControllerDelegate> delegate;
@property (nonatomic, assign, readonly) SyncMainTab currentTab;

- (void)showWindowWithTab:(SyncMainTab)tab;
- (void)updatePendingBadge:(NSUInteger)count;
- (void)applyThemeFromStore;
- (void)reloadSyncData;

@end

NS_ASSUME_NONNULL_END
