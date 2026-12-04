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
        (id)[UIColor colorWithRed:0.05 green:1.00 blue:0.55 alpha:1.0].CGColor, // Neon Mint/Green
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

static void UpdateNeonBorderLayout(UIView *view) {
    CALayer *container = objc_getAssociatedObject(view, kAssistiveNeonContainerKey);
    CAGradientLayer *glowLayer = objc_getAssociatedObject(view, kAssistiveNeonGlowKey);
    CAGradientLayer *coreLayer = objc_getAssociatedObject(view, kAssistiveNeonCoreKey);
    if (!container || !glowLayer || !coreLayer) return;

    CGRect bounds = view.bounds;
    if (CGRectIsEmpty(bounds)) return;

    CGFloat cornerRadius = view.layer.cornerRadius > 0 ? view.layer.cornerRadius : (bounds.size.width * 0.24);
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
    if (!view) return;
    if (objc_getAssociatedObject(view, kAssistiveNeonContainerKey)) {
        UpdateNeonBorderLayout(view);
        return;
    }

    CGRect bounds = view.bounds;
    // Target the main floating AssistiveTouch orb (typically 48x48 to 80x80)
    if (bounds.size.width < 44 || bounds.size.width > 95) return;
    if (fabs(bounds.size.width - bounds.size.height) > 2.0) return;

    view.layer.masksToBounds = NO;

    CALayer *container = [CALayer layer];
    container.frame = bounds;
    container.zPosition = 999;

    // 1. Soft outer neon glow layer
    CAGradientLayer *glowLayer = [CAGradientLayer layer];
    glowLayer.colors = NeonRainbowColors(0);
    glowLayer.startPoint = CGPointMake(0.0, 0.0);
    glowLayer.endPoint = CGPointMake(1.0, 1.0);
    glowLayer.opacity = 0.55;

    CAShapeLayer *glowMask = [CAShapeLayer layer];
    glowMask.lineWidth = 6.0;
    glowMask.fillColor = [UIColor clearColor].CGColor;
    glowMask.strokeColor = [UIColor blackColor].CGColor;
    glowLayer.mask = glowMask;

    // 2. Crisp bright RGB neon core frame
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

    // Smooth continuous color shift animation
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
    if (!self.window) return;

    NSString *clsName = NSStringFromClass([self class]);
    // HNDView / HNDInnerView / HNDRockerButton are the AssistiveTouch views on iOS 14 - 16.7.16
    if ([clsName isEqualToString:@"HNDView"] || [clsName isEqualToString:@"HNDInnerView"]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            AttachNeonBorderToView(self);
        });
    }
}

- (void)layoutSubviews {
    %orig;
    if (objc_getAssociatedObject(self, kAssistiveNeonContainerKey)) {
        UpdateNeonBorderLayout(self);
    }
}

%end
