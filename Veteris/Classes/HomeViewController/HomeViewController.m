//
//  HomeViewController.m
//  Veteris
//
//  Created by electimon on 1/2/24.
//  Copyright (c) 2024 1pwn. All rights reserved.
//

#import "HomeViewController.h"
#import "../HomeTableViewCell/HomeTableViewCell.h"
#import "../Convenience/Convenience.h"
#import "../VAPIHelper/VAPIHelper.h"
#import "../../AppDelegate.h"
#import <QuartzCore/QuartzCore.h>
#import "InAppSettingsKit/Controllers/IASKAppSettingsViewController.h"
#import "InAppSettingsKit/Models/IASKSpecifier.h"
#import "InAppSettingsKit/Models/IASKSettingsReader.h"
#import <SVProgressHUD/SVProgressHUD.h>
#import "../../Reachability/Reachability.h"
#import "../YZTabBar/YZTabBar.h"
#import "../ProtoStack.h"
#import "../SettingsReset/VeterisResetController.h"
#import "../AppInfo/VeterisAppInfoSegue.h"
#import "../HomeBadges/VeterisHomeBadges.h"
#import "../VeterisMemoryProfile/VeterisMemoryProfile.h"
#import "../../FallingSnow/FallingSnow.h"
#import "../HomeStickers/VeterisHomeStickers.h"
#import "../NewYearFireworks/VeterisNewYearFireworks.h"

@interface HomeViewController () <UIGestureRecognizerDelegate>
@end

@implementation HomeViewController {
    NSDictionary *apiResponse;
    NSArray *entries;
    UIBarButtonItem *settingsButton;
    IASKAppSettingsViewController *currentSettingsViewController;
    NSUInteger maintainerTapCount;
    NSString *currentBadgeName;
    CGFloat newsTableNarrowWidth;
    VeterisHomeStickers *stickerView;
    BOOL observing;
}
@synthesize backgroundImage;

#define isiPhone5  ([[UIScreen mainScreen] bounds].size.height == 568)?TRUE:FALSE

static NSString *const VeterisMaintainerSettingsKey = @"credits_maintainer";
static NSString *const VeterisDevSettingsTitleKey = @"dev_settings_title";
static NSString *const VeterisDevSettingsMenuKey = @"dev_settings_menu";
static NSString *const VeterisLanguageOverrideKey = @"veteris_language_override";
static NSString *const VeterisHomeIconBadgeEnabledKey = @"veteris_home_icon_badge_enabled";
static NSString *const VeterisHomeWideNewsKey = @"veteris_home_wide_news";
static NSString *const VeterisDevStickerTapKey = @"veteris_dev_sticker_tap";
static NSString *const VeterisChristmasEnabledKey = @"veteris_christmas_enabled";
static NSString *const VeterisChristmasDetailsTitleKey = @"veteris_christmas_details_title";
static NSString *const VeterisChristmasSnowfallKey = @"veteris_christmas_snowfall";
static NSString *const VeterisChristmasStickersKey = @"veteris_christmas_stickers";
static NSString *const VeterisResetSettingsKey = @"reset_veteris_all";
static NSString *const VeterisDevSecretCode = @"VictorIsKing";
static NSInteger const VeterisDevCodeAlertTag = 8001;
static NSInteger const VeterisSnowfallAlertTag = 8002;

static CGFloat const VeterisHomeDesignWidth = 320.0;
static CGFloat const VeterisHomeDesignBackgroundHeight = 316.0;
static CGFloat const VeterisHomeBadgeOffsetX = 157.0 - 60.0;
static CGFloat const VeterisHomeBadgeOffsetY = 21.0 - 20.0;

- (BOOL)settingEnabledByDefault:(NSString *)key
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:key] == nil) {
        return YES;
    }
    return [defaults boolForKey:key];
}

- (BOOL)homeIconBadgeEnabled
{
    return [self settingEnabledByDefault:VeterisHomeIconBadgeEnabledKey];
}

- (void)updateHomeIconBadgeVisibility
{
    BOOL enabled = [self homeIconBadgeEnabled];
    self.badgeImageView.hidden = !enabled;
    if (!enabled) {
        currentBadgeName = nil;
        self.badgeImageView.image = nil;
    }
}

- (void)showBadge:(NSString *)badgeName
{
    currentBadgeName = badgeName;
    self.badgeImageView.image = [VeterisHomeBadges imageForBadge:badgeName];
    self.badgeImageView.hidden = NO;
}

- (void)applyRandomBadgeImage:(BOOL)allowFirst
{
    if (![self homeIconBadgeEnabled]) {
        [self updateHomeIconBadgeVisibility];
        return;
    }
    [self showBadge:[VeterisHomeBadges badgeAfter:currentBadgeName allowFirst:allowFirst]];
}

- (void)shuffleBadgeFromHomeIconTap:(UITapGestureRecognizer *)gestureRecognizer
{
    [VeterisHomeBadges skipFirstBadge];
    [self applyRandomBadgeImage:NO];
}

- (void)homeBadgesChanged:(NSNotification *)notification
{
    if (![self isViewLoaded] || self.view.window == nil || ![self homeIconBadgeEnabled]) {
        return;
    }
    NSString *badgeName = [VeterisHomeBadges pendingFirstBadge];
    if (badgeName != nil) {
        [self showBadge:badgeName];
    }
}

- (BOOL)isSnowSeason
{
    NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSGregorianCalendar];
    NSDateComponents *today = [calendar components:NSMonthCalendarUnit | NSDayCalendarUnit fromDate:[NSDate date]];
    if (today.month == 12) {
        return YES;
    }
    return today.month == 1 && today.day <= 6;
}

- (void)updateChristmasDecorationsRestartingSnow:(BOOL)restartSnow
{
    BOOL christmas = [self isSnowSeason] && [self settingEnabledByDefault:VeterisChristmasEnabledKey];
    BOOL paused = [VeterisMemoryProfile isSmallMemoryDevice] && [VeterisNewYearFireworks isRunning];
    if (christmas && !paused && [self settingEnabledByDefault:VeterisChristmasSnowfallKey]) {
        if (restartSnow || self.view.snowView == nil) {
            [self.view makeItSnow];
        }
    } else if (self.view.snowView != nil) {
        [self.view stopSnowing];
    }
    if (!christmas || ![self settingEnabledByDefault:VeterisChristmasStickersKey]) {
        [stickerView removeFromSuperview];
        stickerView = nil;
    } else if (stickerView.superview != self.view) {
        stickerView = [[VeterisHomeStickers alloc] initWithFrame:CGRectZero];
        [self.view insertSubview:stickerView aboveSubview:self.backgroundView];
        [self layoutStickers];
    }
}

- (void)pauseSnow:(NSNotification *)notification
{
    if ([self isViewLoaded]) {
        [self.view.snowView endSnowAnimation];
    }
}

- (void)resumeSnow:(NSNotification *)notification
{
    if ([self isViewLoaded]) {
        [self.view.snowView endSnowAnimation];
        [self.view.snowView beginSnowAnimation];
    }
}

- (void)fireworksChanged:(NSNotification *)notification
{
    [self updateChristmasDecorationsRestartingSnow:NO];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch
{
    if (stickerView == nil || touch.view == self.appIconImageView) {
        return NO;
    }
    if (![VAPIHelper isDevModeEnabled] || ![[NSUserDefaults standardUserDefaults] boolForKey:VeterisDevStickerTapKey]) {
        return NO;
    }
    return [touch locationInView:self.view].y < CGRectGetMinY(self.backgroundView.frame);
}

- (void)rearrangeStickersFromTap:(UITapGestureRecognizer *)gestureRecognizer
{
    [stickerView arrangeStickers];
}

- (void)layoutStickers
{
    stickerView.frame = CGRectMake(0.0, 0.0, CGRectGetWidth(self.view.bounds), CGRectGetMinY(self.backgroundView.frame));
    stickerView.anchorX = self.appIconImageView.center.x;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    newsTableNarrowWidth = CGRectGetWidth(self.tableView.frame);
    [self applySmallDeviceHomeFramesIfNeeded];
    self.navigationController.title = NSLocalizedString(@"Home", @"Home");
    self.navigationItem.title = NSLocalizedString(@"Home", @"Home");
    self.welcomeLabel.text = NSLocalizedString(@"WelcomeToVeteris", @"WelcomeToVeteris");
    [self.welcomeLabel.text sizeWithFont:self.welcomeLabel.font minFontSize:10 actualFontSize:nil forWidth:self.welcomeLabel.frame.size.width lineBreakMode:NSLineBreakByWordWrapping];
    self.tableView.backgroundView = nil;
    self.tableView.layer.borderColor = [UIColor colorWithWhite:0.6 alpha:1].CGColor;
    self.tableView.layer.borderWidth = 1;
    self.tableView.layer.cornerRadius = 8;
    [self setupBottomBackgroundView];
    entries = nil;
    self.appIconImageView.userInteractionEnabled = YES;
    [self updateHomeIconBadgeVisibility];
    UITapGestureRecognizer *appIconTapRecognizer = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(shuffleBadgeFromHomeIconTap:)];
    [self.appIconImageView addGestureRecognizer:appIconTapRecognizer];
    UITapGestureRecognizer *stickerTapRecognizer = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(rearrangeStickersFromTap:)];
    stickerTapRecognizer.delegate = self;
    [self.view addGestureRecognizer:stickerTapRecognizer];
    [getDelegate().themeManager applyThemeToNavigationBar:self.navigationController.navigationBar];
    // Funny easter egg
    [self becomeFirstResponder];

    settingsButton = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Settings", nil) style:UIBarButtonItemStylePlain target:self action:@selector(showSettings)];
    self.navigationItem.leftBarButtonItem = settingsButton;
    if (!observing) {
        observing = YES;
        [self observeNotifications];
    }
}

- (void)observeNotifications
{
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reconfigure:) name:kPleaseReloadThemes object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(loadNews:) name:UIApplicationWillEnterForegroundNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(settingChanged:) name:kIASKAppSettingChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(homeBadgesChanged:) name:VeterisHomeBadgesDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(fireworksChanged:) name:VeterisNewYearFireworksDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(pauseSnow:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(resumeSnow:) name:UIApplicationWillEnterForegroundNotification object:nil];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    [self applySmallDeviceHomeFramesIfNeeded];
    if (self.view.snowView != nil && !CGSizeEqualToSize(self.view.snowView.frame.size, self.view.frame.size)) {
        [self.view makeItSnow];
    }
    [self layoutStickers];
    [self layoutNewsTable];
    [self layoutBackgroundGradients];
}

- (void)layoutNewsTable
{
    if (UI_USER_INTERFACE_IDIOM() != UIUserInterfaceIdiomPad) {
        return;
    }
    CGFloat viewWidth = CGRectGetWidth(self.view.bounds);
    CGRect frame = self.tableView.frame;
    if ([[NSUserDefaults standardUserDefaults] boolForKey:VeterisHomeWideNewsKey]) {
        CGFloat margin = (VeterisHomeDesignWidth - newsTableNarrowWidth) / 2.0;
        frame.origin.x = margin;
        frame.size.width = viewWidth - margin * 2.0;
    } else {
        frame.origin.x = floorf((viewWidth - newsTableNarrowWidth) / 2.0);
        frame.size.width = newsTableNarrowWidth;
    }
    BOOL widthChanged = CGRectGetWidth(frame) != CGRectGetWidth(self.tableView.frame);
    self.tableView.frame = frame;
    if (widthChanged) {
        [self.tableView reloadData];
    }
}

- (void)applySmallDeviceHomeFramesIfNeeded
{
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPhone && !isiPhone5) {
        self.appIconImageView.frame = CGRectMake(60, 20, 201, 251);
        self.badgeImageView.frame = CGRectMake(156, 21, 75, 64);
        return;
    }
    CGRect badgeFrame = self.badgeImageView.frame;
    badgeFrame.origin.x = CGRectGetMinX(self.appIconImageView.frame) + VeterisHomeBadgeOffsetX;
    badgeFrame.origin.y = CGRectGetMinY(self.appIconImageView.frame) + VeterisHomeBadgeOffsetY;
    self.badgeImageView.frame = badgeFrame;
}

- (void)layoutBackgroundGradients
{
    CGRect bounds = self.backgroundView.bounds;
    CGFloat designHeight = VeterisHomeDesignBackgroundHeight;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CALayer *layer in self.view.layer.sublayers) {
        if ([layer isKindOfClass:[CAGradientLayer class]]) {
            layer.frame = CGRectMake(0.0, 0.0, CGRectGetWidth(bounds), designHeight);
        }
    }
    for (CALayer *layer in self.backgroundView.layer.sublayers) {
        if ([layer isKindOfClass:[CAGradientLayer class]]) {
            CAGradientLayer *gradient = (CAGradientLayer *)layer;
            gradient.frame = bounds;
            CGFloat height = CGRectGetHeight(bounds);
            CGFloat bandEnd = height > 0.0 ? MIN(1.0, 0.2 * designHeight / height) : 0.2;
            gradient.locations = @[@0, @(bandEnd), @1];
        }
    }
    [CATransaction commit];
}

- (void)viewWillAppear:(BOOL)animated {
    [self applyRandomBadgeImage:YES];
    [self updateChristmasDecorationsRestartingSnow:YES];
    // Warn user if no internet
    Reachability *reachability = [Reachability reachabilityForInternetConnection];
    NetworkStatus status = [reachability currentReachabilityStatus];
    if (status == NotReachable) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"NoInternet", nil) message:NSLocalizedString(@"NoInternetMessage", nil) delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil, nil];
        [alert show];
    } else {
        [SVProgressHUD showWithStatus:NSLocalizedString(@"Loading", @"") maskType:SVProgressHUDMaskTypeBlack];
        [self loadNews:nil];
    }
    debugLog(@"Reachability: %lu", (long)status);
    [self setupTopBackgroundView:[getDelegate().themeManager homeShimmerColorForCurrentTheme]];
    // TEMP: changelog disabled
    // [VAPIHelper showWhatsNewIfNeeded];
    [super viewWillAppear:animated];
}

- (void)loadNews:(NSNotification *)notification {
    [VAPISS getContent:@"news" controller:self completion:^(NSData *data, NSError *error){
        if (error == nil) {
            entries = (NSArray *)(CFBridgingRelease(decode([data bytes], [data length], NewsResponse)));
            [self.tableView reloadData];
            [VeterisNewYearFireworks showAfterConnectingInView:getDelegate().window.rootViewController.view];
        }
        [SVProgressHUD dismiss];
    }];
}

- (void)showSettings {
    IASKAppSettingsViewController *appSettingsViewController = [[IASKAppSettingsViewController alloc] init];
    currentSettingsViewController = appSettingsViewController;
    maintainerTapCount = 0;
    appSettingsViewController.delegate = self;
    appSettingsViewController.showDoneButton = NO;
    appSettingsViewController.showCreditsFooter = NO;
    appSettingsViewController.title = NSLocalizedString(@"Settings", @"");
    appSettingsViewController.hiddenKeys = [self hiddenSettingsKeys];
    BOOL pad = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
    UINavigationController *navController;
    if (pad) {
        VeterisAppInfoSheetController *sheet = [[VeterisAppInfoSheetController alloc] initWithRootViewController:appSettingsViewController];
        sheet.modalPresentationStyle = UIModalPresentationFormSheet;
        __weak HomeViewController *weakSelf = self;
        sheet.closeHandler = ^{
            [weakSelf dismissSettingsAnimated];
        };
        navController = sheet;
    } else {
        navController = [[UINavigationController alloc] initWithRootViewController:appSettingsViewController];
    }
    navController.navigationBar.barStyle = UIBarStyleBlack;
    UIBarButtonItem *doneButton = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Done", nil) style:UIBarButtonItemStylePlain target:self action:@selector(dismissSettingsAnimated)];
    doneButton.style = UIBarButtonItemStyleBordered;
    appSettingsViewController.navigationItem.rightBarButtonItem = doneButton;
    [getDelegate().themeManager applyThemeToNavigationBar:navController.navigationBar];
    if (pad) {
        [getDelegate().window.rootViewController presentViewController:navController animated:YES completion:nil];
        return;
    }
    [UIView beginAnimations:nil context:nil];
    [UIView setAnimationDuration:0.75];
    [UIView setAnimationTransition:UIViewAnimationTransitionCurlUp forView:getDelegate().window cache:NO];
    UINavigationController *topNavController = (UINavigationController *)((UITabBarController *)getDelegate().window.rootViewController).selectedViewController;
    [topNavController presentViewController:navController animated:NO completion:nil];
    [UIView commitAnimations];
}

- (void)dismissSettingsAnimated {
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        [getDelegate().window.rootViewController dismissViewControllerAnimated:YES completion:nil];
    } else {
        [UIView beginAnimations:nil context:nil];
        [UIView setAnimationDuration:0.75];
        [UIView setAnimationTransition:UIViewAnimationTransitionCurlDown forView:getDelegate().window cache:NO];
        [getDelegate().window.rootViewController dismissViewControllerAnimated:NO completion:nil];
        [UIView commitAnimations];
    }
    currentSettingsViewController = nil;
    maintainerTapCount = 0;
    UINavigationController *topNavController = (UINavigationController *)((UITabBarController *)getDelegate().window.rootViewController).selectedViewController;
    [getDelegate().themeManager applyThemeToNavigationBar:topNavController.navigationBar];
    if ([getDelegate().themeManager deviceSupportsThemes]) {
        settingsButton.tintColor = [getDelegate().themeManager tintColorForCurrentTheme];
    }
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (NSSet *)hiddenSettingsKeys {
    NSMutableSet *hiddenKeys = [NSMutableSet set];
    if (![getDelegate().themeManager deviceSupportsThemes]) {
        [hiddenKeys addObject:@"theme_preference"];
        [hiddenKeys addObject:@"customization_title"];
    }
    if (UI_USER_INTERFACE_IDIOM() != UIUserInterfaceIdiomPad) {
        [hiddenKeys addObject:VeterisHomeWideNewsKey];
    }
    if (![self settingEnabledByDefault:VeterisChristmasEnabledKey]) {
        [hiddenKeys addObject:VeterisChristmasDetailsTitleKey];
        [hiddenKeys addObject:VeterisChristmasSnowfallKey];
        [hiddenKeys addObject:VeterisChristmasStickersKey];
    }
    if (![VAPIHelper isDevModeEnabled]) {
        [hiddenKeys addObject:VeterisDevSettingsTitleKey];
        [hiddenKeys addObject:VeterisDevSettingsMenuKey];
    }
    return hiddenKeys;
}

- (void)settingsViewControllerDidEnd:(IASKAppSettingsViewController *)sender {
    [self dismissSettingsAnimated];
}

- (void)settingsViewController:(IASKAppSettingsViewController *)sender buttonTappedForSpecifier:(IASKSpecifier *)specifier {
    if ([[specifier key] isEqualToString:VeterisResetSettingsKey]) {
        [VeterisResetController confirmReset:sender forKey:[specifier key]];
        return;
    }
    if (![[specifier key] isEqualToString:VeterisMaintainerSettingsKey]) {
        return;
    }
    maintainerTapCount++;
    if (maintainerTapCount >= 10) {
        maintainerTapCount = 0;
        [self showDevCodeAlert];
    }
}

- (void)showDevCodeAlert {
    UIAlertView *alertView = [[UIAlertView alloc] initWithTitle:@"Secret menu"
                                                        message:@"Enter your super secret code"
                                                       delegate:self
                                              cancelButtonTitle:NSLocalizedString(@"Cancel", nil)
                                              otherButtonTitles:NSLocalizedString(@"Ok", nil), nil];
    alertView.tag = VeterisDevCodeAlertTag;
    alertView.alertViewStyle = UIAlertViewStylePlainTextInput;
    UITextField *textField = [alertView textFieldAtIndex:0];
    textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    textField.autocorrectionType = UITextAutocorrectionTypeNo;
    textField.secureTextEntry = YES;
    [alertView show];
}

- (void)showSnowfallAlert {
    UIAlertView *alertView = [[UIAlertView alloc] initWithTitle:NSLocalizedStringWithDefaultValue(@"SnowfallAlertTitle", nil, [NSBundle mainBundle], @"Turn On Snowfall?", nil)
                                                        message:NSLocalizedStringWithDefaultValue(@"SnowfallAlertMessage", nil, [NSBundle mainBundle], @"Snowfall can make this device very slow while the Home tab is open.", nil)
                                                       delegate:self
                                              cancelButtonTitle:NSLocalizedString(@"Cancel", nil)
                                              otherButtonTitles:NSLocalizedStringWithDefaultValue(@"SnowfallAlertTurnOn", nil, [NSBundle mainBundle], @"Turn On", nil), nil];
    alertView.tag = VeterisSnowfallAlertTag;
    [alertView show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == VeterisSnowfallAlertTag) {
        if (buttonIndex == alertView.cancelButtonIndex) {
            [[NSUserDefaults standardUserDefaults] setBool:NO forKey:VeterisChristmasSnowfallKey];
        }
        [self updateChristmasDecorationsRestartingSnow:NO];
        return;
    }
    if (alertView.tag != VeterisDevCodeAlertTag || buttonIndex == alertView.cancelButtonIndex) {
        return;
    }
    NSString *code = [[alertView textFieldAtIndex:0] text];
    if ([code isEqualToString:VeterisDevSecretCode]) {
        [VAPIHelper setDevModeEnabled:YES];
        [VAPIHelper resetNetworkState];
        [currentSettingsViewController setHiddenKeys:[self hiddenSettingsKeys] animated:YES];
        [[[UIAlertView alloc] initWithTitle:@"Dev Mode"
                                    message:@"Enabled"
                                   delegate:nil
                          cancelButtonTitle:NSLocalizedString(@"Ok", nil)
                          otherButtonTitles:nil] show];
    } else {
        [[[UIAlertView alloc] initWithTitle:@"Dev Mode"
                                    message:@"Invalid code"
                                   delegate:nil
                          cancelButtonTitle:NSLocalizedString(@"Ok", nil)
                          otherButtonTitles:nil] show];
    }
}

- (void)reconfigure:(NSNotification *)notification {
    debugLog(@"Reloading theme for HomeViewController");
    [getDelegate().themeManager applyThemeToNavigationBar:self.navigationController.navigationBar];
    [self setupTopBackgroundView:[getDelegate().themeManager homeShimmerColorForCurrentTheme]];
}

- (void)settingChanged:(NSNotification *)notification {
    if ([[notification object] isEqualToString:VeterisHomeIconBadgeEnabledKey]) {
        if ([self homeIconBadgeEnabled]) {
            [self applyRandomBadgeImage:NO];
        } else {
            [self updateHomeIconBadgeVisibility];
        }
        return;
    }
    if ([[notification object] isEqualToString:VeterisHomeWideNewsKey]) {
        [self.view setNeedsLayout];
        return;
    }
    if ([[notification object] isEqualToString:VeterisChristmasEnabledKey]) {
        currentSettingsViewController.hiddenKeys = [self hiddenSettingsKeys];
    }
    if ([[notification object] isEqualToString:VeterisChristmasSnowfallKey] && [VeterisMemoryProfile isSmallMemoryDevice] && [self settingEnabledByDefault:VeterisChristmasSnowfallKey]) {
        [self showSnowfallAlert];
        return;
    }
    if ([@[VeterisChristmasEnabledKey, VeterisChristmasSnowfallKey, VeterisChristmasStickersKey] containsObject:[notification object]]) {
        [self updateChristmasDecorationsRestartingSnow:NO];
        return;
    }
    if ([[notification object] isEqualToString:VeterisLanguageOverrideKey]) {
        [VAPIHelper applyLanguageOverride];
        [[[UIAlertView alloc] initWithTitle:@"Language"
                                    message:@"Restart Veteris to reload all localized screens."
                                   delegate:nil
                          cancelButtonTitle:NSLocalizedString(@"Ok", nil)
                          otherButtonTitles:nil] show];
    }
}

- (void)motionBegan:(UIEventSubtype)motion withEvent:(UIEvent *)event
{
    [super motionBegan:motion withEvent:event];
    if(event.subtype == UIEventSubtypeMotionShake)
    {
        [self setupTopBackgroundView:[UIColor colorWithRed:arc4random_uniform(255)/255.0f green:arc4random_uniform(255)/255.0f blue:arc4random_uniform(255)/255.0f alpha:.7]];
    }
}

- (void)setupTopBackgroundView:(UIColor *)color {
    for (CALayer *layer in self.view.layer.sublayers) {
        if ([layer isKindOfClass:[CAGradientLayer class]]) {
            [layer removeFromSuperlayer];
            break;
        }
    }
    CAGradientLayer *gradient = [CAGradientLayer layer];
    gradient.frame = self.backgroundView.bounds;
    gradient.colors = @[
                        (id)[UIColor blackColor].CGColor,
                        (id)[UIColor blackColor].CGColor,
                        (id)color.CGColor,
                        ];
    gradient.locations = @[
                           @0,
                           @0.25,
                           @0.7
                           ];
    [self.view.layer insertSublayer:gradient atIndex:0];
    [self layoutBackgroundGradients];
    self.backgroundImage.image = [self imageWithColor:[UIColor blackColor] size:self.backgroundImage.bounds.size];
    self.backgroundImage.alpha = 0.06;
}

- (void)setupBottomBackgroundView {
    CAGradientLayer *gradient = [CAGradientLayer layer];
    gradient.frame = self.backgroundView.bounds;
    gradient.colors = @[
                        (id)[UIColor darkGrayColor].CGColor,
                        (id)[UIColor blackColor].CGColor,
                        (id)[UIColor blackColor].CGColor,
                        ];
    gradient.locations = @[
                           @0,
                           @0.2,
                           @1
                           ];
    [self.backgroundView.layer insertSublayer:gradient atIndex:0];
    [self layoutBackgroundGradients];
}

- (UIImage *)imageWithColor:(UIColor *)color size:(CGSize)size {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    [color setFill];
    UIRectFill(CGRectMake(0, 0, size.width, size.height));
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (BOOL)canBecomeFirstResponder
{
#ifdef DEBUG
    bool debug = true;
#else
    bool debug = false;
#endif
    return !debug;
}

#pragma mark UITableView Delegate Methods
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (entries == nil) {
        return 0;
    }
    debugLog(@"Returning %lu", (unsigned long)[entries count]);
    return [entries count];
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (entries == nil || indexPath.row >= [entries count]) {
        return 140.0f;
    }

    NewsPost *post = [entries objectAtIndex:indexPath.row];
    return [HomeTableViewCell heightForContentText:post.body tableWidth:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellIdentifier = @"HomeTableViewCell";
    HomeTableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellIdentifier];
    if (cell == nil) {
        cell = [[HomeTableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellIdentifier];
    }
    NewsPost *post = [entries objectAtIndex:indexPath.row];
    if (post != nil) {
        cell.headlineLabel.text = post.title;
        cell.dateLabel.text = post.date;
        cell.contentLabel.text = post.body;
        [cell setNeedsLayout];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    //Change the selected background view of the cell.
    NewsPost *post = [entries objectAtIndex:indexPath.row];
    if ([post.link length] > 0) {
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:((NewsPost*)[entries objectAtIndex:indexPath.row]).link]];
    } else {
        alert(NSLocalizedString(@"Oops", @""), NSLocalizedString(@"NoLink", @""), VAPIHelperErrorUnknown);
    }
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

/*
#pragma mark - Navigation

// In a storyboard-based application, you will often want to do a little preparation before navigation
- (void)prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender
{
    // Get the new view controller using [segue destinationViewController].
    // Pass the selected object to the new view controller.
}
*/

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)interfaceOrientation {
    return VeterisShouldAutorotateToInterfaceOrientation(interfaceOrientation);
}

@end
