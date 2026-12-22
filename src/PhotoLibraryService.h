#import <Cocoa/Cocoa.h>
#import <Photos/Photos.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const PhotoLibraryDidChangeNotification;

@interface PendingMediaItem : NSObject
@property (nonatomic, strong, nullable) PHAsset *asset;
@property (nonatomic, strong, nullable) NSURL *recordingFileURL;
@property (nonatomic, copy) NSString *localIdentifier;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *kindLabel;
@property (nonatomic, strong, nullable) NSDate *creationDate;
@property (nonatomic, assign) BOOL isLivePhoto;
@property (nonatomic, assign) BOOL isVideo;
@property (nonatomic, assign) BOOL isRecordingItem;
@property (nonatomic, assign) BOOL isSkipped;
@property (nonatomic, assign) BOOL isSynced;
@property (nonatomic, assign) unsigned long long fileSizeBytes;
@property (nonatomic, assign) NSTimeInterval durationSeconds;
@end

@interface PhotoLibraryService : NSObject

@property (nonatomic, copy, nullable) void (^onLibraryChanged)(void);

+ (instancetype)sharedService;

- (PHAuthorizationStatus)currentAuthorizationStatus;
- (void)requestAuthorizationWithCompletion:(void (^)(BOOL authorized, PHAuthorizationStatus status))completion;

- (NSArray<PendingMediaItem *> *)fetchPendingItems;
- (NSArray<PendingMediaItem *> *)fetchSkippedItems;
- (NSArray<PendingMediaItem *> *)fetchAllRecordingItems;

- (void)requestThumbnailForItem:(PendingMediaItem *)item
                     targetSize:(CGSize)targetSize
                     completion:(void (^)(NSImage * _Nullable image))completion;

- (void)exportPendingItems:(NSArray<PendingMediaItem *> *)items
                completion:(void (^)(NSURL * _Nullable exportDirURL,
                                     NSArray<NSURL *> * _Nullable shareURLs,
                                     NSArray<NSString *> * _Nullable exportedItemIDs,
                                     NSError * _Nullable error))completion;

- (void)cleanupExportDirectory:(nullable NSURL *)dirURL;

@end

NS_ASSUME_NONNULL_END
