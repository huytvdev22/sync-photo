#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol MainSettingsViewControllerDelegate <NSObject>
- (void)mainSettingsDidChangeTheme;
@end

@interface MainSettingsViewController : NSViewController

@property (nonatomic, weak, nullable) id<MainSettingsViewControllerDelegate> delegate;

- (void)reloadFromStore;
- (void)refreshTheme;

@end

NS_ASSUME_NONNULL_END
