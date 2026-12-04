#import <Cocoa/Cocoa.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

@interface PendingMediaItem : NSObject
@property (nonatomic, strong) PHAsset *asset;
@property (nonatomic, copy) NSString *localIdentifier;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *kindLabel;
@property (nonatomic, strong, nullable) NSDate *creationDate;
@property (nonatomic, assign) BOOL isLivePhoto;
@property (nonatomic, assign) BOOL isVideo;
@property (nonatomic, assign) BOOL isSkipped;
@end

@interface PhotoLibraryService : NSObject

@property (nonatomic, copy, nullable) void (^onLibraryChanged)(void);

+ (instancetype)sharedService;

- (PHAuthorizationStatus)currentAuthorizationStatus;
- (void)requestAuthorizationWithCompletion:(void (^)(BOOL authorized, PHAuthorizationStatus status))completion;

- (NSArray<PendingMediaItem *> *)fetchPendingItems;

- (void)requestThumbnailForAsset:(PHAsset *)asset
                      targetSize:(CGSize)targetSize
                      completion:(void (^)(NSImage * _Nullable image))completion;

- (void)exportAssets:(NSArray<PHAsset *> *)assets
          completion:(void (^)(NSURL * _Nullable exportDirURL,
                               NSArray<NSURL *> * _Nullable shareURLs,
                               NSArray<NSString *> * _Nullable exportedAssetIDs,
                               NSError * _Nullable error))completion;

- (void)cleanupExportDirectory:(nullable NSURL *)dirURL;

@end

NS_ASSUME_NONNULL_END
