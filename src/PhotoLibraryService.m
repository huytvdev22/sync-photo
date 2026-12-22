#import "PhotoLibraryService.h"
#import "SyncStore.h"
#import <AVFoundation/AVFoundation.h>

NSNotificationName const PhotoLibraryDidChangeNotification = @"PhotoLibraryDidChangeNotification";

@implementation PendingMediaItem
@end

@interface PhotoLibraryService () <PHPhotoLibraryChangeObserver>
@property (nonatomic, strong) PHCachingImageManager *imageManager;
@property (nonatomic, strong) NSCache<NSString *, NSImage *> *thumbnailCache;
@property (nonatomic, strong) NSCache<NSString *, NSNumber *> *durationCache;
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
        _durationCache = [[NSCache alloc] init];
        _durationCache.countLimit = 250;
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
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.pendingReloadBlock) {
            dispatch_block_cancel(self.pendingReloadBlock);
        }
        __weak typeof(self) weakSelf = self;
        dispatch_block_t block = dispatch_block_create(0, ^{
            if (weakSelf.onLibraryChanged) {
                weakSelf.onLibraryChanged();
            }
            [[NSNotificationCenter defaultCenter] postNotificationName:PhotoLibraryDidChangeNotification object:weakSelf];
        });
        self.pendingReloadBlock = block;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(),
                       block);
    });
}

- (NSArray<PendingMediaItem *> *)fetchRecordingItems {
    SyncStore *store = [SyncStore sharedStore];
    NSURL *recDir = [store recordingsDirectoryURL];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSURL *> *files = [fm contentsOfDirectoryAtURL:recDir
                               includingPropertiesForKeys:@[NSURLCreationDateKey, NSURLFileSizeKey]
                                                  options:NSDirectoryEnumerationSkipsHiddenFiles
                                                    error:nil];
    if (files.count == 0) return @[];

    NSMutableArray<PendingMediaItem *> *recItems = [NSMutableArray array];
    for (NSURL *url in files) {
        if (![url.pathExtension.lowercaseString isEqualToString:@"mp4"]) continue;

        NSString *itemID = [SyncStore recordingItemIDForFilename:url.lastPathComponent];
        if ([store isAssetSynced:itemID]) continue;

        BOOL isSkipped = [store isAssetSkipped:itemID];
        if (isSkipped && !store.showSkippedAssets) continue;

        NSDate *created = nil;
        NSNumber *fileSize = nil;
        [url getResourceValue:&created forKey:NSURLCreationDateKey error:nil];
        [url getResourceValue:&fileSize forKey:NSURLFileSizeKey error:nil];

        NSNumber *cachedDur = [self.durationCache objectForKey:itemID];
        NSTimeInterval dur = cachedDur ? cachedDur.doubleValue : -1.0;

        PendingMediaItem *item = [[PendingMediaItem alloc] init];
        item.recordingFileURL = url;
        item.localIdentifier = itemID;
        item.displayName = url.lastPathComponent;
        item.kindLabel = @"REC";
        item.creationDate = created ?: [NSDate date];
        item.isRecordingItem = YES;
        item.isVideo = YES;
        item.isSkipped = isSkipped;
        item.isSynced = [store isAssetSynced:itemID];
        item.fileSizeBytes = fileSize ? fileSize.unsignedLongLongValue : 0;
        item.durationSeconds = dur;
        [recItems addObject:item];
    }

    [recItems sortUsingComparator:^NSComparisonResult(PendingMediaItem *a, PendingMediaItem *b) {
        return [b.creationDate compare:a.creationDate];
    }];
    return recItems;
}

- (NSArray<PendingMediaItem *> *)fetchAllRecordingItems {
    SyncStore *store = [SyncStore sharedStore];
    NSURL *recDir = [store recordingsDirectoryURL];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSURL *> *files = [fm contentsOfDirectoryAtURL:recDir
                               includingPropertiesForKeys:@[NSURLCreationDateKey, NSURLFileSizeKey]
                                                  options:NSDirectoryEnumerationSkipsHiddenFiles
                                                    error:nil];
    if (files.count == 0) return @[];

    NSMutableArray<PendingMediaItem *> *recItems = [NSMutableArray array];
    for (NSURL *url in files) {
        if (![url.pathExtension.lowercaseString isEqualToString:@"mp4"]) continue;

        NSString *itemID = [SyncStore recordingItemIDForFilename:url.lastPathComponent];
        NSDate *created = nil;
        NSNumber *fileSize = nil;
        [url getResourceValue:&created forKey:NSURLCreationDateKey error:nil];
        [url getResourceValue:&fileSize forKey:NSURLFileSizeKey error:nil];

        NSNumber *cachedDur = [self.durationCache objectForKey:itemID];
        NSTimeInterval dur = cachedDur ? cachedDur.doubleValue : -1.0;

        PendingMediaItem *item = [[PendingMediaItem alloc] init];
        item.recordingFileURL = url;
        item.localIdentifier = itemID;
        item.displayName = url.lastPathComponent;
        item.kindLabel = @"REC";
        item.creationDate = created ?: [NSDate date];
        item.isRecordingItem = YES;
        item.isVideo = YES;
        item.isSkipped = [store isAssetSkipped:itemID];
        item.isSynced = [store isAssetSynced:itemID];
        item.fileSizeBytes = fileSize ? fileSize.unsignedLongLongValue : 0;
        item.durationSeconds = dur;
        [recItems addObject:item];
    }

    [recItems sortUsingComparator:^NSComparisonResult(PendingMediaItem *a, PendingMediaItem *b) {
        return [b.creationDate compare:a.creationDate];
    }];
    return recItems;
}

- (NSArray<PendingMediaItem *> *)fetchSkippedItems {
    SyncStore *store = [SyncStore sharedStore];
    NSSet<NSString *> *skippedSet = store.skippedAssetIDs;
    if (skippedSet.count == 0) return @[];

    NSMutableArray<PendingMediaItem *> *items = [NSMutableArray array];
    NSMutableArray<NSString *> *photoIDs = [NSMutableArray array];

    for (NSString *itemID in skippedSet) {
        if ([SyncStore isRecordingItemID:itemID]) {
            NSURL *url = [store recordingFileURLForItemID:itemID];
            if (url && [[NSFileManager defaultManager] fileExistsAtPath:url.path]) {
                NSDate *created = nil;
                NSNumber *fileSize = nil;
                [url getResourceValue:&created forKey:NSURLCreationDateKey error:nil];
                [url getResourceValue:&fileSize forKey:NSURLFileSizeKey error:nil];
                NSNumber *cachedDur = [self.durationCache objectForKey:itemID];

                PendingMediaItem *item = [[PendingMediaItem alloc] init];
                item.recordingFileURL = url;
                item.localIdentifier = itemID;
                item.displayName = url.lastPathComponent;
                item.kindLabel = @"REC";
                item.creationDate = created ?: [NSDate date];
                item.isRecordingItem = YES;
                item.isVideo = YES;
                item.isSkipped = YES;
                item.fileSizeBytes = fileSize ? fileSize.unsignedLongLongValue : 0;
                item.durationSeconds = cachedDur ? cachedDur.doubleValue : -1.0;
                [items addObject:item];
            }
        } else {
            [photoIDs addObject:itemID];
        }
    }

    PHAuthorizationStatus status = [self currentAuthorizationStatus];
    if (photoIDs.count > 0 && (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited)) {
        PHFetchResult<PHAsset *> *result = [PHAsset fetchAssetsWithLocalIdentifiers:photoIDs options:nil];
        [result enumerateObjectsUsingBlock:^(PHAsset * _Nonnull asset, NSUInteger idx, BOOL * _Nonnull stop) {
            (void)idx; (void)stop;
            PendingMediaItem *item = [[PendingMediaItem alloc] init];
            item.asset = asset;
            item.localIdentifier = asset.localIdentifier;
            item.creationDate = asset.creationDate;
            item.isLivePhoto = (asset.mediaType == PHAssetMediaTypeImage) &&
                               ((asset.mediaSubtypes & PHAssetMediaSubtypePhotoLive) != 0);
            item.isVideo = (asset.mediaType == PHAssetMediaTypeVideo);
            item.isSkipped = YES;
            item.kindLabel = item.isLivePhoto ? @"LIVE" : (item.isVideo ? @"VIDEO" : @"ẢNH");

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
    }

    [items sortUsingComparator:^NSComparisonResult(PendingMediaItem *a, PendingMediaItem *b) {
        NSDate *da = a.creationDate ?: [NSDate distantPast];
        NSDate *db = b.creationDate ?: [NSDate distantPast];
        return [db compare:da];
    }];
    return items;
}

- (NSArray<PendingMediaItem *> *)fetchPendingItems {
    NSMutableArray<PendingMediaItem *> *items = [NSMutableArray array];

    // Luôn ưu tiên video vừa quay tạm lên đầu danh sách (không phụ thuộc quyền Photos)
    [items addObjectsFromArray:[self fetchRecordingItems]];

    PHAuthorizationStatus status = [self currentAuthorizationStatus];
    if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
        return items;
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

- (void)requestThumbnailForItem:(PendingMediaItem *)item
                     targetSize:(CGSize)targetSize
                     completion:(void (^)(NSImage * _Nullable image))completion {
    if (!item || !completion) return;
    NSString *bucket = (targetSize.width > 120.0 || targetSize.height > 120.0) ? @"L" : @"S";
    NSString *cacheKey = [NSString stringWithFormat:@"%@::%@", bucket, item.localIdentifier];
    NSImage *cached = [self.thumbnailCache objectForKey:cacheKey];
    if (cached) {
        completion(cached);
        return;
    }

    if (item.isRecordingItem && item.recordingFileURL) {
        NSURL *url = item.recordingFileURL;
        NSString *durKey = item.localIdentifier;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            AVURLAsset *avAsset = [AVURLAsset URLAssetWithURL:url options:nil];
            CMTime durTime = [avAsset duration];
            double dur = CMTimeGetSeconds(durTime);
            if (!isnan(dur) && dur >= 0) {
                [self.durationCache setObject:@(dur) forKey:durKey];
                item.durationSeconds = dur;
            }
            AVAssetImageGenerator *gen = [AVAssetImageGenerator assetImageGeneratorWithAsset:avAsset];
            gen.appliesPreferredTrackTransform = YES;
            gen.maximumSize = targetSize;
            CMTime reqTime = CMTimeMakeWithSeconds(MIN(0.5, MAX(0.0, dur > 0 ? dur * 0.2 : 0.0)), 600);
            NSError *err = nil;
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Wdeprecated-declarations"
            CGImageRef cgImg = [gen copyCGImageAtTime:reqTime actualTime:NULL error:&err];
            #pragma clang diagnostic pop
            NSImage *img = cgImg ? [[NSImage alloc] initWithCGImage:cgImg size:NSMakeSize(CGImageGetWidth(cgImg), CGImageGetHeight(cgImg))] : nil;
            if (cgImg) CGImageRelease(cgImg);
            if (img) {
                [self.thumbnailCache setObject:img forKey:cacheKey];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(img);
            });
        });
        return;
    }

    if (!item.asset) {
        completion(nil);
        return;
    }

    PHImageRequestOptions *opts = [[PHImageRequestOptions alloc] init];
    opts.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    opts.resizeMode = PHImageRequestOptionsResizeModeFast;
    opts.networkAccessAllowed = YES;

    [self.imageManager requestImageForAsset:item.asset
                                 targetSize:targetSize
                                contentMode:PHImageContentModeAspectFill
                                    options:opts
                              resultHandler:^(NSImage * _Nullable result, NSDictionary * _Nullable info) {
        (void)info;
        if (result) {
            [self.thumbnailCache setObject:result forKey:cacheKey];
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

- (void)exportPendingItems:(NSArray<PendingMediaItem *> *)items
                completion:(void (^)(NSURL * _Nullable exportDirURL,
                                     NSArray<NSURL *> * _Nullable shareURLs,
                                     NSArray<NSString *> * _Nullable exportedItemIDs,
                                     NSError * _Nullable error))completion {
    if (items.count == 0) {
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

    NSMutableDictionary<NSNumber *, NSURL *> *urlByIndex = [NSMutableDictionary dictionaryWithCapacity:items.count];
    NSMutableArray<NSString *> *exportedIDs = [NSMutableArray arrayWithCapacity:items.count];

    dispatch_group_t group = dispatch_group_create();
    dispatch_queue_t lockQueue = dispatch_queue_create("com.huytv.syncphoto.exportlock", DISPATCH_QUEUE_SERIAL);
    __block NSError *firstError = nil;

    [items enumerateObjectsUsingBlock:^(PendingMediaItem * _Nonnull item, NSUInteger idx, BOOL * _Nonnull stop) {
        (void)stop;

        // Recording MP4 file: truyền thẳng URL sẵn có, không copy tốn SSD
        if (item.isRecordingItem && item.recordingFileURL) {
            if ([[NSFileManager defaultManager] fileExistsAtPath:item.recordingFileURL.path]) {
                dispatch_sync(lockQueue, ^{
                    urlByIndex[@(idx)] = item.recordingFileURL;
                    [exportedIDs addObject:item.localIdentifier];
                });
            }
            return;
        }

        PHAsset *asset = item.asset;
        if (!asset) return;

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
                        [exportedIDs addObject:item.localIdentifier];
                    }
                    dispatch_group_leave(group);
                });
                return;
            }
        }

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
                    [exportedIDs addObject:item.localIdentifier];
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
        NSMutableArray<NSURL *> *validURLs = [NSMutableArray arrayWithCapacity:items.count];
        for (NSUInteger i = 0; i < items.count; i++) {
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
