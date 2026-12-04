#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static void *kAssistiveNeonContainerKey = &kAssistiveNeonContainerKey;
static void *kAssistiveNeonGlowKey      = &kAssistiveNeonGlowKey;
static void *kAssistiveNeonCoreKey      = &kAssistiveNeonCoreKey;

static NSArray *NeonRainbowColors(NSInteger offset) {
    NSArray *base = @[
        (id)[UIColor colorWithRed:1.00 green:0.08 blue:0.45 alpha:1.0].CGColor, // Neon Pink
        (id)[UIColor colorWithRed:1.00 green:0.85 blue:0.05 alpha:1.0].CGColor, // Neon Yellow
        (id)[UIColor colorWithRed:0.05 green:1.00 blue:0.55 alpha:1.0].CGColor, // Neon Mint
        (id)[UIColor colorWithRed:0.05 green:0.75 blue:1.00 alpha:1.0].CGColor, // Neon Cyan
        (id)[UIColor colorWithRed:0.68 green:0.15 blue:1.00 alpha:1.0].CGColor  // Neon Purple
    ];
    NSMutableArray *shifted = [NSMutableArray arrayWithCapacity:base.count + 1];
    for (NSUInteger i = 0; i < base.count; i++) {
        [shifted addObject:base[(i + offset) % base.count]];
    }
    [shifted addObject:shifted[0]];
    return shifted;
}

static BOOL IsAssistiveTouchTargetView(UIView *view) {
    if (!view || !view.window || view.hidden || view.alpha < 0.05) return NO;

    CGRect bounds = view.bounds;
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;

    // Ignore tiny inner icons (< 42pt) and full-screen overlay windows (> 370pt)
    if (w < 42.0 || h < 42.0 || w > 370.0 || h > 370.0) return NO;
    // Both floating orb (~60x60) and expanded menu (~290x290) are roughly square
    if (fabs(w - h) > 15.0) return NO;

    // Prevent double-attaching on nested subviews inside an already-bordered container
    UIView *parent = view.superview;
    while (parent) {
        if (objc_getAssociatedObject(parent, kAssistiveNeonContainerKey)) return NO;
        parent = parent.superview;
    }

    NSString *clsName = NSStringFromClass([view class]);
    // Match AssistiveTouch orb, menu container, or backdrop visual effect view
    if ([clsName containsString:@"HNDRocker"] ||
        [clsName isEqualToString:@"HNDView"] ||
        [clsName containsString:@"HNDHand"] ||
        [clsName containsString:@"HNDMenu"] ||
        [view isKindOfClass:[UIVisualEffectView class]]) {
        return YES;
    }

    // Match the primary rounded square backdrop view (cornerRadius >= 12)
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

    if (w < 40.0 || h < 40.0 || w > 375.0 || h > 375.0) {
        container.hidden = YES;
        return;
    }
    container.hidden = NO;

    // Match view's actual cornerRadius (orb ~14-18pt, expanded menu ~28-38pt)
    CGFloat cornerRadius = view.layer.cornerRadius;
    if (cornerRadius <= 0.0) {
        cornerRadius = (w > 120.0) ? 32.0 : (w * 0.24);
    }

    CGFloat glowExpand = (w > 120.0) ? 6.0 : 5.0;
    CGRect glowBounds = CGRectInset(bounds, -glowExpand, -glowExpand);

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    container.frame = bounds;
    glowLayer.frame = glowBounds;
    coreLayer.frame = bounds;

    CAShapeLayer *glowMask = (CAShapeLayer *)glowLayer.mask;
    glowMask.frame = glowLayer.bounds;
    glowMask.lineWidth = (w > 120.0) ? 7.0 : 6.0;
    glowMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(glowLayer.bounds, 3.0, 3.0)
                                              cornerRadius:cornerRadius + 2.0].CGPath;

    CAShapeLayer *coreMask = (CAShapeLayer *)coreLayer.mask;
    coreMask.frame = coreLayer.bounds;
    coreMask.lineWidth = (w > 120.0) ? 3.5 : 3.0;
    coreMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(coreLayer.bounds, 1.5, 1.5)
                                              cornerRadius:cornerRadius].CGPath;

    [CATransaction commit];
}

static void ApplyClockwiseNeonAnimations(CAGradientLayer *layer, NSString *prefix) {
    // 3x faster duration (1.3s instead of 4.0s)
    CFTimeInterval duration = 1.3;

    // 1. Color shift animation
    CAKeyframeAnimation *colorAnim = [CAKeyframeAnimation animationWithKeyPath:@"colors"];
    colorAnim.values = @[
        NeonRainbowColors(0),
        NeonRainbowColors(1),
        NeonRainbowColors(2),
        NeonRainbowColors(3),
        NeonRainbowColors(4),
        NeonRainbowColors(0)
    ];
    colorAnim.duration = duration;
    colorAnim.repeatCount = HUGE_VALF;
    colorAnim.removedOnCompletion = NO;

    // 2. Clockwise running flow: Top-Left -> Top-Right -> Bottom-Right -> Bottom-Left -> Top-Left
    CAKeyframeAnimation *startAnim = [CAKeyframeAnimation animationWithKeyPath:@"startPoint"];
    startAnim.values = @[
        [NSValue valueWithCGPoint:CGPointMake(0.0, 0.0)], // Top-Left
        [NSValue valueWithCGPoint:CGPointMake(1.0, 0.0)], // Top-Right
        [NSValue valueWithCGPoint:CGPointMake(1.0, 1.0)], // Bottom-Right
        [NSValue valueWithCGPoint:CGPointMake(0.0, 1.0)], // Bottom-Left
        [NSValue valueWithCGPoint:CGPointMake(0.0, 0.0)]  // Top-Left
    ];
    startAnim.duration = duration;
    startAnim.repeatCount = HUGE_VALF;
    startAnim.removedOnCompletion = NO;

    CAKeyframeAnimation *endAnim = [CAKeyframeAnimation animationWithKeyPath:@"endPoint"];
    endAnim.values = @[
        [NSValue valueWithCGPoint:CGPointMake(1.0, 1.0)], // Bottom-Right
        [NSValue valueWithCGPoint:CGPointMake(0.0, 1.0)], // Bottom-Left
        [NSValue valueWithCGPoint:CGPointMake(0.0, 0.0)], // Top-Left
        [NSValue valueWithCGPoint:CGPointMake(1.0, 0.0)], // Top-Right
        [NSValue valueWithCGPoint:CGPointMake(1.0, 1.0)]  // Bottom-Right
    ];
    endAnim.duration = duration;
    endAnim.repeatCount = HUGE_VALF;
    endAnim.removedOnCompletion = NO;

    [layer addAnimation:colorAnim forKey:[prefix stringByAppendingString:@"Colors"]];
    [layer addAnimation:startAnim forKey:[prefix stringByAppendingString:@"Start"]];
    [layer addAnimation:endAnim forKey:[prefix stringByAppendingString:@"End"]];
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

    // 1. Outer soft neon glow
    CAGradientLayer *glowLayer = [CAGradientLayer layer];
    glowLayer.colors = NeonRainbowColors(0);
    glowLayer.startPoint = CGPointMake(0.0, 0.0);
    glowLayer.endPoint = CGPointMake(1.0, 1.0);
    glowLayer.opacity = 0.65;

    CAShapeLayer *glowMask = [CAShapeLayer layer];
    glowMask.lineWidth = 6.0;
    glowMask.fillColor = [UIColor clearColor].CGColor;
    glowMask.strokeColor = [UIColor blackColor].CGColor;
    glowLayer.mask = glowMask;

    // 2. Crisp inner RGB neon frame
    CAGradientLayer *coreLayer = [CAGradientLayer layer];
    coreLayer.colors = NeonRainbowColors(0);
    coreLayer.startPoint = CGPointMake(0.0, 0.0);
    coreLayer.endPoint = CGPointMake(1.0, 1.0);

    CAShapeLayer *coreMask = [CAShapeLayer layer];
    coreMask.lineWidth = 3.0;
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
    } else if (self.window) {
        AttachNeonBorderToView(self);
    }
}

%end
