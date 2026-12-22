#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SyncPillButtonStyle) {
    SyncPillButtonStylePrimary = 0,
    SyncPillButtonStyleSecondary = 1,
    SyncPillButtonStyleDanger = 2,
};

typedef NS_ENUM(NSInteger, SyncHeroArtworkStyle) {
    SyncHeroArtworkStyleSynced = 0,
    SyncHeroArtworkStyleWarning = 1,
    SyncHeroArtworkStyleRecording = 2,
};

/// Hệ màu & control tái sử dụng theo phong cách cửa sổ tối giản kiểu Cloudflare WARP.
@interface SyncTheme : NSObject

+ (BOOL)isDarkAppearanceForView:(nullable NSView *)view;
+ (NSColor *)windowBackgroundColor;
+ (NSColor *)sidebarBackgroundColor;
+ (NSColor *)cardBackgroundColor;
+ (NSColor *)elevatedBackgroundColor;
+ (NSColor *)borderColor;
+ (NSColor *)accentColor;
+ (NSColor *)accentHoverColor;
+ (NSColor *)accentPillBackgroundColor;
+ (NSColor *)dangerColor;
+ (NSColor *)primaryTextColor;
+ (NSColor *)secondaryTextColor;
+ (NSColor *)mutedTextColor;

+ (void)applyCardStyleToView:(NSView *)view cornerRadius:(CGFloat)radius;
+ (void)applyAppearanceToWindow:(NSWindow *)window;

@end

/// Nút bấm bo tròn hoàn toàn (pill button) giống CTA "Connect" trong ảnh mẫu.
@interface SyncPillButton : NSButton

@property (nonatomic, assign) SyncPillButtonStyle pillStyle;

+ (instancetype)buttonWithTitle:(NSString *)title
                          style:(SyncPillButtonStyle)style
                         target:(nullable id)target
                         action:(nullable SEL)action;

@end

/// Minh hoạ đám mây / ảnh trung tâm kèm các chấm màu tinh tế giống hero state ảnh mẫu.
@interface SyncHeroArtworkView : NSView

@property (nonatomic, assign) SyncHeroArtworkStyle artworkStyle;

@end

NS_ASSUME_NONNULL_END
