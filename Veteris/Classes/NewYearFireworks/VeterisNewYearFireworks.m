//
//  VeterisNewYearFireworks.m
//  Veteris
//
//  Created by Victor on 12.12.26.
//  Copyright (c) 2026 Victor Lobe. All rights reserved.
//

#import "VeterisNewYearFireworks.h"
#import "VeterisFireworksView.h"
#import "../VAPIHelper/VAPIHelper.h"
#import <QuartzCore/QuartzCore.h>
#import <SVProgressHUD/SVProgressHUD.h>

NSString *const VeterisNewYearFireworksDidChangeNotification = @"VeterisNewYearFireworksDidChangeNotification";
static NSString *const VeterisNewYearFireworksDoneKey = @"veteris_new_year_fireworks_2027_done";
static NSString *const VeterisNewYearFireworksAttemptsKey = @"veteris_new_year_fireworks_2027_attempts";
static NSString *const VeterisDevNewYearFireworksKey = @"veteris_dev_new_year_fireworks";
static NSString *const VeterisNewYearFireworksEnabledKey = @"veteris_new_year_fireworks_enabled";
static NSInteger const VeterisNewYearFireworksYear = 2027;
static NSInteger const VeterisNewYearFireworksMaxAttempts = 2;
static NSTimeInterval const VeterisNewYearFireworksCheckInterval = 1.0;
static NSTimeInterval const VeterisNewYearFireworksStartDelay = 0.25;
static double const VeterisNewYearFireworksTextStart = 7.0;
static double const VeterisNewYearFireworksTextInterval = 0.5;
static double const VeterisNewYearFireworksRocketFlight = 1.0;
static double const VeterisNewYearFireworksMinimumDuration = 24.0;
static CGFloat const VeterisNewYearFireworksDimming = 0.7;
static CGFloat const VeterisNewYearFireworksFlash = 0.15;

#define VeterisNewYearExplosionRamp(...) {1, 1, 1, 1}, {__VA_ARGS__, 1}, {__VA_ARGS__, 1}
#define VeterisNewYearTextRamp(...) {1, 1, 1, 1}, {__VA_ARGS__, 1}, {__VA_ARGS__, 1}, {__VA_ARGS__, 1}, {__VA_ARGS__, 1}, \
    {__VA_ARGS__, 0.8}, {__VA_ARGS__, 0.6}, {__VA_ARGS__, 0.4}, {__VA_ARGS__, 0.2}, {0, 0, 0, 0}

#define VeterisNewYearPink 255 / 255.0, 45 / 255.0, 85 / 255.0
#define VeterisNewYearBlue 0, 122 / 255.0, 255 / 255.0
#define VeterisNewYearGreen 76 / 255.0, 217 / 255.0, 100 / 255.0
#define VeterisNewYearOrange 255 / 255.0, 149 / 255.0, 0
#define VeterisNewYearCyan 50 / 255.0, 173 / 255.0, 230 / 255.0
#define VeterisNewYearYellow 255 / 255.0, 204 / 255.0, 0

static const VeterisFireworksColor VeterisNewYearExplosionColors[] = {
    VeterisNewYearExplosionRamp(VeterisNewYearPink),
    VeterisNewYearExplosionRamp(VeterisNewYearBlue),
    VeterisNewYearExplosionRamp(VeterisNewYearGreen),
    VeterisNewYearExplosionRamp(VeterisNewYearOrange),
    VeterisNewYearExplosionRamp(VeterisNewYearCyan),
};

static const VeterisFireworksColor VeterisNewYearTextColors[] = {
    VeterisNewYearTextRamp(VeterisNewYearPink),
    VeterisNewYearTextRamp(VeterisNewYearBlue),
    VeterisNewYearTextRamp(VeterisNewYearGreen),
    VeterisNewYearTextRamp(VeterisNewYearOrange),
    VeterisNewYearTextRamp(VeterisNewYearCyan),
    VeterisNewYearTextRamp(VeterisNewYearYellow),
};

static NSString *const VeterisNewYearWords[] = {@"FireworksHappy", @"FireworksNew", @"FireworksYear", @"Fireworks2027"};
static double const VeterisNewYearWordPositions[] = {0.20, 0.40, 0.60, 0.80};
static NSUInteger const VeterisNewYearWordCount = 4;

static BOOL running;
static BOOL scheduled;

@implementation VeterisNewYearFireworks {
    UIView *coveredView;
    VeterisFireworksView *fireworksView;
    UIView *backdropView;
    UIView *flashView;
    VeterisFireworksSystem *mainSystem;
    NSMutableArray *textSystems;
    NSUInteger launchedWords;
    NSUInteger explodedWords;
    BOOL marksDone;
    BOOL finished;
}

+ (BOOL)isRunning
{
    return running;
}

+ (void)setRunning:(BOOL)value
{
    running = value;
    [[NSNotificationCenter defaultCenter] postNotificationName:VeterisNewYearFireworksDidChangeNotification object:nil];
}

+ (BOOL)isNewYearPeriod
{
    NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSGregorianCalendar];
    NSDateComponents *today = [calendar components:NSYearCalendarUnit | NSMonthCalendarUnit fromDate:[NSDate date]];
    return today.year == VeterisNewYearFireworksYear && today.month == 1;
}

+ (BOOL)isPending
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:VeterisNewYearFireworksEnabledKey] != nil && ![defaults boolForKey:VeterisNewYearFireworksEnabledKey]) {
        return NO;
    }
    return [self isNewYearPeriod] && ![defaults boolForKey:VeterisNewYearFireworksDoneKey]
        && [defaults integerForKey:VeterisNewYearFireworksAttemptsKey] < VeterisNewYearFireworksMaxAttempts;
}

+ (void)showAfterConnectingInView:(UIView *)view
{
    if (scheduled) {
        return;
    }
    BOOL forced = [VAPIHelper isDevModeEnabled] && [[NSUserDefaults standardUserDefaults] boolForKey:VeterisDevNewYearFireworksKey];
    if (forced || [self isPending]) {
        scheduled = YES;
        [self showWhenUnobstructedInView:view forced:forced];
    }
}

+ (void)countAttempt
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setInteger:[defaults integerForKey:VeterisNewYearFireworksAttemptsKey] + 1 forKey:VeterisNewYearFireworksAttemptsKey];
    [defaults synchronize];
}

+ (void)showWhenUnobstructedInView:(UIView *)view forced:(BOOL)forced
{
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(VeterisNewYearFireworksCheckInterval * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!forced && ![self isPending]) {
            scheduled = NO;
            return;
        }
        BOOL active = [UIApplication sharedApplication].applicationState == UIApplicationStateActive;
        if (active && [view.window isKeyWindow] && ![SVProgressHUD isVisible]) {
            [self showInView:view forced:forced];
        } else {
            [self showWhenUnobstructedInView:view forced:forced];
        }
    });
}

+ (void)showInView:(UIView *)view forced:(BOOL)forced
{
    if (!forced) {
        [self countAttempt];
    }
    VeterisNewYearFireworks *fireworks = [[self alloc] initWithFrame:view.bounds];
    if (fireworks == nil) {
        return;
    }
    fireworks->marksDone = !forced;
    fireworks->coveredView = view;
    fireworks.layer.zPosition = 1.0;
    [fireworks alignToCoveredView];
    [view.window addSubview:fireworks];
    [self setRunning:YES];
    [fireworks start];
}

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        fireworksView = [[VeterisFireworksView alloc] initWithFrame:self.bounds];
        if (fireworksView == nil) {
            return nil;
        }
        fireworksView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.userInteractionEnabled = NO;
        textSystems = [[NSMutableArray alloc] init];

        backdropView = [[UIView alloc] initWithFrame:self.bounds];
        backdropView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        backdropView.backgroundColor = [UIColor blackColor];
        backdropView.alpha = 0.0;
        [self addSubview:backdropView];

        flashView = [[UIView alloc] initWithFrame:self.bounds];
        flashView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        flashView.backgroundColor = [UIColor whiteColor];
        flashView.alpha = 0.0;
        [self addSubview:flashView];
    }
    return self;
}

- (void)alignToCoveredView
{
    self.bounds = coveredView.bounds;
    self.center = coveredView.center;
    self.transform = coveredView.transform;
}

- (void)start
{
    [UIView animateWithDuration:0.25 animations:^{
        backdropView.alpha = VeterisNewYearFireworksDimming;
    }];

    __weak VeterisNewYearFireworks *weakSelf = self;
    fireworksView.frameHandler = ^(double time) {
        [weakSelf advanceToTime:time];
    };
    [self addFireworksViewAfterDelay];
}

- (void)addFireworksViewAfterDelay
{
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(VeterisNewYearFireworksStartDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if ([UIApplication sharedApplication].applicationState != UIApplicationStateActive) {
            [self addFireworksViewAfterDelay];
            return;
        }
        [self alignToCoveredView];
        fireworksView.frame = self.bounds;
        [self addSubview:fireworksView];
    });
}

- (VeterisFireworksSystem *)sparklesAtTime:(double)time
{
    VeterisFireworksSystem *sparkles = [[VeterisFireworksSystem alloc] initWithTime:time];
    sparkles.spawnOccasion = VeterisFireworksSpawnOnUpdate;
    sparkles.emissionLimit = 1;
    sparkles.lifespan = 0.5;
    sparkles.speed = 0.05;
    sparkles.angleRange = M_PI_2;
    sparkles.size = 0.05;
    return sparkles;
}

- (VeterisFireworksSystem *)mainSystemAtTime:(double)time
{
    VeterisFireworksSystem *explosion = [[VeterisFireworksSystem alloc] initWithTime:time];
    explosion.spawnOccasion = VeterisFireworksSpawnOnDeath;
    explosion.position = CGPointMake(0.5, 1.0);
    explosion.birthRate = 100000;
    explosion.emissionLimit = 500;
    explosion.speed = 0.5;
    explosion.speedVariation = 1.0;
    explosion.angleRange = M_PI * 2.0;
    explosion.acceleration = CGPointMake(0.0, 1.5);
    explosion.dampingFactor = 4.0;
    [explosion setColorRamps:VeterisNewYearExplosionColors count:5 length:3];
    explosion.size = 0.15;
    explosion.sizeVariation = 0.1;
    explosion.sizeMultiplierAtDeath = 0.0;

    VeterisFireworksSystem *system = [[VeterisFireworksSystem alloc] initWithTime:time];
    system.secondarySystems = @[[self sparklesAtTime:time], explosion];
    system.position = CGPointMake(0.5, 1.0);
    system.birthRate = 1.6;
    system.emissionLimit = 36;
    system.speed = 1.5;
    system.speedVariation = 0.75;
    system.angleRange = 42.0 * M_PI / 180.0;
    system.dampingFactor = 2.0;
    system.size = 0.15;
    system.stretchFactor = 4.0;
    return system;
}

- (NSData *)pointsForWord:(NSUInteger)word
{
    size_t width = 0;
    size_t height = 0;
    unsigned char *alpha = VeterisFireworksCreateAlphaBitmap(VeterisNewYearWords[word], &width, &height);
    NSMutableData *points = [NSMutableData data];
    if (alpha == NULL) {
        return points;
    }

    double scale = 0.85 * 30.0 / 40.0 / width;
    double jitter = scale * 0.3;
    for (size_t y = 0; y < height; y++) {
        for (size_t x = 0; x < width; x++) {
            if (alpha[y * width + x] <= 50) {
                continue;
            }
            double relX = x - width / 2.0;
            double relY = (height - 1 - y) - height / 2.0;
            double jitterX = jitter * (2.0 * arc4random() / UINT32_MAX - 1.0);
            double jitterY = jitter * (2.0 * arc4random() / UINT32_MAX - 1.0);
            CGPoint point = CGPointMake(0.5 + relX * scale + jitterX, VeterisNewYearWordPositions[word] - relY * scale + jitterY);
            [points appendBytes:&point length:sizeof(point)];
        }
    }
    free(alpha);
    return points;
}

- (void)launchWordAtTime:(double)time
{
    VeterisFireworksSystem *rockets = [[VeterisFireworksSystem alloc] initWithTime:time];
    rockets.secondarySystems = @[[self sparklesAtTime:time]];
    rockets.position = CGPointMake(0.5, 1.0);
    rockets.shapeSize = CGSizeMake(1.0, 0.0);
    rockets.birthRate = 0.0;
    rockets.burstCount = 15;
    rockets.lifespan = VeterisNewYearFireworksRocketFlight;
    rockets.speed = 1.6;
    rockets.speedVariation = 0.1;
    rockets.angleRange = 30.0 * M_PI / 180.0;
    rockets.dampingFactor = 2.0;
    rockets.size = 0.15;
    rockets.stretchFactor = 4.0;
    [rockets burst];
    [fireworksView addSystem:rockets symbol:VeterisFireworksSymbolRocket];

    VeterisFireworksSystem *text = [[VeterisFireworksSystem alloc] initWithTime:time];
    text.birthRate = 0.0;
    text.lifespan = 8.0;
    text.speed = 0.001;
    text.acceleration = CGPointMake(0.0, 0.002);
    text.dampingFactor = 0.5;
    [text setColorRamps:VeterisNewYearTextColors count:6 length:10];
    text.size = 0.25;
    text.sizeMultiplierAtDeath = 0.7;
    [fireworksView addSystem:text symbol:VeterisFireworksSymbolDot];
    [textSystems addObject:text];
}

- (void)explodeWord:(NSUInteger)word atTime:(double)time
{
    NSData *points = [self pointsForWord:word];
    [[textSystems objectAtIndex:word] spawnParticlesAtPoints:points.bytes count:points.length / sizeof(CGPoint) time:time];

    [UIView animateWithDuration:0.1 delay:0.0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState animations:^{
        flashView.alpha = VeterisNewYearFireworksFlash;
    } completion:^(BOOL done) {
        [UIView animateWithDuration:0.4 delay:0.0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState animations:^{
            flashView.alpha = 0.0;
        } completion:nil];
    }];
}

- (void)advanceToTime:(double)time
{
    [self alignToCoveredView];
    if (mainSystem == nil) {
        mainSystem = [self mainSystemAtTime:time];
        [fireworksView addSystem:mainSystem symbol:VeterisFireworksSymbolGlow];
    }
    while (launchedWords < VeterisNewYearWordCount && time >= VeterisNewYearFireworksTextStart + launchedWords * VeterisNewYearFireworksTextInterval) {
        [self launchWordAtTime:time];
        launchedWords++;
    }
    while (explodedWords < launchedWords && time >= VeterisNewYearFireworksTextStart + explodedWords * VeterisNewYearFireworksTextInterval + VeterisNewYearFireworksRocketFlight) {
        [self explodeWord:explodedWords atTime:time];
        explodedWords++;
    }
    if (time >= VeterisNewYearFireworksMinimumDuration && mainSystem.particleCount == 0 && mainSystem.activeSystems.count == 0) {
        [self finish];
    }
}

- (void)finish
{
    if (finished) {
        return;
    }
    finished = YES;
    if (marksDone) {
        [[NSUserDefaults standardUserDefaults] setBool:YES forKey:VeterisNewYearFireworksDoneKey];
    }
    [fireworksView stopAnimating];
    fireworksView.frameHandler = nil;
    [UIView animateWithDuration:0.25 animations:^{
        self.alpha = 0.0;
    } completion:^(BOOL done) {
        [self removeFromSuperview];
        [VeterisNewYearFireworks setRunning:NO];
    }];
}

@end
