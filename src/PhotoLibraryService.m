#import "PhotoLibraryService.h"
#import "SyncStore.h"

@implementation PendingMediaItem
@end

@interface PhotoLibraryService () <PHPhotoLibraryChangeObserver>
@property (nonatomic, strong) PHCachingImageManager *imageManager;
@property (nonatomic, strong) NSCache<NSString *, NSImage *> *thumbnailCache;
@property (nonatomic, assign) BOOL isObserving;
@property (nonatomic, strong, nullable) dispatch_block_t pendingReloadBlock;
@end

@implementation PhotoLibraryService

+ (instancetype)sharedService {
    static PhotoLibraryService *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[PhotoLibraryService alloc] initPrivate];
    });
    return instance;
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _imageManager = [[PHCachingImageManager alloc] init];
        _thumbnailCache = [[NSCache alloc] init];
        _thumbnailCache.countLimit = 250;
    }
    return self;
}

- (void)dealloc {
    if (self.isObserving) {
        [[PHPhotoLibrary sharedPhotoLibrary] unregisterChangeObserver:self];
    }
}

- (PHAuthorizationStatus)currentAuthorizationStatus {
    return [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
}

- (void)requestAuthorizationWithCompletion:(void (^)(BOOL authorized, PHAuthorizationStatus status))completion {
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus status) {
        BOOL ok = (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited);
        if (ok && !self.isObserving) {
            [[PHPhotoLibrary sharedPhotoLibrary] registerChangeObserver:self];
            self.isObserving = YES;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok, status);
        });
    }];
}

- (void)photoLibraryDidChange:(PHChange *)changeInstance {
    (void)changeInstance;
    // Debounce 0.6s vì Live Photo thường ghi làm 2 pha (ảnh + video) vào Photos Library.
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.pendingReloadBlock) {
            dispatch_block_cancel(self.pendingReloadBlock);
        }
        __weak typeof(self) weakSelf = self;
        dispatch_block_t block = dispatch_block_create(0, ^{
            if (weakSelf.onLibraryChanged) {
                weakSelf.onLibraryChanged();
            }
        });
        self.pendingReloadBlock = block;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(),
                       block);
    });
}

- (NSArray<PendingMediaItem *> *)fetchPendingItems {
    PHAuthorizationStatus status = [self currentAuthorizationStatus];
    if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
        return @[];
    }

    SyncStore *store = [SyncStore sharedStore];
    PHFetchOptions *options = [[PHFetchOptions alloc] init];
    options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];

    NSMutableArray<NSPredicate *> *predicates = [NSMutableArray array];
    if (store.syncSinceDate) {
        [predicates addObject:[NSPredicate predicateWithFormat:@"creationDate >= %@", store.syncSinceDate]];
    } else {
        options.fetchLimit = 300;
    }
    if (store.includeVideos) {
        [predicates addObject:[NSPredicate predicateWithFormat:@"mediaType == %d OR mediaType == %d",
                               PHAssetMediaTypeImage, PHAssetMediaTypeVideo]];
    } else {
        [predicates addObject:[NSPredicate predicateWithFormat:@"mediaType == %d", PHAssetMediaTypeImage]];
    }
    if (store.excludeScreenshots) {
        [predicates addObject:[NSPredicate predicateWithFormat:@"(mediaSubtypes & %d) == 0", PHAssetMediaSubtypePhotoScreenshot]];
    }

    options.predicate = [NSCompoundPredicate andPredicateWithSubpredicates:predicates];
    PHFetchResult<PHAsset *> *result = [PHAsset fetchAssetsWithOptions:options];

    NSMutableArray<PendingMediaItem *> *items = [NSMutableArray array];
    [result enumerateObjectsUsingBlock:^(PHAsset * _Nonnull asset, NSUInteger idx, BOOL * _Nonnull stop) {
        (void)idx; (void)stop;
        if ([store isAssetSynced:asset.localIdentifier]) {
            return;
        }
        BOOL isSkipped = [store isAssetSkipped:asset.localIdentifier];
        if (isSkipped && !store.showSkippedAssets) {
            return;
        }

        PendingMediaItem *item = [[PendingMediaItem alloc] init];
        item.asset = asset;
        item.localIdentifier = asset.localIdentifier;
        item.creationDate = asset.creationDate;
        item.isLivePhoto = (asset.mediaType == PHAssetMediaTypeImage) &&
                           ((asset.mediaSubtypes & PHAssetMediaSubtypePhotoLive) != 0);
        item.isVideo = (asset.mediaType == PHAssetMediaTypeVideo);
        item.isSkipped = isSkipped;

        if (item.isLivePhoto) {
            item.kindLabel = @"LIVE";
        } else if (item.isVideo) {
            item.kindLabel = @"VIDEO";
        } else {
            item.kindLabel = @"ẢNH";
        }

        NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
        NSString *name = nil;
        for (PHAssetResource *r in resources) {
            if (r.type == PHAssetResourceTypePhoto || r.type == PHAssetResourceTypeVideo) {
                name = r.originalFilename;
                break;
            }
        }
        item.displayName = name.length > 0 ? name : (resources.firstObject.originalFilename ?: @"Untitled");
        [items addObject:item];
    }];

    return items;
}

- (void)requestThumbnailForAsset:(PHAsset *)asset
                      targetSize:(CGSize)targetSize
                      completion:(void (^)(NSImage * _Nullable image))completion {
    if (!asset || !completion) return;
    NSImage *cached = [self.thumbnailCache objectForKey:asset.localIdentifier];
    if (cached) {
        completion(cached);
        return;
    }

    PHImageRequestOptions *opts = [[PHImageRequestOptions alloc] init];
    opts.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    opts.resizeMode = PHImageRequestOptionsResizeModeFast;
    opts.networkAccessAllowed = YES;

    [self.imageManager requestImageForAsset:asset
                                 targetSize:targetSize
                                contentMode:PHImageContentModeAspectFill
                                    options:opts
                              resultHandler:^(NSImage * _Nullable result, NSDictionary * _Nullable info) {
        (void)info;
        if (result) {
            [self.thumbnailCache setObject:result forKey:asset.localIdentifier];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(result);
        });
    }];
}

#pragma mark - Export & .pvt Packaging

- (nullable PHAssetResource *)preferredResourceForAsset:(PHAsset *)asset
                                           primaryTypes:(NSArray<NSNumber *> *)types {
    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    for (NSNumber *t in types) {
        PHAssetResourceType targetType = (PHAssetResourceType)t.integerValue;
        for (PHAssetResource *r in resources) {
            if (r.type == targetType) {
                return r;
            }
        }
    }
    return nil;
}

- (NSURL *)uniqueFileURLInDirectory:(NSURL *)dirURL preferredName:(NSString *)preferredName {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *safeName = preferredName.length > 0 ? preferredName : @"media.dat";
    NSURL *candidate = [dirURL URLByAppendingPathComponent:safeName];
    if (![fm fileExistsAtPath:candidate.path]) {
        return candidate;
    }
    NSString *stem = [safeName stringByDeletingPathExtension];
    NSString *ext = [safeName pathExtension];
    for (NSUInteger i = 1; i < 1000; i++) {
        NSString *renamed = ext.length > 0
            ? [NSString stringWithFormat:@"%@_%lu.%@", stem, (unsigned long)i, ext]
            : [NSString stringWithFormat:@"%@_%lu", stem, (unsigned long)i];
        NSURL *alt = [dirURL URLByAppendingPathComponent:renamed];
        if (![fm fileExistsAtPath:alt.path]) {
            return alt;
        }
    }
    return [dirURL URLByAppendingPathComponent:[NSString stringWithFormat:@"%@_%@", [NSUUID UUID].UUIDString, safeName]];
}

- (void)writeResource:(PHAssetResource *)resource
                toURL:(NSURL *)dstURL
           completion:(void (^)(NSError * _Nullable error))completion {
    PHAssetResourceRequestOptions *opts = [[PHAssetResourceRequestOptions alloc] init];
    opts.networkAccessAllowed = YES;
    [[PHAssetResourceManager defaultManager] writeDataForAssetResource:resource
                                                                toFile:dstURL
                                                               options:opts
                                                     completionHandler:completion];
}

- (void)exportAssets:(NSArray<PHAsset *> *)assets
          completion:(void (^)(NSURL * _Nullable exportDirURL,
                               NSArray<NSURL *> * _Nullable shareURLs,
                               NSArray<NSString *> * _Nullable exportedAssetIDs,
                               NSError * _Nullable error))completion {
    if (assets.count == 0) {
        completion(nil, @[], @[], nil);
        return;
    }

    NSString *baseTemp = [NSTemporaryDirectory() stringByAppendingPathComponent:@"SyncPhotoExport"];
    NSURL *exportDirURL = [NSURL fileURLWithPath:[baseTemp stringByAppendingPathComponent:[NSUUID UUID].UUIDString]
                                     isDirectory:YES];
    NSError *dirErr = nil;
    [[NSFileManager defaultManager] createDirectoryAtURL:exportDirURL
                             withIntermediateDirectories:YES
                                              attributes:nil
                                                   error:&dirErr];
    if (dirErr) {
        completion(nil, nil, nil, dirErr);
        return;
    }

    NSMutableDictionary<NSNumber *, NSURL *> *urlByIndex = [NSMutableDictionary dictionaryWithCapacity:assets.count];
    NSMutableArray<NSString *> *exportedIDs = [NSMutableArray arrayWithCapacity:assets.count];

    dispatch_group_t group = dispatch_group_create();
    dispatch_queue_t lockQueue = dispatch_queue_create("com.huytv.syncphoto.exportlock", DISPATCH_QUEUE_SERIAL);
    __block NSError *firstError = nil;

    [assets enumerateObjectsUsingBlock:^(PHAsset * _Nonnull asset, NSUInteger idx, BOOL * _Nonnull stop) {
        (void)stop;
        BOOL isLive = (asset.mediaType == PHAssetMediaTypeImage) &&
                      ((asset.mediaSubtypes & PHAssetMediaSubtypePhotoLive) != 0);

        if (isLive) {
            PHAssetResource *photoRes = [self preferredResourceForAsset:asset
                                                           primaryTypes:@[@(PHAssetResourceTypeFullSizePhoto),
                                                                          @(PHAssetResourceTypePhoto)]];
            PHAssetResource *videoRes = [self preferredResourceForAsset:asset
                                                           primaryTypes:@[@(PHAssetResourceTypeFullSizePairedVideo),
                                                                          @(PHAssetResourceTypePairedVideo)]];
            if (photoRes && videoRes) {
                NSString *rawStem = [(photoRes.originalFilename ?: @"LivePhoto") stringByDeletingPathExtension];
                NSURL *pvtURL = [self uniqueFileURLInDirectory:exportDirURL
                                                 preferredName:[NSString stringWithFormat:@"%@.pvt", rawStem]];
                NSError *mkErr = nil;
                [[NSFileManager defaultManager] createDirectoryAtURL:pvtURL
                                         withIntermediateDirectories:YES
                                                          attributes:nil
                                                               error:&mkErr];
                if (mkErr) {
                    dispatch_sync(lockQueue, ^{
                        if (!firstError) firstError = mkErr;
                    });
                    return;
                }

                NSDictionary *meta = @{@"PFVideoComplementMetadataVersionKey": @"1"};
                [meta writeToURL:[pvtURL URLByAppendingPathComponent:@"metadata.plist"] error:nil];

                NSURL *photoDst = [pvtURL URLByAppendingPathComponent:(photoRes.originalFilename ?: @"photo.heic")];
                NSURL *videoDst = [pvtURL URLByAppendingPathComponent:(videoRes.originalFilename ?: @"video.mov")];

                dispatch_group_enter(group);
                __block NSError *pairErr = nil;
                dispatch_group_t innerGroup = dispatch_group_create();

                dispatch_group_enter(innerGroup);
                [self writeResource:photoRes toURL:photoDst completion:^(NSError * _Nullable err) {
                    if (err && !pairErr) pairErr = err;
                    dispatch_group_leave(innerGroup);
                }];

                dispatch_group_enter(innerGroup);
                [self writeResource:videoRes toURL:videoDst completion:^(NSError * _Nullable err) {
                    if (err && !pairErr) pairErr = err;
                    dispatch_group_leave(innerGroup);
                }];

                dispatch_group_notify(innerGroup, lockQueue, ^{
                    if (pairErr) {
                        if (!firstError) firstError = pairErr;
                    } else {
                        urlByIndex[@(idx)] = pvtURL;
                        [exportedIDs addObject:asset.localIdentifier];
                    }
                    dispatch_group_leave(group);
                });
                return;
            }
        }

        // Ảnh tĩnh thường hoặc Video thường (hoặc Live Photo thiếu pairedVideo fallback sang ảnh)
        NSArray<NSNumber *> *types = (asset.mediaType == PHAssetMediaTypeVideo)
            ? @[@(PHAssetResourceTypeFullSizeVideo), @(PHAssetResourceTypeVideo)]
            : @[@(PHAssetResourceTypeFullSizePhoto), @(PHAssetResourceTypePhoto)];
        PHAssetResource *res = [self preferredResourceForAsset:asset primaryTypes:types];
        if (!res) {
            res = [PHAssetResource assetResourcesForAsset:asset].firstObject;
        }
        if (!res) {
            dispatch_sync(lockQueue, ^{
                if (!firstError) {
                    firstError = [NSError errorWithDomain:@"SyncPhoto"
                                                     code:404
                                                 userInfo:@{NSLocalizedDescriptionKey: @"Không tìm thấy resource cho ảnh/video."}];
                }
            });
            return;
        }

        __block NSURL *dstURL = nil;
        dispatch_sync(lockQueue, ^{
            dstURL = [self uniqueFileURLInDirectory:exportDirURL preferredName:(res.originalFilename ?: @"media.dat")];
        });

        dispatch_group_enter(group);
        [self writeResource:res toURL:dstURL completion:^(NSError * _Nullable err) {
            dispatch_sync(lockQueue, ^{
                if (err) {
                    if (!firstError) firstError = err;
                } else {
                    urlByIndex[@(idx)] = dstURL;
                    [exportedIDs addObject:asset.localIdentifier];
                }
            });
            dispatch_group_leave(group);
        }];
    }];

    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        if (firstError) {
            [self cleanupExportDirectory:exportDirURL];
            completion(nil, nil, nil, firstError);
            return;
        }
        NSMutableArray<NSURL *> *validURLs = [NSMutableArray arrayWithCapacity:assets.count];
        for (NSUInteger i = 0; i < assets.count; i++) {
            NSURL *u = urlByIndex[@(i)];
            if (u) {
                [validURLs addObject:u];
            }
        }
        completion(exportDirURL, validURLs, exportedIDs, nil);
    });
}

- (void)cleanupExportDirectory:(nullable NSURL *)dirURL {
    if (!dirURL) return;
    [[NSFileManager defaultManager] removeItemAtURL:dirURL error:nil];
}

@end
