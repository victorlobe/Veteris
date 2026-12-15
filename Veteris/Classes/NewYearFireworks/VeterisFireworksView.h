//
//  VeterisFireworksView.h
//  Veteris
//
//  Created by Victor on 12.12.26.
//  Copyright (c) 2026 Victor Lobe. All rights reserved.
//

#import <UIKit/UIKit.h>
#import "VeterisFireworksSystem.h"

typedef enum {
    VeterisFireworksSymbolGlow,
    VeterisFireworksSymbolRocket,
    VeterisFireworksSymbolDot,
    VeterisFireworksSymbolCount
} VeterisFireworksSymbol;

unsigned char *VeterisFireworksCreateAlphaBitmap(NSString *imageName, size_t *width, size_t *height);

@interface VeterisFireworksView : UIView

@property (nonatomic, readonly) double time;
@property (nonatomic, copy) void (^frameHandler)(double time);

- (void)addSystem:(VeterisFireworksSystem *)system symbol:(VeterisFireworksSymbol)symbol;
- (void)stopAnimating;

@end
