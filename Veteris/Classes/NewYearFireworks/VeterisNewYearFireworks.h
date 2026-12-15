//
//  VeterisNewYearFireworks.h
//  Veteris
//
//  Created by Victor on 12.12.26.
//  Copyright (c) 2026 Victor Lobe. All rights reserved.
//

#import <UIKit/UIKit.h>

extern NSString *const VeterisNewYearFireworksDidChangeNotification;

@interface VeterisNewYearFireworks : UIView

+ (BOOL)isRunning;
+ (void)showAfterConnectingInView:(UIView *)view;

@end
