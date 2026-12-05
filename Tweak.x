#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <notify.h>

static void *kAssistiveNeonContainerKey = &kAssistiveNeonContainerKey;
static void *kAssistiveNeonGlowKey      = &kAssistiveNeonGlowKey;
static void *kAssistiveNeonCoreKey      = &kAssistiveNeonCoreKey;

// Preferences state
static BOOL kEnabled = YES;
static BOOL kShowOnMenu = YES;
static BOOL kIdleDimming = YES;
static CGFloat kSpeedMultiplier = 3.0;
static CGFloat kBorderWidth = 3.0;
static CGFloat kGlowIntensity = 0.65;
static NSInteger kThemeIndex = 0; // 0: Rainbow, 1: Cyberpunk, 2: Fire, 3: Toxic

static void LoadPreferences(void) {
    NSArray *paths = @[
        @"/var/jb/var/mobile/Library/Preferences/com.dev.assistiveneonrgb.plist",
        @"/var/mobile/Library/Preferences/com.dev.assistiveneonrgb.plist"
    ];
    NSDictionary *prefs = nil;
    for (NSString *path in paths) {
        if ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
            prefs = [NSDictionary dictionaryWithContentsOfFile:path];
            if (prefs) break;
        }
    }

    kEnabled         = prefs[@"enabled"] ? [prefs[@"enabled"] boolValue] : YES;
    kShowOnMenu      = prefs[@"showOnMenu"] ? [prefs[@"showOnMenu"] boolValue] : YES;
    kIdleDimming     = prefs[@"idleDimming"] ? [prefs[@"idleDimming"] boolValue] : YES;
    kSpeedMultiplier = prefs[@"speed"] ? [prefs[@"speed"] floatValue] : 3.0;
    kBorderWidth     = prefs[@"borderWidth"] ? [prefs[@"borderWidth"] floatValue] : 3.0;
    kGlowIntensity   = prefs[@"glowIntensity"] ? [prefs[@"glowIntensity"] floatValue] : 0.65;
    kThemeIndex      = prefs[@"theme"] ? [prefs[@"theme"] integerValue] : 0;

    if (kSpeedMultiplier < 0.5) kSpeedMultiplier = 0.5;
    if (kBorderWidth < 1.0) kBorderWidth = 1.0;
}

static NSArray *ThemeColors(NSInteger offset) {
    NSArray *base = nil;
    switch (kThemeIndex) {
        case 1: // Cyberpunk (Cyan / Purple / Magenta)
            base = @[
                (id)[UIColor colorWithRed:0.00 green:0.95 blue:1.00 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.45 green:0.15 blue:1.00 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:1.00 green:0.05 blue:0.65 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.20 green:0.55 blue:1.00 alpha:1.0].CGColor
            ];
            break;
        case 2: // Fire (Red / Orange / Gold)
            base = @[
                (id)[UIColor colorWithRed:1.00 green:0.08 blue:0.12 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:1.00 green:0.45 blue:0.00 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:1.00 green:0.88 blue:0.05 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:1.00 green:0.25 blue:0.05 alpha:1.0].CGColor
            ];
            break;
        case 3: // Toxic (Emerald / Lime / Cyan)
            base = @[
                (id)[UIColor colorWithRed:0.05 green:1.00 blue:0.40 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.65 green:1.00 blue:0.05 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.00 green:0.90 blue:0.85 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.10 green:0.85 blue:0.30 alpha:1.0].CGColor
            ];
            break;
        default: // Full RGB Rainbow
            base = @[
                (id)[UIColor colorWithRed:1.00 green:0.08 blue:0.45 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:1.00 green:0.85 blue:0.05 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.05 green:1.00 blue:0.55 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.05 green:0.75 blue:1.00 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.68 green:0.15 blue:1.00 alpha:1.0].CGColor
            ];
            break;
    }

    NSMutableArray *shifted = [NSMutableArray arrayWithCapacity:base.count + 1];
    for (NSUInteger i = 0; i < base.count; i++) {
        [shifted addObject:base[(i + offset) % base.count]];
    }
    [shifted addObject:shifted[0]];
    return shifted;
}

static BOOL IsAssistiveTouchTargetView(UIView *view) {
    if (!kEnabled || !view || !view.window || view.hidden || view.alpha < 0.05) return NO;

    CGRect bounds = view.bounds;
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;

    if (w < 42.0 || h < 42.0 || w > 370.0 || h > 370.0) return NO;
    if (fabs(w - h) > 15.0) return NO;

    UIView *parent = view.superview;
    while (parent) {
        if (objc_getAssociatedObject(parent, kAssistiveNeonContainerKey)) return NO;
        parent = parent.superview;
    }

    NSString *clsName = NSStringFromClass([view class]);
    if ([clsName containsString:@"HNDRocker"] ||
        [clsName isEqualToString:@"HNDView"] ||
        [clsName containsString:@"HNDHand"] ||
        [clsName containsString:@"HNDMenu"] ||
        [view isKindOfClass:[UIVisualEffectView class]]) {
        return YES;
    }

    if (view.layer.cornerRadius >= 12.0) {
        return YES;
    }

    return NO;
}

static void UpdateNeonBorderLayout(UIView *view) {
    CALayer *container = objc_getAssociatedObject(view, kAssistiveNeonContainerKey);
    CAGradientLayer *glowLayer = objc_getAssociatedObject(view, kAssistiveNeonGlowKey);
    CAGradientLayer *coreLayer = objc_getAssociatedObject(view, kAssistiveNeonCoreKey);
    if (!container || !glowLayer || !coreLayer) return;

    CGRect bounds = view.bounds;
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;
    BOOL isExpandedMenu = (w > 120.0);

    if (!kEnabled || w < 40.0 || h < 40.0 || w > 375.0 || h > 375.0 || (isExpandedMenu && !kShowOnMenu)) {
        container.hidden = YES;
        return;
    }
    container.hidden = NO;

    CGFloat cornerRadius = view.layer.cornerRadius;
    if (cornerRadius <= 0.0) {
        cornerRadius = isExpandedMenu ? 32.0 : (w * 0.24);
    }

    CGFloat glowExpand = isExpandedMenu ? 6.0 : 5.0;
    CGRect glowBounds = CGRectInset(bounds, -glowExpand, -glowExpand);

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    container.frame = bounds;
    glowLayer.frame = glowBounds;
    glowLayer.opacity = kGlowIntensity;
    coreLayer.frame = bounds;

    CAShapeLayer *glowMask = (CAShapeLayer *)glowLayer.mask;
    glowMask.frame = glowLayer.bounds;
    glowMask.lineWidth = kBorderWidth * 2.0;
    glowMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(glowLayer.bounds, 3.0, 3.0)
                                              cornerRadius:cornerRadius + 2.0].CGPath;

    CAShapeLayer *coreMask = (CAShapeLayer *)coreLayer.mask;
    coreMask.frame = coreLayer.bounds;
    coreMask.lineWidth = kBorderWidth;
    coreMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(coreLayer.bounds, 1.5, 1.5)
                                              cornerRadius:cornerRadius].CGPath;

    [CATransaction commit];
}

static void ApplyClockwiseNeonAnimations(CAGradientLayer *layer, NSString *prefix) {
    [layer removeAllAnimations];
    CFTimeInterval duration = 4.0 / kSpeedMultiplier;

    CAKeyframeAnimation *colorAnim = [CAKeyframeAnimation animationWithKeyPath:@"colors"];
    colorAnim.values = @[
        ThemeColors(0),
        ThemeColors(1),
        ThemeColors(2),
        ThemeColors(3),
        ThemeColors(0)
    ];
    colorAnim.duration = duration;
    colorAnim.repeatCount = HUGE_VALF;
    colorAnim.removedOnCompletion = NO;

    CAKeyframeAnimation *startAnim = [CAKeyframeAnimation animationWithKeyPath:@"startPoint"];
    startAnim.values = @[
        [NSValue valueWithCGPoint:CGPointMake(0.0, 0.0)],
        [NSValue valueWithCGPoint:CGPointMake(1.0, 0.0)],
        [NSValue valueWithCGPoint:CGPointMake(1.0, 1.0)],
        [NSValue valueWithCGPoint:CGPointMake(0.0, 1.0)],
        [NSValue valueWithCGPoint:CGPointMake(0.0, 0.0)]
    ];
    startAnim.duration = duration;
    startAnim.repeatCount = HUGE_VALF;
    startAnim.removedOnCompletion = NO;

    CAKeyframeAnimation *endAnim = [CAKeyframeAnimation animationWithKeyPath:@"endPoint"];
    endAnim.values = @[
        [NSValue valueWithCGPoint:CGPointMake(1.0, 1.0)],
        [NSValue valueWithCGPoint:CGPointMake(0.0, 1.0)],
        [NSValue valueWithCGPoint:CGPointMake(0.0, 0.0)],
        [NSValue valueWithCGPoint:CGPointMake(1.0, 0.0)],
        [NSValue valueWithCGPoint:CGPointMake(1.0, 1.0)]
    ];
    endAnim.duration = duration;
    endAnim.repeatCount = HUGE_VALF;
    endAnim.removedOnCompletion = NO;

    [layer addAnimation:colorAnim forKey:[prefix stringByAppendingString:@"Colors"]];
    [layer addAnimation:startAnim forKey:[prefix stringByAppendingString:@"Start"]];
    [layer addAnimation:endAnim forKey:[prefix stringByAppendingString:@"End"]];
}

static void ScheduleIdleDimming(UIView *view) {
    CALayer *container = objc_getAssociatedObject(view, kAssistiveNeonContainerKey);
    if (!container) return;

    [NSObject cancelPreviousPerformRequestsWithTarget:container selector:@selector(setOpacity:) object:nil];
    container.opacity = 1.0;

    if (kIdleDimming && view.bounds.size.width <= 120.0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (kIdleDimming && view.bounds.size.width <= 120.0) {
                [CATransaction begin];
                [CATransaction setAnimationDuration:0.6];
                container.opacity = 0.42;
                [CATransaction commit];
            }
        });
    }
}

static void AttachNeonBorderToView(UIView *view) {
    if (objc_getAssociatedObject(view, kAssistiveNeonContainerKey)) {
        UpdateNeonBorderLayout(view);
        return;
    }
    if (!IsAssistiveTouchTargetView(view)) return;

    view.layer.masksToBounds = NO;

    CALayer *container = [CALayer layer];
    container.frame = view.bounds;
    container.zPosition = 9999;

    CAGradientLayer *glowLayer = [CAGradientLayer layer];
    glowLayer.colors = ThemeColors(0);
    glowLayer.startPoint = CGPointMake(0.0, 0.0);
    glowLayer.endPoint = CGPointMake(1.0, 1.0);
    glowLayer.opacity = kGlowIntensity;

    CAShapeLayer *glowMask = [CAShapeLayer layer];
    glowMask.fillColor = [UIColor clearColor].CGColor;
    glowMask.strokeColor = [UIColor blackColor].CGColor;
    glowLayer.mask = glowMask;

    CAGradientLayer *coreLayer = [CAGradientLayer layer];
    coreLayer.colors = ThemeColors(0);
    coreLayer.startPoint = CGPointMake(0.0, 0.0);
    coreLayer.endPoint = CGPointMake(1.0, 1.0);

    CAShapeLayer *coreMask = [CAShapeLayer layer];
    coreMask.fillColor = [UIColor clearColor].CGColor;
    coreMask.strokeColor = [UIColor blackColor].CGColor;
    coreLayer.mask = coreMask;

    [container addSublayer:glowLayer];
    [container addSublayer:coreLayer];
    [view.layer addSublayer:container];

    objc_setAssociatedObject(view, kAssistiveNeonContainerKey, container, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(view, kAssistiveNeonGlowKey, glowLayer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(view, kAssistiveNeonCoreKey, coreLayer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UpdateNeonBorderLayout(view);
    ApplyClockwiseNeonAnimations(glowLayer, @"neonGlow");
    ApplyClockwiseNeonAnimations(coreLayer, @"neonCore");
    ScheduleIdleDimming(view);
}

%hook UIView

- (void)didMoveToWindow {
    %orig;
    if (self.window) {
        dispatch_async(dispatch_get_main_queue(), ^{
            AttachNeonBorderToView(self);
        });
    }
}

- (void)layoutSubviews {
    %orig;
    if (objc_getAssociatedObject(self, kAssistiveNeonContainerKey)) {
        UpdateNeonBorderLayout(self);
        ScheduleIdleDimming(self);
    } else if (self.window) {
        AttachNeonBorderToView(self);
    }
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    if (objc_getAssociatedObject(self, kAssistiveNeonContainerKey)) {
        ScheduleIdleDimming(self);
    }
}

%end

%ctor {
    LoadPreferences();
    int token = 0;
    notify_register_dispatch("com.dev.assistiveneonrgb/reload", &token, dispatch_get_main_queue(), ^(int t) {
        LoadPreferences();
        exit(0);
    });
}
