#import <Cocoa/Cocoa.h>
#import "SyncStore.h"

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const SyncWindowWatcherDidChangeNotification;

@interface SyncSuggestedWindow : NSObject

@property (nonatomic, assign) CGWindowID windowID;
@property (nonatomic, assign) pid_t ownerPID;
@property (nonatomic, copy, nullable) NSString *bundleIdentifier;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic, copy) NSString *windowTitle;
@property (nonatomic, strong) SyncRecorderPreset *preset;
@property (nonatomic, assign) CGRect bounds;

- (NSString *)signatureKey;

@end

/// Theo dõi nhẹ bằng CGWindowListCopyWindowInfo để gợi ý quay nhanh trên Menu Bar.
/// Chỉ gọi API cửa sổ khi không đang quay và có ít nhất 1 app trong preset đang chạy.
@interface WindowWatcherService : NSObject

@property (nonatomic, strong, nullable, readonly) SyncSuggestedWindow *currentSuggestion;

+ (instancetype)sharedService;
- (void)startWatching;
- (void)stopWatching;
- (void)refreshNow;
- (void)dismissCurrentSuggestion;

@end

NS_ASSUME_NONNULL_END
