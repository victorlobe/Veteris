//
//  VeterisHomeStickers.m
//  Veteris
//
//  Created by Victor on 11.12.26.
//  Copyright (c) 2026 Victor Lobe. All rights reserved.
//

#import "VeterisHomeStickers.h"

static NSString *const VeterisHomeStickerQueueKeyFormat = @"veteris_home_stickers_%@";
static NSString *const VeterisHomeStickerGarland = @"sticker-festive-lights-top";
static CGFloat const VeterisHomeStickerGarlandGap = 210.0;
static CGFloat const VeterisHomeStickerGarlandInset = 4.0;
static CGFloat const VeterisHomeStickerGarlandMinWidth = 100.0;

@implementation VeterisHomeStickers {
    NSMutableArray *slotViews;
    NSMutableArray *slotFrames;
    NSMutableSet *usedStickers;
    UIImageView *treeView;
    UIImageView *leftGarlandView;
    UIImageView *rightGarlandView;
}

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        self.backgroundColor = [UIColor clearColor];
        [self arrangeStickers];
    }
    return self;
}

- (void)setAnchorX:(CGFloat)anchorX
{
    _anchorX = anchorX;
    [self setNeedsLayout];
}

- (void)arrangeStickers
{
    for (UIView *view in [self.subviews copy]) {
        [view removeFromSuperview];
    }
    slotViews = [NSMutableArray array];
    slotFrames = [NSMutableArray array];
    usedStickers = [NSMutableSet set];
    leftGarlandView = nil;
    rightGarlandView = nil;

    NSArray *trees = @[@"sticker-colorful-tree", @"sticker-givingtree-coverart", @"sticker-asset-star-tree",
                       @"sticker-elegant-tree", @"sticker-gold-tree-v", @"sticker-paper-tree", @"sticker-wrapping-tree"];
    NSArray *small = @[@"sticker-snowflake-icon-large", @"sticker-snowflake-icon-small", @"sticker-art-snowflake-2",
                       @"sticker-snowflake-l-blue", @"sticker-snowflake-l-white", @"sticker-snowflakes-l-blue",
                       @"sticker-snowflakes-l-white", @"sticker-snowflower", @"sticker-snowflakes-inside-200dpi",
                       @"sticker-holly-dingbat", @"sticker-inside-ornaments-green", @"sticker-inside-ornaments-pink",
                       @"sticker-inside-ornaments-purple", @"sticker-bluebells-inside", @"sticker-branch-asset",
                       @"sticker-gift-tag-green", @"sticker-gift-tag-navy", @"sticker-gift-tag-red",
                       @"sticker-gift-tag-sky", @"sticker-gift-tag-white"];
    NSArray *hanging = @[@"sticker-mistletoe-outside-200dpi", @"sticker-bells-cover", @"sticker-bells-inside"];
    NSArray *ground = @[@"sticker-4-gifts-h-base", @"sticker-gifts", @"sticker-sleigh", @"sticker-stockings-i",
                        @"sticker-stockings-o", @"sticker-winterbells", @"sticker-wreath-asset", @"sticker-bird-wreath",
                        @"sticker-pine-bottom", @"sticker-pine-bottom-no-fern", @"sticker-pine1", @"sticker-pine2",
                        @"sticker-pine3", @"sticker-pine5", @"sticker-pine6"];

    if (UI_USER_INTERFACE_IDIOM() != UIUserInterfaceIdiomPad) {
        treeView = [self addSlot:@"tree" frame:CGRectMake(-152, 0, 78, 88) contentMode:UIViewContentModeBottom deck:trees];
        [self addSlot:@"hanging" frame:CGRectMake(78, 0, 76, 60) contentMode:UIViewContentModeTop deck:hanging];
        NSString *bottomRight = [self nextStickerForSlot:@"bottom-right" deck:[ground arrayByAddingObjectsFromArray:small]];
        UIViewContentMode bottomRightMode = [small containsObject:bottomRight] ? UIViewContentModeCenter : UIViewContentModeBottom;
        [self addSticker:bottomRight frame:CGRectMake(76, 76, 80, 60) contentMode:bottomRightMode];
    } else {
        treeView = [self addSlot:@"tree" frame:CGRectMake([self randomFrom:-178 to:-158], 0, 78, 88) contentMode:UIViewContentModeBottom deck:trees];
        [self addSlot:@"small" frame:CGRectMake([self randomFrom:-270 to:-240], [self randomFrom:60 to:90], 56, 36) contentMode:UIViewContentModeCenter deck:small];
        [self addSlot:@"hanging" frame:CGRectMake([self randomFrom:92 to:128], 0, 76, 60) contentMode:UIViewContentModeTop deck:hanging];
        [self addSlot:@"ground" frame:CGRectMake([self randomFrom:150 to:190], 76, 80, 60) contentMode:UIViewContentModeBottom deck:ground];
        NSString *outerHanging = [self nextStickerForSlot:@"pad-hanging" deck:[hanging arrayByAddingObject:VeterisHomeStickerGarland]];
        if ([outerHanging isEqualToString:VeterisHomeStickerGarland]) {
            leftGarlandView = [[UIImageView alloc] initWithImage:[UIImage imageNamed:VeterisHomeStickerGarland]];
            rightGarlandView = [[UIImageView alloc] initWithImage:[UIImage imageNamed:VeterisHomeStickerGarland]];
            [self insertSubview:leftGarlandView atIndex:0];
            [self insertSubview:rightGarlandView atIndex:0];
        } else {
            [self addSticker:outerHanging frame:CGRectMake([self randomFrom:-372 to:-340], 0, 76, 60) contentMode:UIViewContentModeTop];
            [self addSlot:@"hanging" frame:CGRectMake([self randomFrom:260 to:290], 0, 76, 60) contentMode:UIViewContentModeTop deck:hanging];
        }
        [self addSlot:@"ground" frame:CGRectMake([self randomFrom:-480 to:-450], 76, 80, 60) contentMode:UIViewContentModeBottom deck:ground];
        [self addSlot:@"ground" frame:CGRectMake([self randomFrom:380 to:420], 76, 80, 60) contentMode:UIViewContentModeBottom deck:ground];
    }
    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bounds);
    for (NSUInteger index = 0; index < [slotViews count]; index++) {
        UIImageView *imageView = [slotViews objectAtIndex:index];
        CGRect frame = [[slotFrames objectAtIndex:index] CGRectValue];
        frame.origin.x = floorf(self.anchorX + frame.origin.x);
        if (imageView == treeView) {
            frame.origin.y = CGRectGetHeight(self.bounds) - CGRectGetHeight(frame);
        }
        imageView.frame = frame;
        imageView.hidden = CGRectGetMinX(frame) < 0.0 || CGRectGetMaxX(frame) > width;
    }
    [self layoutGarland:leftGarlandView fromX:VeterisHomeStickerGarlandInset toX:self.anchorX - VeterisHomeStickerGarlandGap];
    [self layoutGarland:rightGarlandView fromX:self.anchorX + VeterisHomeStickerGarlandGap toX:width - VeterisHomeStickerGarlandInset];
}

- (void)layoutGarland:(UIImageView *)garlandView fromX:(CGFloat)minX toX:(CGFloat)maxX
{
    CGSize imageSize = garlandView.image.size;
    CGFloat width = MAX(floorf(maxX - minX), 0.0);
    CGFloat height = imageSize.width > 0.0 ? roundf(width * imageSize.height / imageSize.width) : 0.0;
    garlandView.frame = CGRectMake(floorf(minX), 0.0, width, height);
    garlandView.hidden = width < VeterisHomeStickerGarlandMinWidth;
}

- (CGFloat)randomFrom:(NSInteger)minimum to:(NSInteger)maximum
{
    return minimum + (NSInteger)arc4random_uniform((u_int32_t)(maximum - minimum + 1));
}

- (UIImageView *)addSlot:(NSString *)slot frame:(CGRect)frame contentMode:(UIViewContentMode)contentMode deck:(NSArray *)deck
{
    return [self addSticker:[self nextStickerForSlot:slot deck:deck] frame:frame contentMode:contentMode];
}

- (UIImageView *)addSticker:(NSString *)name frame:(CGRect)frame contentMode:(UIViewContentMode)contentMode
{
    UIImageView *imageView = [[UIImageView alloc] initWithFrame:frame];
    imageView.contentMode = contentMode;
    imageView.image = [UIImage imageNamed:name];
    [self addSubview:imageView];
    [slotViews addObject:imageView];
    [slotFrames addObject:[NSValue valueWithCGRect:frame]];
    return imageView;
}

- (NSString *)nextStickerForSlot:(NSString *)slot deck:(NSArray *)deck
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *key = [NSString stringWithFormat:VeterisHomeStickerQueueKeyFormat, slot];
    NSMutableArray *queue = [NSMutableArray array];
    for (id name in [defaults arrayForKey:key]) {
        if ([deck containsObject:name]) {
            [queue addObject:name];
        }
    }
    if ([queue count] == 0) {
        queue = [self refilledDeck:deck];
    }
    NSUInteger index = [queue indexOfObjectPassingTest:^BOOL(id candidate, NSUInteger candidateIndex, BOOL *stop) {
        return ![usedStickers containsObject:candidate];
    }];
    if (index == NSNotFound) {
        index = 0;
    }
    NSString *name = [queue objectAtIndex:index];
    [queue removeObjectAtIndex:index];
    [usedStickers addObject:name];
    if ([queue count] == 0) {
        queue = [self refilledDeck:deck];
    }
    [defaults setObject:queue forKey:key];
    return name;
}

- (NSMutableArray *)refilledDeck:(NSArray *)deck
{
    NSMutableArray *rest = [deck mutableCopy];
    NSMutableArray *shuffled = [NSMutableArray arrayWithCapacity:[deck count]];
    NSMutableArray *recent = [NSMutableArray array];
    while ([rest count] > 0) {
        NSUInteger index = arc4random_uniform((u_int32_t)[rest count]);
        NSString *name = [rest objectAtIndex:index];
        [rest removeObjectAtIndex:index];
        if ([usedStickers containsObject:name]) {
            [recent addObject:name];
        } else {
            [shuffled addObject:name];
        }
    }
    [shuffled addObjectsFromArray:recent];
    return shuffled;
}

@end
