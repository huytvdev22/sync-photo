#import <Cocoa/Cocoa.h>
#import <Photos/Photos.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface AppDelegate : NSObject <NSApplicationDelegate, NSSharingServiceDelegate>

@property (strong) NSWindow *window;
@property (strong) NSPopUpButton *assetPopup;
@property (strong) NSImageView *previewImageView;
@property (strong) NSTextField *infoLabel;
@property (strong) NSTextView *logTextView;
@property (strong) NSButton *testPairButton;
@property (strong) NSButton *testPvtButton;
@property (strong) NSButton *testLivePhotoObjButton;
@property (strong) NSButton *openTempButton;

@property (strong) NSArray<PHAsset *> *liveAssets;
@property (strong) NSURL *lastExportDir;
@property (strong) NSDateFormatter *dateFormatter;

@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    self.liveAssets = @[];
    self.dateFormatter = [[NSDateFormatter alloc] init];
    self.dateFormatter.dateFormat = @"yyyy-MM-dd HH:mm:ss";

    [self setupMenu];
    [self setupWindow];
    [self requestPhotosAccessAndLoad];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    (void)sender;
    return YES;
}

- (void)setupMenu {
    NSMenu *mainMenu = [[NSMenu alloc] init];
    NSMenuItem *appMenuItem = [[NSMenuItem alloc] init];
    [mainMenu addItem:appMenuItem];

    NSMenu *appMenu = [[NSMenu alloc] init];
    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"Quit"
                                                      action:@selector(terminate:)
                                               keyEquivalent:@"q"];
    [appMenu addItem:quitItem];
    [appMenuItem setSubmenu:appMenu];
    [NSApp setMainMenu:mainMenu];
}

- (void)setupWindow {
    NSRect frame = NSMakeRect(0, 0, 680, 560);
    self.window = [[NSWindow alloc] initWithContentRect:frame
                                              styleMask:(NSWindowStyleMaskTitled |
                                                         NSWindowStyleMaskClosable |
                                                         NSWindowStyleMaskMiniaturizable |
                                                         NSWindowStyleMaskResizable)
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    self.window.title = @"Live Photo AirDrop Spike Test";
    [self.window center];

    NSView *content = self.window.contentView;

    NSTextField *header = [NSTextField labelWithString:@"Chọn 1 tấm Live Photo trong Photos để test gửi AirDrop sang iPhone:"];
    header.font = [NSFont boldSystemFontOfSize:13];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:header];

    self.assetPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    self.assetPopup.target = self;
    self.assetPopup.action = @selector(onSelectAsset:);
    self.assetPopup.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:self.assetPopup];

    NSButton *reloadBtn = [NSButton buttonWithTitle:@"Tải lại" target:self action:@selector(requestPhotosAccessAndLoad)];
    reloadBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:reloadBtn];

    self.previewImageView = [[NSImageView alloc] initWithFrame:NSZeroRect];
    self.previewImageView.imageScaling = NSImageScaleProportionallyUpOrDown;
    self.previewImageView.wantsLayer = YES;
    self.previewImageView.layer.backgroundColor = [NSColor windowBackgroundColor].CGColor;
    self.previewImageView.layer.borderColor = [NSColor separatorColor].CGColor;
    self.previewImageView.layer.borderWidth = 1.0;
    self.previewImageView.layer.cornerRadius = 6.0;
    self.previewImageView.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:self.previewImageView];

    self.infoLabel = [NSTextField wrappingLabelWithString:@"Đang xin quyền truy cập Photos..."];
    self.infoLabel.font = [NSFont systemFontOfSize:12];
    self.infoLabel.selectable = YES;
    self.infoLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:self.infoLabel];

    self.testPairButton = [NSButton buttonWithTitle:@"Test 1: AirDrop cặp [HEIC + MOV]"
                                             target:self
                                             action:@selector(onTestPair:)];
    self.testPairButton.bezelStyle = NSBezelStyleRounded;
    self.testPairButton.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:self.testPairButton];

    self.testPvtButton = [NSButton buttonWithTitle:@"Test 2: AirDrop gói .pvt"
                                            target:self
                                            action:@selector(onTestPvt:)];
    self.testPvtButton.bezelStyle = NSBezelStyleRounded;
    self.testPvtButton.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:self.testPvtButton];

    self.testLivePhotoObjButton = [NSButton buttonWithTitle:@"Test 3: PHLivePhoto / NSItemProvider"
                                                     target:self
                                                     action:@selector(onTestLivePhotoObj:)];
    self.testLivePhotoObjButton.bezelStyle = NSBezelStyleRounded;
    self.testLivePhotoObjButton.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:self.testLivePhotoObjButton];

    self.openTempButton = [NSButton buttonWithTitle:@"Mở thư mục tạm"
                                             target:self
                                             action:@selector(onOpenTempDir:)];
    self.openTempButton.bezelStyle = NSBezelStyleRounded;
    self.openTempButton.enabled = NO;
    self.openTempButton.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:self.openTempButton];

    NSScrollView *scrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    scrollView.hasVerticalScroller = YES;
    scrollView.borderType = NSBezelBorder;
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;

    self.logTextView = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 640, 220)];
    self.logTextView.editable = NO;
    self.logTextView.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular];
    scrollView.documentView = self.logTextView;
    [content addSubview:scrollView];

    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:content.topAnchor constant:16],
        [header.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [header.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],

        [self.assetPopup.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:10],
        [self.assetPopup.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [self.assetPopup.trailingAnchor constraintEqualToAnchor:reloadBtn.leadingAnchor constant:-8],

        [reloadBtn.centerYAnchor constraintEqualToAnchor:self.assetPopup.centerYAnchor],
        [reloadBtn.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [reloadBtn.widthAnchor constraintEqualToConstant:80],

        [self.previewImageView.topAnchor constraintEqualToAnchor:self.assetPopup.bottomAnchor constant:12],
        [self.previewImageView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [self.previewImageView.widthAnchor constraintEqualToConstant:150],
        [self.previewImageView.heightAnchor constraintEqualToConstant:150],

        [self.infoLabel.topAnchor constraintEqualToAnchor:self.previewImageView.topAnchor],
        [self.infoLabel.leadingAnchor constraintEqualToAnchor:self.previewImageView.trailingAnchor constant:14],
        [self.infoLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],

        [self.testPairButton.topAnchor constraintEqualToAnchor:self.previewImageView.bottomAnchor constant:14],
        [self.testPairButton.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],

        [self.testPvtButton.centerYAnchor constraintEqualToAnchor:self.testPairButton.centerYAnchor],
        [self.testPvtButton.leadingAnchor constraintEqualToAnchor:self.testPairButton.trailingAnchor constant:8],

        [self.testLivePhotoObjButton.topAnchor constraintEqualToAnchor:self.testPairButton.bottomAnchor constant:8],
        [self.testLivePhotoObjButton.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],

        [self.openTempButton.centerYAnchor constraintEqualToAnchor:self.testLivePhotoObjButton.centerYAnchor],
        [self.openTempButton.leadingAnchor constraintEqualToAnchor:self.testLivePhotoObjButton.trailingAnchor constant:8],

        [scrollView.topAnchor constraintEqualToAnchor:self.testLivePhotoObjButton.bottomAnchor constant:12],
        [scrollView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [scrollView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [scrollView.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-16],
    ]];

    [self setTestButtonsEnabled:NO];
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)setTestButtonsEnabled:(BOOL)enabled {
    self.testPairButton.enabled = enabled;
    self.testPvtButton.enabled = enabled;
    self.testLivePhotoObjButton.enabled = enabled;
}

- (void)appendLog:(NSString *)line {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *ts = [self.dateFormatter stringFromDate:[NSDate date]];
        NSString *msg = [NSString stringWithFormat:@"[%@] %@\n", ts, line];
        NSAttributedString *attr = [[NSAttributedString alloc] initWithString:msg
                                                                   attributes:@{
            NSFontAttributeName: [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular],
            NSForegroundColorAttributeName: [NSColor textColor]
        }];
        [self.logTextView.textStorage appendAttributedString:attr];
        [self.logTextView scrollRangeToVisible:NSMakeRange(self.logTextView.string.length, 0)];
    });
}

- (void)requestPhotosAccessAndLoad {
    [self appendLog:@"Đang kiểm tra quyền Photos (ReadWrite)..."];
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            switch (status) {
                case PHAuthorizationStatusAuthorized:
                case PHAuthorizationStatusLimited:
                    [self appendLog:[NSString stringWithFormat:@"Đã được cấp quyền Photos (status=%ld).", (long)status]];
                    [self loadRecentLivePhotos];
                    break;
                default:
                    [self appendLog:[NSString stringWithFormat:@"Chưa có quyền Photos (status=%ld). Vào System Settings > Privacy & Security > Photos để cấp quyền.", (long)status]];
                    self.infoLabel.stringValue = @"Chưa có quyền Photos. Hãy cấp quyền trong System Settings > Privacy & Security > Photos rồi bấm 'Tải lại'.";
                    [self setTestButtonsEnabled:NO];
                    break;
            }
        });
    }];
}

- (void)loadRecentLivePhotos {
    PHFetchOptions *options = [[PHFetchOptions alloc] init];
    options.predicate = [NSPredicate predicateWithFormat:@"(mediaSubtypes & %d) != 0", PHAssetMediaSubtypePhotoLive];
    options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    options.fetchLimit = 20;

    PHFetchResult<PHAsset *> *result = [PHAsset fetchAssetsWithMediaType:PHAssetMediaTypeImage options:options];
    NSMutableArray<PHAsset *> *items = [NSMutableArray arrayWithCapacity:result.count];
    [result enumerateObjectsUsingBlock:^(PHAsset * _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
        (void)idx; (void)stop;
        [items addObject:obj];
    }];

    self.liveAssets = items;
    [self.assetPopup removeAllItems];

    if (items.count == 0) {
        [self.assetPopup addItemWithTitle:@"(Không tìm thấy Live Photo nào)"];
        self.infoLabel.stringValue = @"Không tìm thấy tấm Live Photo nào trong thư viện Photos.";
        self.previewImageView.image = nil;
        [self setTestButtonsEnabled:NO];
        [self appendLog:@"Fetch hoàn tất: 0 Live Photos."];
        return;
    }

    for (NSUInteger i = 0; i < items.count; i++) {
        PHAsset *asset = items[i];
        NSString *dateStr = asset.creationDate ? [self.dateFormatter stringFromDate:asset.creationDate] : @"Unknown date";
        NSArray<PHAssetResource *> *res = [PHAssetResource assetResourcesForAsset:asset];
        NSString *mainName = res.firstObject.originalFilename ?: asset.localIdentifier;
        NSString *title = [NSString stringWithFormat:@"#%lu | %@ | %@", (unsigned long)(i + 1), dateStr, mainName];
        [self.assetPopup addItemWithTitle:title];
    }

    [self appendLog:[NSString stringWithFormat:@"Tìm thấy %lu Live Photo gần nhất.", (unsigned long)items.count]];
    [self setTestButtonsEnabled:YES];
    [self onSelectAsset:self.assetPopup];
}

- (PHAsset *)selectedAsset {
    NSInteger idx = self.assetPopup.indexOfSelectedItem;
    if (idx < 0 || (NSUInteger)idx >= self.liveAssets.count) return nil;
    return self.liveAssets[(NSUInteger)idx];
}

- (void)onSelectAsset:(id)sender {
    (void)sender;
    PHAsset *asset = [self selectedAsset];
    if (!asset) return;

    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    NSMutableString *desc = [NSMutableString string];
    [desc appendFormat:@"ID: %@\n", asset.localIdentifier];
    [desc appendFormat:@"Ngày chụp: %@\n", asset.creationDate ? [self.dateFormatter stringFromDate:asset.creationDate] : @"N/A"];
    [desc appendFormat:@"Kích thước: %lux%lu | Resources (%lu):\n",
        (unsigned long)asset.pixelWidth,
        (unsigned long)asset.pixelHeight,
        (unsigned long)resources.count];

    for (PHAssetResource *r in resources) {
        NSNumber *fileSize = nil;
        @try {
            fileSize = [r valueForKey:@"fileSize"];
        } @catch (__unused NSException *ex) {}
        [desc appendFormat:@" • type=%ld | %@ | %@\n",
            (long)r.type,
            r.originalFilename,
            fileSize ? [NSString stringWithFormat:@"%.2f MB", fileSize.doubleValue / (1024.0 * 1024.0)] : @"?"];
    }
    self.infoLabel.stringValue = desc;

    PHImageRequestOptions *imgOpts = [[PHImageRequestOptions alloc] init];
    imgOpts.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
    imgOpts.networkAccessAllowed = YES;
    [[PHImageManager defaultManager] requestImageForAsset:asset
                                               targetSize:CGSizeMake(300, 300)
                                              contentMode:PHImageContentModeAspectFit
                                                  options:imgOpts
                                            resultHandler:^(NSImage * _Nullable result, NSDictionary * _Nullable info) {
        (void)info;
        if (result) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self.previewImageView.image = result;
            });
        }
    }];
}

#pragma mark - Export Helpers

- (void)exportLivePhotoResourcesForAsset:(PHAsset *)asset
                              completion:(void(^)(NSURL * _Nullable dirURL,
                                                NSURL * _Nullable photoURL,
                                                NSURL * _Nullable videoURL,
                                                NSError * _Nullable error))completion {
    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    PHAssetResource *photoRes = nil;
    PHAssetResource *videoRes = nil;

    // Ưu tiên bản đã chỉnh sửa (fullSize*) nếu có, fallback về bản gốc.
    for (PHAssetResource *r in resources) {
        if (r.type == PHAssetResourceTypeFullSizePhoto) photoRes = r;
        if (r.type == PHAssetResourceTypeFullSizePairedVideo) videoRes = r;
    }
    if (!photoRes) {
        for (PHAssetResource *r in resources) {
            if (r.type == PHAssetResourceTypePhoto) { photoRes = r; break; }
        }
    }
    if (!videoRes) {
        for (PHAssetResource *r in resources) {
            if (r.type == PHAssetResourceTypePairedVideo) { videoRes = r; break; }
        }
    }

    if (!photoRes || !videoRes) {
        NSError *err = [NSError errorWithDomain:@"LivePhotoTest"
                                           code:1
                                       userInfo:@{NSLocalizedDescriptionKey: @"Không tìm thấy đủ cặp Photo + PairedVideo trong asset."}];
        completion(nil, nil, nil, err);
        return;
    }

    NSString *baseTemp = [NSTemporaryDirectory() stringByAppendingPathComponent:@"LivePhotoAirDropTest"];
    NSString *runDir = [baseTemp stringByAppendingPathComponent:[NSUUID UUID].UUIDString];
    NSURL *dirURL = [NSURL fileURLWithPath:runDir isDirectory:YES];

    NSError *dirErr = nil;
    [[NSFileManager defaultManager] createDirectoryAtURL:dirURL withIntermediateDirectories:YES attributes:nil error:&dirErr];
    if (dirErr) {
        completion(nil, nil, nil, dirErr);
        return;
    }

    self.lastExportDir = dirURL;
    dispatch_async(dispatch_get_main_queue(), ^{
        self.openTempButton.enabled = YES;
    });

    NSURL *photoURL = [dirURL URLByAppendingPathComponent:photoRes.originalFilename ?: @"photo.heic"];
    NSURL *videoURL = [dirURL URLByAppendingPathComponent:videoRes.originalFilename ?: @"video.mov"];

    PHAssetResourceRequestOptions *reqOpts = [[PHAssetResourceRequestOptions alloc] init];
    reqOpts.networkAccessAllowed = YES;

    dispatch_group_t group = dispatch_group_create();
    __block NSError *firstError = nil;

    dispatch_group_enter(group);
    [[PHAssetResourceManager defaultManager] writeDataForAssetResource:photoRes
                                                                toFile:photoURL
                                                               options:reqOpts
                                                     completionHandler:^(NSError * _Nullable error) {
        if (error && !firstError) firstError = error;
        dispatch_group_leave(group);
    }];

    dispatch_group_enter(group);
    [[PHAssetResourceManager defaultManager] writeDataForAssetResource:videoRes
                                                                toFile:videoURL
                                                               options:reqOpts
                                                     completionHandler:^(NSError * _Nullable error) {
        if (error && !firstError) firstError = error;
        dispatch_group_leave(group);
    }];

    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        if (firstError) {
            completion(dirURL, nil, nil, firstError);
        } else {
            completion(dirURL, photoURL, videoURL, nil);
        }
    });
}

- (void)performAirDropWithItems:(NSArray *)items label:(NSString *)label {
    NSSharingService *airDrop = [NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
    if (!airDrop) {
        [self appendLog:[NSString stringWithFormat:@"[%@] LỖI: Không lấy được NSSharingServiceNameSendViaAirDrop.", label]];
        return;
    }

    airDrop.delegate = self;
    BOOL canPerform = [airDrop canPerformWithItems:items];
    [self appendLog:[NSString stringWithFormat:@"[%@] canPerformWithItems = %@ (count=%lu)",
                     label, canPerform ? @"YES" : @"NO", (unsigned long)items.count]];

    if (!canPerform) {
        [self appendLog:[NSString stringWithFormat:@"[%@] AirDrop từ chối items này, vẫn thử log xong và dừng.", label]];
        return;
    }

    [self appendLog:[NSString stringWithFormat:@"[%@] Đang mở popup AirDrop...", label]];
    [airDrop performWithItems:items];
}

#pragma mark - Test Actions

- (void)onTestPair:(id)sender {
    (void)sender;
    PHAsset *asset = [self selectedAsset];
    if (!asset) return;

    [self appendLog:@"--- Bắt đầu Test 1: AirDrop cặp [HEIC + MOV] ---"];
    [self exportLivePhotoResourcesForAsset:asset completion:^(NSURL *dirURL, NSURL *photoURL, NSURL *videoURL, NSError *error) {
        if (error || !photoURL || !videoURL) {
            [self appendLog:[NSString stringWithFormat:@"Export lỗi: %@", error.localizedDescription ?: @"unknown"]];
            return;
        }
        [self appendLog:[NSString stringWithFormat:@"Đã xuất vào: %@", dirURL.path]];
        [self appendLog:[NSString stringWithFormat:@"  Ảnh: %@", photoURL.lastPathComponent]];
        [self appendLog:[NSString stringWithFormat:@"  Video: %@", videoURL.lastPathComponent]];
        [self performAirDropWithItems:@[photoURL, videoURL] label:@"Test 1"];
    }];
}

- (void)onTestPvt:(id)sender {
    (void)sender;
    PHAsset *asset = [self selectedAsset];
    if (!asset) return;

    [self appendLog:@"--- Bắt đầu Test 2: AirDrop gói .pvt ---"];
    [self exportLivePhotoResourcesForAsset:asset completion:^(NSURL *dirURL, NSURL *photoURL, NSURL *videoURL, NSError *error) {
        if (error || !photoURL || !videoURL) {
            [self appendLog:[NSString stringWithFormat:@"Export lỗi: %@", error.localizedDescription ?: @"unknown"]];
            return;
        }

        NSString *stem = [photoURL.lastPathComponent stringByDeletingPathExtension];
        NSURL *pvtURL = [dirURL URLByAppendingPathComponent:[NSString stringWithFormat:@"%@.pvt", stem] isDirectory:YES];

        NSError *fsErr = nil;
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtURL:pvtURL withIntermediateDirectories:YES attributes:nil error:&fsErr];
        if (fsErr) {
            [self appendLog:[NSString stringWithFormat:@"Tạo .pvt lỗi: %@", fsErr.localizedDescription]];
            return;
        }

        NSURL *dstPhoto = [pvtURL URLByAppendingPathComponent:photoURL.lastPathComponent];
        NSURL *dstVideo = [pvtURL URLByAppendingPathComponent:videoURL.lastPathComponent];
        [fm moveItemAtURL:photoURL toURL:dstPhoto error:&fsErr];
        if (!fsErr) [fm moveItemAtURL:videoURL toURL:dstVideo error:&fsErr];

        NSDictionary *metadata = @{@"PFVideoComplementMetadataVersionKey": @"1"};
        NSURL *metaURL = [pvtURL URLByAppendingPathComponent:@"metadata.plist"];
        [metadata writeToURL:metaURL error:&fsErr];

        if (fsErr) {
            [self appendLog:[NSString stringWithFormat:@"Đóng gói .pvt lỗi: %@", fsErr.localizedDescription]];
            return;
        }

        [self appendLog:[NSString stringWithFormat:@"Đã đóng gói .pvt: %@", pvtURL.path]];
        [self performAirDropWithItems:@[pvtURL] label:@"Test 2"];
    }];
}

- (void)onTestLivePhotoObj:(id)sender {
    (void)sender;
    PHAsset *asset = [self selectedAsset];
    if (!asset) return;

    [self appendLog:@"--- Bắt đầu Test 3: PHLivePhoto & NSItemProvider ---"];
    PHLivePhotoRequestOptions *opts = [[PHLivePhotoRequestOptions alloc] init];
    opts.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    opts.networkAccessAllowed = YES;

    [[PHImageManager defaultManager] requestLivePhotoForAsset:asset
                                                   targetSize:PHImageManagerMaximumSize
                                                  contentMode:PHImageContentModeDefault
                                                      options:opts
                                                resultHandler:^(PHLivePhoto * _Nullable livePhoto, NSDictionary * _Nullable info) {
        BOOL degraded = [info[PHLivePhotoInfoIsDegradedKey] boolValue];
        if (degraded || !livePhoto) {
            return;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            NSSharingService *airDrop = [NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
            BOOL canDirect = [airDrop canPerformWithItems:@[livePhoto]];
            [self appendLog:[NSString stringWithFormat:@"canPerformWithItems(@[PHLivePhoto]) = %@", canDirect ? @"YES" : @"NO"]];

            if (canDirect) {
                [self performAirDropWithItems:@[livePhoto] label:@"Test 3 (PHLivePhoto)"];
                return;
            }

            // Thử bọc URL vào NSItemProvider với UTTypeLivePhoto nếu PHLivePhoto không hỗ trợ trực tiếp
            [self exportLivePhotoResourcesForAsset:asset completion:^(NSURL *dirURL, NSURL *photoURL, NSURL *videoURL, NSError *error) {
                (void)dirURL; (void)videoURL;
                if (error || !photoURL) {
                    [self appendLog:[NSString stringWithFormat:@"Export lỗi: %@", error.localizedDescription ?: @"unknown"]];
                    return;
                }
                NSItemProvider *provider = [[NSItemProvider alloc] initWithContentsOfURL:photoURL];
                BOOL canProvider = [airDrop canPerformWithItems:@[provider]];
                [self appendLog:[NSString stringWithFormat:@"canPerformWithItems(@[NSItemProvider(photoURL)]) = %@", canProvider ? @"YES" : @"NO"]];
                if (canProvider) {
                    [self performAirDropWithItems:@[provider] label:@"Test 3 (NSItemProvider)"];
                }
            }];
        });
    }];
}

- (void)onOpenTempDir:(id)sender {
    (void)sender;
    if (self.lastExportDir) {
        [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[self.lastExportDir]];
    }
}

#pragma mark - NSSharingServiceDelegate

- (NSWindow *)sharingService:(NSSharingService *)sharingService
   sourceWindowForShareItems:(NSArray *)items
         sharingContentScope:(NSSharingContentScope *)sharingContentScope {
    (void)sharingService; (void)items;
    if (sharingContentScope) {
        *sharingContentScope = NSSharingContentScopeItem;
    }
    return self.window;
}

- (void)sharingService:(NSSharingService *)sharingService willShareItems:(NSArray *)items {
    (void)sharingService;
    [self appendLog:[NSString stringWithFormat:@"Delegate willShareItems (count=%lu)", (unsigned long)items.count]];
}

- (void)sharingService:(NSSharingService *)sharingService didShareItems:(NSArray *)items {
    (void)sharingService;
    [self appendLog:[NSString stringWithFormat:@"Delegate didShareItems (count=%lu) -> Hệ thống báo đã chuyển qua AirDrop.", (unsigned long)items.count]];
}

- (void)sharingService:(NSSharingService *)sharingService didFailToShareItems:(NSArray *)items error:(NSError *)error {
    (void)sharingService; (void)items;
    [self appendLog:[NSString stringWithFormat:@"Delegate didFailToShareItems: %@ (code=%ld)",
                     error.localizedDescription, (long)error.code]];
}

@end

int main(int argc, const char * argv[]) {
    (void)argc; (void)argv;
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        AppDelegate *delegate = [[AppDelegate alloc] init];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
