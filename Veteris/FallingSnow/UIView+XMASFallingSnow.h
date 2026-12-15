#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
@class XMASFallingSnowView;

@interface UIView (XMASFallingSnow)

@property (nonatomic, strong) XMASFallingSnowView *snowView;

- (void)makeItSnow;

- (void)stopSnowing;

@end
