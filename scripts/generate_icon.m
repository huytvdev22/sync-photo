#import <Cocoa/Cocoa.h>

static void writeIconPNG(CGFloat pixelSize, NSString *filePath) {
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL
                      pixelsWide:(NSInteger)pixelSize
                      pixelsHigh:(NSInteger)pixelSize
                   bitsPerSample:8
                 samplesPerPixel:4
                        hasAlpha:YES
                        isPlanar:NO
                  colorSpaceName:NSCalibratedRGBColorSpace
                     bytesPerRow:0
                    bitsPerPixel:0];

    NSGraphicsContext *ctx = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    [NSGraphicsContext saveGraphicsState];
    [NSGraphicsContext setCurrentContext:ctx];

    // Vùng an toàn chuẩn macOS Big Sur+ icon (824/1024 ≈ 80.5%)
    CGFloat inset = pixelSize * 0.0975;
    NSRect cardRect = NSMakeRect(inset, inset, pixelSize - inset * 2.0, pixelSize - inset * 2.0);
    CGFloat radius = cardRect.size.width * 0.225;
    NSBezierPath *squircle = [NSBezierPath bezierPathWithRoundedRect:cardRect xRadius:radius yRadius:radius];

    // Đổ bóng nhẹ cho card
    NSShadow *shadow = [[NSShadow alloc] init];
    shadow.shadowColor = [[NSColor blackColor] colorWithAlphaComponent:0.28];
    shadow.shadowOffset = NSMakeSize(0, -pixelSize * 0.02);
    shadow.shadowBlurRadius = pixelSize * 0.035;
    [NSGraphicsContext saveGraphicsState];
    [shadow set];
    [[NSColor colorWithCalibratedRed:0.15 green:0.35 blue:0.85 alpha:1.0] setFill];
    [squircle fill];
    [NSGraphicsContext restoreGraphicsState];

    // Nền gradient xanh lam -> tím hiện đại
    [NSGraphicsContext saveGraphicsState];
    [squircle addClip];
    NSGradient *bgGrad = [[NSGradient alloc] initWithColors:@[
        [NSColor colorWithCalibratedRed:0.12 green:0.56 blue:0.98 alpha:1.0],
        [NSColor colorWithCalibratedRed:0.36 green:0.32 blue:0.94 alpha:1.0],
        [NSColor colorWithCalibratedRed:0.58 green:0.22 blue:0.88 alpha:1.0]
    ]];
    [bgGrad drawInRect:cardRect angle:-45.0];

    // Viền sáng tinh tế bên trong
    NSBezierPath *innerHighlight = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(cardRect, pixelSize * 0.008, pixelSize * 0.008)
                                                                 xRadius:radius * 0.96
                                                                 yRadius:radius * 0.96];
    innerHighlight.lineWidth = MAX(1.0, pixelSize * 0.012);
    [[[NSColor whiteColor] colorWithAlphaComponent:0.22] setStroke];
    [innerHighlight stroke];
    [NSGraphicsContext restoreGraphicsState];

    // Biểu tượng SF Symbol ở giữa
    NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration configurationWithPointSize:cardRect.size.width * 0.44
                                                                                      weight:NSFontWeightMedium];
    NSImage *symbol = [[NSImage imageWithSystemSymbolName:@"photo.on.rectangle.angled"
                                 accessibilityDescription:nil] imageWithSymbolConfiguration:cfg];
    if (symbol) {
        NSImage *tinted = [[NSImage alloc] initWithSize:symbol.size];
        [tinted lockFocus];
        [[NSColor whiteColor] set];
        NSRect r = NSMakeRect(0, 0, symbol.size.width, symbol.size.height);
        [symbol drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
        NSRectFillUsingOperation(r, NSCompositingOperationSourceAtop);
        [tinted unlockFocus];

        CGFloat drawW = cardRect.size.width * 0.62;
        CGFloat ratio = symbol.size.height / MAX(1.0, symbol.size.width);
        CGFloat drawH = drawW * ratio;
        NSRect dstRect = NSMakeRect(NSMidX(cardRect) - drawW * 0.5,
                                    NSMidY(cardRect) - drawH * 0.46,
                                    drawW,
                                    drawH);
        [tinted drawInRect:dstRect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:0.96];
    }

    // Huy hiệu mũi tên lên nhỏ ở góc phải dưới gợi ý đồng bộ/AirDrop
    CGFloat badgeSize = cardRect.size.width * 0.28;
    NSRect badgeRect = NSMakeRect(NSMaxX(cardRect) - badgeSize * 1.18,
                                  NSMinY(cardRect) + badgeSize * 0.18,
                                  badgeSize,
                                  badgeSize);
    NSBezierPath *badgeCircle = [NSBezierPath bezierPathWithOvalInRect:badgeRect];
    [[NSColor colorWithCalibratedRed:0.18 green:0.80 blue:0.52 alpha:1.0] setFill];
    [badgeCircle fill];
    badgeCircle.lineWidth = MAX(1.0, pixelSize * 0.018);
    [[NSColor whiteColor] setStroke];
    [badgeCircle stroke];

    NSImageSymbolConfiguration *arrowCfg = [NSImageSymbolConfiguration configurationWithPointSize:badgeSize * 0.48
                                                                                           weight:NSFontWeightBold];
    NSImage *arrowSym = [[NSImage imageWithSystemSymbolName:@"arrow.up"
                                   accessibilityDescription:nil] imageWithSymbolConfiguration:arrowCfg];
    if (arrowSym) {
        NSImage *whiteArrow = [[NSImage alloc] initWithSize:arrowSym.size];
        [whiteArrow lockFocus];
        [[NSColor whiteColor] set];
        NSRect r = NSMakeRect(0, 0, arrowSym.size.width, arrowSym.size.height);
        [arrowSym drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
        NSRectFillUsingOperation(r, NSCompositingOperationSourceAtop);
        [whiteArrow unlockFocus];

        CGFloat aw = badgeSize * 0.52;
        CGFloat ah = aw * (arrowSym.size.height / MAX(1.0, arrowSym.size.width));
        NSRect aRect = NSMakeRect(NSMidX(badgeRect) - aw * 0.5,
                                  NSMidY(badgeRect) - ah * 0.5,
                                  aw,
                                  ah);
        [whiteArrow drawInRect:aRect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
    }

    [NSGraphicsContext restoreGraphicsState];

    NSData *pngData = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    [pngData writeToFile:filePath atomically:YES];
}

int main(int argc, const char * argv[]) {
    @autoreleasepool {
        if (argc < 2) {
            fprintf(stderr, "Usage: generate_icon <output.iconset>\n");
            return 1;
        }
        NSString *outDir = [NSString stringWithUTF8String:argv[1]];
        [[NSFileManager defaultManager] createDirectoryAtPath:outDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];

        NSArray *specs = @[
            @[@"icon_16x16.png", @16],
            @[@"icon_16x16@2x.png", @32],
            @[@"icon_32x32.png", @32],
            @[@"icon_32x32@2x.png", @64],
            @[@"icon_128x128.png", @128],
            @[@"icon_128x128@2x.png", @256],
            @[@"icon_256x256.png", @256],
            @[@"icon_256x256@2x.png", @512],
            @[@"icon_512x512.png", @512],
            @[@"icon_512x512@2x.png", @1024],
        ];
        for (NSArray *s in specs) {
            NSString *path = [outDir stringByAppendingPathComponent:s[0]];
            writeIconPNG([s[1] doubleValue], path);
        }
    }
    return 0;
}
