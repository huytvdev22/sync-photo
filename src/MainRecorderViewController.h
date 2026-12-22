#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol MainRecorderViewControllerDelegate <NSObject>
- (void)mainRecorderDidRequestPopOutMiniWindow;
@end

@interface MainRecorderViewController : NSViewController

@property (nonatomic, weak, nullable) id<MainRecorderViewControllerDelegate> delegate;

- (void)tabDidBecomeVisible;
- (void)tabDidBecomeHidden;
- (void)refreshTheme;

@end

NS_ASSUME_NONNULL_END
