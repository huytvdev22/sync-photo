#import "AirDropCoordinator.h"
#import "PhotoLibraryService.h"
#import "SyncStore.h"
#import "SyncLogStore.h"

@interface AirDropCoordinator () <NSSharingServiceDelegate>
@property (nonatomic, assign, readwrite) BOOL isBusy;
@property (nonatomic, strong, nullable) NSURL *activeExportDirURL;
@property (nonatomic, copy) NSArray<NSString *> *activeAssetIDs;
@property (nonatomic, strong) NSMutableArray<NSURL *> *exportDirsToCleanup;
@end

@implementation AirDropCoordinator

- (instancetype)init {
    self = [super init];
    if (self) {
        _activeAssetIDs = @[];
        _exportDirsToCleanup = [NSMutableArray array];
    }
    return self;
}

- (void)sendPendingItemsViaAirDrop:(NSArray<PendingMediaItem *> *)items {
    if (self.isBusy || items.count == 0) return;

    self.isBusy = YES;
    [[SyncLogStore sharedStore] logCategory:@"AIRDROP" message:[NSString stringWithFormat:@"Bắt đầu đóng gói %lu mục gửi AirDrop.", (unsigned long)items.count]];
    [self.delegate airDropDidStartExportingCount:items.count];

    __weak typeof(self) weakSelf = self;
    [[PhotoLibraryService sharedService] exportPendingItems:items
                                                 completion:^(NSURL * _Nullable exportDirURL,
                                                              NSArray<NSURL *> * _Nullable shareURLs,
                                                              NSArray<NSString *> * _Nullable exportedAssetIDs,
                                                              NSError * _Nullable error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        if (error || shareURLs.count == 0) {
            strongSelf.isBusy = NO;
            [[PhotoLibraryService sharedService] cleanupExportDirectory:exportDirURL];
            [strongSelf.delegate airDropDidCancelOrFailWithError:error];
            return;
        }

        NSSharingService *airDrop = [NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
        if (!airDrop || ![airDrop canPerformWithItems:shareURLs]) {
            strongSelf.isBusy = NO;
            [[PhotoLibraryService sharedService] cleanupExportDirectory:exportDirURL];
            NSError *svcErr = [NSError errorWithDomain:@"SyncPhoto"
                                                  code:500
                                              userInfo:@{NSLocalizedDescriptionKey: @"Không thể mở dịch vụ AirDrop cho các tệp đã chọn."}];
            [strongSelf.delegate airDropDidCancelOrFailWithError:svcErr];
            return;
        }

        strongSelf.activeExportDirURL = exportDirURL;
        strongSelf.activeAssetIDs = exportedAssetIDs ?: @[];
        if (exportDirURL) {
            [strongSelf.exportDirsToCleanup addObject:exportDirURL];
        }

        airDrop.delegate = strongSelf;
        [strongSelf.delegate airDropDidOpenSheetForCount:shareURLs.count];
        [airDrop performWithItems:shareURLs];
    }];
}

- (void)scheduleDelayedCleanupForDir:(nullable NSURL *)dirURL {
    if (!dirURL) return;
    // Giữ file tạm thêm 120s để AirDrop daemon (sharingd) truyền xong sang iPhone trước khi xoá.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(120 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [[PhotoLibraryService sharedService] cleanupExportDirectory:dirURL];
        [self.exportDirsToCleanup removeObject:dirURL];
    });
}

- (void)cleanupAllTemporaryExports {
    for (NSURL *dirURL in [self.exportDirsToCleanup copy]) {
        [[PhotoLibraryService sharedService] cleanupExportDirectory:dirURL];
    }
    [self.exportDirsToCleanup removeAllObjects];

    NSString *baseTemp = [NSTemporaryDirectory() stringByAppendingPathComponent:@"SyncPhotoExport"];
    [[NSFileManager defaultManager] removeItemAtPath:baseTemp error:nil];
}

#pragma mark - NSSharingServiceDelegate

- (NSWindow *)sharingService:(NSSharingService *)sharingService
   sourceWindowForShareItems:(NSArray *)items
         sharingContentScope:(NSSharingContentScope *)sharingContentScope {
    (void)sharingService; (void)items;
    if (sharingContentScope) {
        *sharingContentScope = NSSharingContentScopeItem;
    }
    return [self.delegate airDropAnchorWindow];
}

- (void)sharingService:(NSSharingService *)sharingService willShareItems:(NSArray *)items {
    (void)sharingService; (void)items;
}

- (void)sharingService:(NSSharingService *)sharingService didShareItems:(NSArray *)items {
    (void)sharingService; (void)items;
    NSArray<NSString *> *sentIDs = [self.activeAssetIDs copy];
    NSURL *dirToClean = self.activeExportDirURL;

    self.activeExportDirURL = nil;
    self.activeAssetIDs = @[];
    self.isBusy = NO;

    SyncStore *store = [SyncStore sharedStore];
    store.pendingConfirmationAssetIDs = sentIDs;
    [store save];

    [self scheduleDelayedCleanupForDir:dirToClean];
    [[SyncLogStore sharedStore] logCategory:@"AIRDROP" message:[NSString stringWithFormat:@"Đã chuyển %lu mục sang AirDrop, chờ xác nhận.", (unsigned long)sentIDs.count]];
    [self.delegate airDropDidFinishHandoffWithAssetIDs:sentIDs];
}

- (void)sharingService:(NSSharingService *)sharingService didFailToShareItems:(NSArray *)items error:(NSError *)error {
    (void)sharingService; (void)items;
    NSURL *dirToClean = self.activeExportDirURL;

    self.activeExportDirURL = nil;
    self.activeAssetIDs = @[];
    self.isBusy = NO;

    [[PhotoLibraryService sharedService] cleanupExportDirectory:dirToClean];
    if (dirToClean) {
        [self.exportDirsToCleanup removeObject:dirToClean];
    }

    [[SyncLogStore sharedStore] logCategory:@"AIRDROP" message:(error ? [NSString stringWithFormat:@"Lỗi/huỷ AirDrop: %@", error.localizedDescription] : @"Đã huỷ gửi AirDrop.")];
    [self.delegate airDropDidCancelOrFailWithError:error];
}

@end
