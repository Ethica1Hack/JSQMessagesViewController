//
//  Created by Jesse Squires
//  http://www.jessesquires.com
//
//
//  Documentation
//  http://cocoadocs.org/docsets/JSQMessagesViewController
//
//
//  GitHub
//  https://github.com/jessesquires/JSQMessagesViewController
//
//
//  License
//  Copyright (c) 2014 Jesse Squires
//  Released under an MIT license: http://opensource.org/licenses/MIT
//

#import "UIImage+JSQMessages.h"

#import "NSBundle+JSQMessages.h"


@implementation UIImage (JSQMessages)

- (UIImage *)jsq_imageMaskedWithColor:(UIColor *)maskColor
{
    NSParameterAssert(maskColor != nil);
    
    CGRect imageRect = CGRectMake(0.0f, 0.0f, self.size.width, self.size.height);
    if (CGRectIsEmpty(imageRect) || !maskColor) { return nil; }
    if (!self.CGImage) {
        return [self imageWithTintColor:maskColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    }
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.scale = self.scale;
    format.opaque = NO;
    format.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:imageRect.size format:format];
    UIImage *newImage = [renderer imageWithActions:^(UIGraphicsImageRendererContext *rendererContext) {
        CGContextRef context = rendererContext.CGContext;
        CGContextScaleCTM(context, 1.0f, -1.0f);
        CGContextTranslateCTM(context, 0.0f, -(imageRect.size.height));
        
        CGContextClipToMask(context, imageRect, self.CGImage);
        CGContextSetFillColorWithColor(context, maskColor.CGColor);
        CGContextFillRect(context, imageRect);
    }];

    return newImage;
}

+ (UIImage *)jsq_bubbleImageFromBundleWithName:(NSString *)name
{
    NSBundle *bundle = [NSBundle jsq_messagesAssetBundle];
    NSString *path = [bundle pathForResource:name ofType:@"png" inDirectory:@"Images"];
    return [UIImage imageWithContentsOfFile:path];
}

+ (UIImage *)jsq_bubbleRegularImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"bubble_regular"];
}

+ (UIImage *)jsq_bubbleRegularTaillessImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"bubble_tailless"];
}

+ (UIImage *)jsq_bubbleRegularStrokedImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"bubble_stroked"];
}

+ (UIImage *)jsq_bubbleRegularStrokedTaillessImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"bubble_stroked_tailless"];
}

//+ (UIImage *)jsq_bubbleCompactImage
//{
//    return [UIImage jsq_bubbleImageFromBundleWithName:@"bubble_min"];
//}

+ (UIImage *)jsq_bubbleCompactImage
{
    CGSize size = CGSizeMake(40, 28);

    CGFloat cornerRadius = 2.5;
    CGFloat stripeWidth = 2.77;

    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGContextClearRect(ctx, CGRectMake(0, 0, size.width, size.height));

    // 1️⃣ Bubble body (alpha 0.3)
    UIBezierPath *bubblePath =
        [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height)
                                   cornerRadius:cornerRadius];

    [[UIColor colorWithWhite:1.0 alpha:0.33] setFill];
    [bubblePath fill];

    // 2️⃣ Stripe (alpha 1.0) — RIGHT side (outgoing base)
    CGRect stripeRect = CGRectMake(size.width - stripeWidth,
                                   0,
                                   stripeWidth,
                                   size.height);

    [[UIColor colorWithWhite:1.0 alpha:1.0] setFill];
    CGContextFillRect(ctx, stripeRect);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    // 3️⃣ Stretch safely
    UIEdgeInsets insets = UIEdgeInsetsMake(
        size.height / 2,
        size.width / 2,
        size.height / 2,
        stripeWidth
    );

    return [img resizableImageWithCapInsets:insets
                              resizingMode:UIImageResizingModeStretch];
}

+ (UIImage *)jsq_solidBubbleImage
{
    CGSize size = CGSizeMake(40, 28);
    CGFloat cornerRadius = 2.5;
    CGFloat stripeWidth = 2.77;

    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    // Full bubble rectangle
    UIBezierPath *bubblePath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,size.width,size.height)
                                                          cornerRadius:cornerRadius];
    [[UIColor colorWithRed:27.0/255.0 green:27.0/255.0 blue:27.0/255.0 alpha:1.0] setFill];
    [bubblePath fill];

    // Optional stripe
    CGRect stripeRect = CGRectMake(size.width - stripeWidth, 0, stripeWidth, size.height);
    [[UIColor whiteColor] setFill];
    CGContextFillRect(ctx, stripeRect);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    // Stretch safely
    UIEdgeInsets insets = UIEdgeInsetsMake(cornerRadius, cornerRadius, cornerRadius, stripeWidth);
    return [img resizableImageWithCapInsets:insets resizingMode:UIImageResizingModeStretch];
}

+ (UIImage *)jsq_bubbleCompactTaillessImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"bubble_min_tailless"];
}

+ (UIImage *)jsq_defaultAccessoryImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"clip"];
}

+ (UIImage *)jsq_defaultTypingIndicatorImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"typing"];
}

+ (UIImage *)jsq_defaultPlayImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"play"];
}

+ (UIImage *)jsq_defaultPauseImage
{
    return [UIImage jsq_bubbleImageFromBundleWithName:@"pause"];
}

@end
