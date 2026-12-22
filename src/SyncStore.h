#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const SyncStoreDidChangeNotification;

/// Lưu trữ bền vững trạng thái đồng bộ và cấu hình quay màn hình của SyncPhoto.
@interface SyncStore : NSObject

@property (nonatomic, strong, nullable) NSDate *syncSinceDate;
@property (nonatomic, assign) BOOL excludeScreenshots;
@property (nonatomic, assign) BOOL includeVideos;
@property (nonatomic, assign) BOOL showSkippedAssets;
/// 0 = Tối chuẩn WARP (mặc định), 1 = Theo giao diện hệ thống macOS
@property (nonatomic, assign) NSInteger appThemeMode;

// Cấu hình quay cửa sổ & ghi âm 2 chiều
@property (nonatomic, assign) BOOL recEnableMic;
@property (nonatomic, assign) BOOL recAutoDucking;
@property (nonatomic, assign) BOOL recResolution1080p;
@property (nonatomic, assign) NSInteger recFrameMode;
@property (nonatomic, assign) float recSysVolume;
@property (nonatomic, assign) float recMicVolume;
@property (nonatomic, copy, nullable) NSString *recPreferredMicID;

@property (nonatomic, copy, readonly) NSSet<NSString *> *syncedAssetIDs;
@property (nonatomic, copy, readonly) NSSet<NSString *> *skippedAssetIDs;
@property (nonatomic, copy) NSArray<NSString *> *pendingConfirmationAssetIDs;

+ (instancetype)sharedStore;
+ (BOOL)isRecordingItemID:(NSString *)itemID;
+ (NSString *)recordingItemIDForFilename:(NSString *)filename;

- (NSURL *)appSupportDirectoryURL;
- (NSURL *)stateFileURL;
- (NSURL *)recordingsDirectoryURL;
- (nullable NSURL *)recordingFileURLForItemID:(NSString *)itemID;
- (void)deleteRecordingFilesForItemIDs:(NSArray<NSString *> *)itemIDs;

- (BOOL)isAssetSynced:(NSString *)localIdentifier;
- (BOOL)isAssetSkipped:(NSString *)localIdentifier;
- (void)markAssetsAsSynced:(NSArray<NSString *> *)localIdentifiers;
- (void)markAssetsAsSkipped:(NSArray<NSString *> *)localIdentifiers;
- (void)restoreSkippedAssets:(NSArray<NSString *> *)localIdentifiers;
- (void)resetSyncSinceDate:(nullable NSDate *)date clearPending:(BOOL)clearPending;
- (void)save;

@end

NS_ASSUME_NONNULL_END
