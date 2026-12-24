#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

@interface MainRecorderViewController : NSViewController

- (void)tabDidBecomeVisible;
- (void)tabDidBecomeHidden;
- (void)refreshTheme;
- (void)preselectWindowID:(CGWindowID)windowID;

@end

NS_ASSUME_NONNULL_END
