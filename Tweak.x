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

static BOOL IsAssistiveTouchFloatingOrb(UIView *view) {
    if (!view || !view.window || view.hidden || view.alpha < 0.05) return NO;

    CGRect bounds = view.bounds;
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;

    // Floating AssistiveTouch orb is ~50x50 to 76x76 pts; expanded menu is > 250x250 pts
    if (w < 44.0 || w > 90.0 || h < 44.0 || h > 90.0) return NO;
    if (fabs(w - h) > 2.0) return NO;

    NSString *clsName = NSStringFromClass([view class]);
    // Match HNDRockerButton, HNDView, HNDHandView, or rounded container view inside assistivetouchd
    if ([clsName containsString:@"HNDRocker"] || [clsName isEqualToString:@"HNDView"] || [clsName containsString:@"HNDHand"]) {
        return YES;
    }

    // Fallback: match the primary rounded square backdrop view (cornerRadius >= 10) that doesn't already have a neon parent
    if (view.layer.cornerRadius >= 10.0) {
        UIView *parent = view.superview;
        while (parent) {
            if (objc_getAssociatedObject(parent, kAssistiveNeonContainerKey)) return NO;
            parent = parent.superview;
        }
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

    // Hide border temporarily if the view expands into the full 280x280 menu
    if (w > 95.0 || h > 95.0 || w < 40.0) {
        container.hidden = YES;
        return;
    }
    container.hidden = NO;

    CGFloat cornerRadius = view.layer.cornerRadius > 0 ? view.layer.cornerRadius : (w * 0.24);
    CGFloat glowExpand = 5.0;
    CGRect glowBounds = CGRectInset(bounds, -glowExpand, -glowExpand);

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    container.frame = bounds;
    glowLayer.frame = glowBounds;
    coreLayer.frame = bounds;

    CAShapeLayer *glowMask = (CAShapeLayer *)glowLayer.mask;
    glowMask.frame = glowLayer.bounds;
    glowMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(glowLayer.bounds, 3.0, 3.0)
                                              cornerRadius:cornerRadius + 2.0].CGPath;

    CAShapeLayer *coreMask = (CAShapeLayer *)coreLayer.mask;
    coreMask.frame = coreLayer.bounds;
    coreMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(coreLayer.bounds, 1.5, 1.5)
                                              cornerRadius:cornerRadius].CGPath;

    [CATransaction commit];
}

static void AttachNeonBorderToView(UIView *view) {
    if (objc_getAssociatedObject(view, kAssistiveNeonContainerKey)) {
        UpdateNeonBorderLayout(view);
        return;
    }
    if (!IsAssistiveTouchFloatingOrb(view)) return;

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

    CAKeyframeAnimation *colorAnim = [CAKeyframeAnimation animationWithKeyPath:@"colors"];
    colorAnim.values = @[
        NeonRainbowColors(0),
        NeonRainbowColors(1),
        NeonRainbowColors(2),
        NeonRainbowColors(3),
        NeonRainbowColors(4),
        NeonRainbowColors(0)
    ];
    colorAnim.duration = 4.0;
    colorAnim.repeatCount = HUGE_VALF;
    colorAnim.removedOnCompletion = NO;

    [glowLayer addAnimation:colorAnim forKey:@"neonGlowCycle"];
    [coreLayer addAnimation:colorAnim forKey:@"neonCoreCycle"];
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
