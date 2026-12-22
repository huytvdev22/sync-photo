#import "SyncTheme.h"
#import "SyncStore.h"

@implementation SyncTheme

+ (BOOL)isDarkAppearanceForView:(nullable NSView *)view {
    if ([SyncStore sharedStore].appThemeMode == 0) {
        return YES;
    }
    NSAppearance *app = view.effectiveAppearance ?: [NSApp effectiveAppearance];
    NSAppearanceName best = [app bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
    return [best isEqualToString:NSAppearanceNameDarkAqua];
}

+ (NSColor *)dynamicDark:(NSColor *)darkColor light:(NSColor *)lightColor {
    return [NSColor colorWithName:nil dynamicProvider:^NSColor * _Nonnull(NSAppearance * _Nonnull appearance) {
        if ([SyncStore sharedStore].appThemeMode == 0) {
            return darkColor;
        }
        NSAppearanceName best = [appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
        return [best isEqualToString:NSAppearanceNameDarkAqua] ? darkColor : lightColor;
    }];
}

+ (NSColor *)windowBackgroundColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:0x11/255.0 green:0x11/255.0 blue:0x11/255.0 alpha:1.0]
                       light:[NSColor colorWithSRGBRed:0xF6/255.0 green:0xF6/255.0 blue:0xF7/255.0 alpha:1.0]];
}

+ (NSColor *)sidebarBackgroundColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:0x0B/255.0 green:0x0B/255.0 blue:0x0C/255.0 alpha:1.0]
                       light:[NSColor colorWithSRGBRed:0xEC/255.0 green:0xED/255.0 blue:0xF0/255.0 alpha:1.0]];
}

+ (NSColor *)cardBackgroundColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:0x18/255.0 green:0x18/255.0 blue:0x1A/255.0 alpha:1.0]
                       light:[NSColor whiteColor]];
}

+ (NSColor *)elevatedBackgroundColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:0x22/255.0 green:0x22/255.0 blue:0x25/255.0 alpha:1.0]
                       light:[NSColor colorWithSRGBRed:0xF0/255.0 green:0xF1/255.0 blue:0xF3/255.0 alpha:1.0]];
}

+ (NSColor *)borderColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:1.0 green:1.0 blue:1.0 alpha:0.09]
                       light:[NSColor colorWithSRGBRed:0.0 green:0.0 blue:0.0 alpha:0.09]];
}

+ (NSColor *)accentColor {
    return [NSColor colorWithSRGBRed:0xF6/255.0 green:0x82/255.0 blue:0x1F/255.0 alpha:1.0];
}

+ (NSColor *)accentHoverColor {
    return [NSColor colorWithSRGBRed:0xFF/255.0 green:0x95/255.0 blue:0x38/255.0 alpha:1.0];
}

+ (NSColor *)accentPillBackgroundColor {
    return [[self accentColor] colorWithAlphaComponent:0.16];
}

+ (NSColor *)dangerColor {
    return [NSColor colorWithSRGBRed:0xE5/255.0 green:0x48/255.0 blue:0x4D/255.0 alpha:1.0];
}

+ (NSColor *)primaryTextColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:0.96 green:0.96 blue:0.97 alpha:1.0]
                       light:[NSColor colorWithSRGBRed:0.09 green:0.09 blue:0.11 alpha:1.0]];
}

+ (NSColor *)secondaryTextColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:0.68 green:0.68 blue:0.71 alpha:1.0]
                       light:[NSColor colorWithSRGBRed:0.36 green:0.36 blue:0.40 alpha:1.0]];
}

+ (NSColor *)mutedTextColor {
    return [self dynamicDark:[NSColor colorWithSRGBRed:0.48 green:0.48 blue:0.52 alpha:1.0]
                       light:[NSColor colorWithSRGBRed:0.52 green:0.52 blue:0.56 alpha:1.0]];
}

+ (void)applyCardStyleToView:(NSView *)view cornerRadius:(CGFloat)radius {
    view.wantsLayer = YES;
    view.layer.cornerRadius = radius;
    view.layer.borderWidth = 1.0;
    view.layer.backgroundColor = [self cardBackgroundColor].CGColor;
    view.layer.borderColor = [self borderColor].CGColor;
}

+ (void)applyAppearanceToWindow:(NSWindow *)window {
    if (!window) return;
    if ([SyncStore sharedStore].appThemeMode == 0) {
        window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    } else {
        window.appearance = nil;
    }
}

@end

#pragma mark - SyncPillButton

@interface SyncPillButton ()
@property (nonatomic, assign) BOOL isHovering;
@property (nonatomic, strong, nullable) NSTrackingArea *trackingAreaRef;
@end

@implementation SyncPillButton

+ (instancetype)buttonWithTitle:(NSString *)title
                          style:(SyncPillButtonStyle)style
                         target:(nullable id)target
                         action:(nullable SEL)action {
    SyncPillButton *btn = [[SyncPillButton alloc] initWithFrame:NSMakeRect(0, 0, 140, 38)];
    btn.title = title;
    btn.pillStyle = style;
    btn.target = target;
    btn.action = action;
    btn.bordered = NO;
    btn.focusRingType = NSFocusRingTypeNone;
    btn.font = [NSFont systemFontOfSize:13.5 weight:NSFontWeightSemibold];
    btn.wantsLayer = YES;
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    return btn;
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.trackingAreaRef) {
        [self removeTrackingArea:self.trackingAreaRef];
    }
    self.trackingAreaRef = [[NSTrackingArea alloc] initWithRect:self.bounds
                                                        options:(NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect)
                                                          owner:self
                                                       userInfo:nil];
    [self addTrackingArea:self.trackingAreaRef];
}

- (void)mouseEntered:(NSEvent *)event {
    (void)event;
    self.isHovering = YES;
    [self setNeedsDisplay:YES];
}

- (void)mouseExited:(NSEvent *)event {
    (void)event;
    self.isHovering = NO;
    [self setNeedsDisplay:YES];
}

- (void)setEnabled:(BOOL)enabled {
    [super setEnabled:enabled];
    [self setNeedsDisplay:YES];
}

- (void)setPillStyle:(SyncPillButtonStyle)pillStyle {
    _pillStyle = pillStyle;
    [self setNeedsDisplay:YES];
}

- (void)setTitle:(NSString *)title {
    [super setTitle:title];
    [self invalidateIntrinsicContentSize];
    [self setNeedsDisplay:YES];
}

- (NSSize)intrinsicContentSize {
    NSFont *font = self.font ?: [NSFont systemFontOfSize:13.5 weight:NSFontWeightSemibold];
    NSSize textSize = [self.title sizeWithAttributes:@{NSFontAttributeName: font}];
    CGFloat w = MAX(108.0, ceil(textSize.width) + 42.0);
    return NSMakeSize(w, 38.0);
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect bounds = NSInsetRect(self.bounds, 0.5, 0.5);
    CGFloat radius = bounds.size.height / 2.0;
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:bounds xRadius:radius yRadius:radius];

    BOOL enabled = self.isEnabled;
    BOOL pressed = self.isHighlighted && enabled;

    NSColor *bg = nil;
    NSColor *fg = nil;
    NSColor *stroke = nil;

    if (self.pillStyle == SyncPillButtonStylePrimary) {
        bg = pressed
            ? [[SyncTheme accentColor] shadowWithLevel:0.12]
            : (self.isHovering && enabled ? [SyncTheme accentHoverColor] : [SyncTheme accentColor]);
        fg = [NSColor whiteColor];
    } else if (self.pillStyle == SyncPillButtonStyleDanger) {
        bg = pressed
            ? [[SyncTheme dangerColor] shadowWithLevel:0.15]
            : (self.isHovering && enabled ? [[SyncTheme dangerColor] highlightWithLevel:0.12] : [SyncTheme dangerColor]);
        fg = [NSColor whiteColor];
    } else {
        BOOL dark = [SyncTheme isDarkAppearanceForView:self];
        if (dark) {
            bg = pressed ? [NSColor colorWithWhite:0.20 alpha:1.0]
                         : (self.isHovering && enabled ? [NSColor colorWithWhite:0.17 alpha:1.0] : [NSColor colorWithWhite:0.13 alpha:1.0]);
            fg = [NSColor colorWithWhite:0.94 alpha:1.0];
            stroke = [NSColor colorWithWhite:1.0 alpha:0.14];
        } else {
            bg = pressed ? [NSColor colorWithWhite:0.86 alpha:1.0]
                         : (self.isHovering && enabled ? [NSColor colorWithWhite:0.91 alpha:1.0] : [NSColor whiteColor]);
            fg = [NSColor colorWithWhite:0.12 alpha:1.0];
            stroke = [NSColor colorWithWhite:0.0 alpha:0.14];
        }
    }

    if (!enabled) {
        bg = [bg colorWithAlphaComponent:0.35];
        fg = [fg colorWithAlphaComponent:0.60];
    }

    [bg setFill];
    [path fill];

    if (stroke) {
        [stroke setStroke];
        path.lineWidth = 1.0;
        [path stroke];
    }

    NSFont *font = self.font ?: [NSFont systemFontOfSize:13.5 weight:NSFontWeightSemibold];
    NSDictionary *attrs = @{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: fg,
    };
    NSSize textSize = [self.title sizeWithAttributes:attrs];
    NSRect textRect = NSMakeRect((self.bounds.size.width - textSize.width) / 2.0,
                                 (self.bounds.size.height - textSize.height) / 2.0 + 0.5,
                                 textSize.width,
                                 textSize.height);
    [self.title drawInRect:textRect withAttributes:attrs];
}

@end

#pragma mark - SyncHeroArtworkView

@implementation SyncHeroArtworkView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.wantsLayer = YES;
        self.translatesAutoresizingMaskIntoConstraints = NO;
    }
    return self;
}

- (void)setArtworkStyle:(SyncHeroArtworkStyle)artworkStyle {
    _artworkStyle = artworkStyle;
    [self setNeedsDisplay:YES];
}

- (NSSize)intrinsicContentSize {
    return NSMakeSize(220, 148);
}

- (void)drawDotAtX:(CGFloat)x y:(CGFloat)y radius:(CGFloat)r color:(NSColor *)color {
    NSBezierPath *dot = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x - r, y - r, r * 2, r * 2)];
    [color setFill];
    [dot fill];
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat cx = w / 2.0;
    CGFloat cy = h / 2.0;

    NSColor *accent = (self.artworkStyle == SyncHeroArtworkStyleWarning)
        ? [SyncTheme accentColor]
        : (self.artworkStyle == SyncHeroArtworkStyleRecording
           ? [SyncTheme dangerColor]
           : [SyncTheme accentColor]);

    NSColor *softGray = [SyncTheme isDarkAppearanceForView:self]
        ? [NSColor colorWithWhite:0.46 alpha:0.65]
        : [NSColor colorWithWhite:0.62 alpha:0.55];
    NSColor *warmDot = [accent colorWithAlphaComponent:0.85];
    NSColor *paleDot = [accent colorWithAlphaComponent:0.42];
    NSColor *dimDot = [NSColor colorWithSRGBRed:0.40 green:0.44 blue:0.52 alpha:0.55];

    // Các chấm trang trí giống mẫu Cloudflare WARP
    [self drawDotAtX:cx - 66 y:cy + 44 radius:3.0 color:warmDot];
    [self drawDotAtX:cx - 42 y:cy + 58 radius:2.4 color:softGray];
    [self drawDotAtX:cx + 18 y:cy + 60 radius:3.2 color:softGray];
    [self drawDotAtX:cx + 58 y:cy + 48 radius:2.6 color:paleDot];
    [self drawDotAtX:cx + 76 y:cy + 14 radius:2.8 color:dimDot];
    [self drawDotAtX:cx + 72 y:cy - 22 radius:3.0 color:warmDot];
    [self drawDotAtX:cx + 46 y:cy - 52 radius:2.5 color:paleDot];
    [self drawDotAtX:cx - 6  y:cy - 58 radius:2.4 color:softGray];
    [self drawDotAtX:cx - 56 y:cy - 44 radius:2.8 color:dimDot];
    [self drawDotAtX:cx - 78 y:cy - 8  radius:3.0 color:softGray];
    [self drawDotAtX:cx - 72 y:cy + 18 radius:2.0 color:paleDot];
    [self drawDotAtX:cx + 30 y:cy - 38 radius:2.2 color:softGray];

    // Vẽ nền đám mây tròn mềm
    NSColor *cloudOuter = [SyncTheme isDarkAppearanceForView:self]
        ? [NSColor colorWithWhite:0.96 alpha:1.0]
        : [NSColor whiteColor];
    NSColor *cloudStroke = [SyncTheme isDarkAppearanceForView:self]
        ? [NSColor colorWithWhite:0.35 alpha:0.55]
        : [NSColor colorWithWhite:0.72 alpha:0.75];

    NSBezierPath *cloud = [NSBezierPath bezierPath];
    [cloud appendBezierPathWithRoundedRect:NSMakeRect(cx - 52, cy - 26, 104, 38) xRadius:19 yRadius:19];
    [cloud appendBezierPathWithOvalInRect:NSMakeRect(cx - 40, cy - 12, 46, 46)];
    [cloud appendBezierPathWithOvalInRect:NSMakeRect(cx - 12, cy - 4, 52, 50)];
    [cloud appendBezierPathWithOvalInRect:NSMakeRect(cx + 16, cy - 20, 34, 34)];

    NSBezierPath *outerHalo = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(cx - 56, cy - 30, 112, 46) xRadius:23 yRadius:23];
    [outerHalo appendBezierPathWithOvalInRect:NSMakeRect(cx - 44, cy - 16, 54, 54)];
    [outerHalo appendBezierPathWithOvalInRect:NSMakeRect(cx - 16, cy - 8, 60, 58)];
    [outerHalo appendBezierPathWithOvalInRect:NSMakeRect(cx + 12, cy - 24, 42, 42)];

    [[cloudStroke colorWithAlphaComponent:0.25] setFill];
    [outerHalo fill];

    [cloudOuter setFill];
    [cloud fill];

    // Vẽ biểu tượng trạng thái ở giữa đám mây
    NSBezierPath *mark = [NSBezierPath bezierPath];
    mark.lineWidth = 3.2;
    mark.lineCapStyle = NSLineCapStyleRound;
    mark.lineJoinStyle = NSLineJoinStyleRound;

    if (self.artworkStyle == SyncHeroArtworkStyleWarning) {
        // Dấu X hoặc chấm than mảnh
        [mark moveToPoint:NSMakePoint(cx - 7, cy + 4)];
        [mark lineToPoint:NSMakePoint(cx + 7, cy - 10)];
        [mark moveToPoint:NSMakePoint(cx + 7, cy + 4)];
        [mark lineToPoint:NSMakePoint(cx - 7, cy - 10)];
        [[NSColor colorWithWhite:0.15 alpha:1.0] setStroke];
        [mark stroke];
    } else if (self.artworkStyle == SyncHeroArtworkStyleRecording) {
        NSBezierPath *recDot = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx - 9, cy - 12, 18, 18)];
        [[SyncTheme dangerColor] setFill];
        [recDot fill];
    } else {
        // Dấu tích đồng bộ xong
        [mark moveToPoint:NSMakePoint(cx - 9, cy - 2)];
        [mark lineToPoint:NSMakePoint(cx - 2, cy - 9)];
        [mark lineToPoint:NSMakePoint(cx + 10, cy + 5)];
        [[SyncTheme accentColor] setStroke];
        [mark stroke];
    }
}

@end
