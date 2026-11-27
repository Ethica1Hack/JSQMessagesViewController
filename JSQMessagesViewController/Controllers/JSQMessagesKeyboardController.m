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
//
//  Ideas for keyboard controller taken from Daniel Amitay
//  DAKeyboardControl
//  https://github.com/danielamitay/DAKeyboardControl
//

#import "JSQMessagesKeyboardController.h"

#import "UIDevice+JSQMessages.h"
#import <math.h>


NSString * const JSQMessagesKeyboardControllerNotificationKeyboardDidChangeFrame = @"JSQMessagesKeyboardControllerNotificationKeyboardDidChangeFrame";
NSString * const JSQMessagesKeyboardControllerUserInfoKeyKeyboardDidChangeFrame = @"JSQMessagesKeyboardControllerUserInfoKeyKeyboardDidChangeFrame";

static void * kJSQMessagesKeyboardControllerKeyValueObservingContext = &kJSQMessagesKeyboardControllerKeyValueObservingContext;

typedef void (^JSQAnimationCompletionBlock)(BOOL finished);



// The guide resizes this transparent view throughout interactive keyboard dismissal.
@interface JSQKeyboardTrackingView : UIView
@property (copy, nonatomic) void (^layoutChanged)(void);
@end

@implementation JSQKeyboardTrackingView
- (void)layoutSubviews
{
    [super layoutSubviews];
    if (self.layoutChanged) {
        self.layoutChanged();
    }
}
@end

@interface JSQMessagesKeyboardController () <UIGestureRecognizerDelegate>

@property (assign, nonatomic) BOOL jsq_isObserving;
@property (assign, nonatomic) BOOL panTargetAdded;
@property (strong, nonatomic) UIView *keyboardView;
@property (strong, nonatomic) JSQKeyboardTrackingView *trackingView;
@property (assign, nonatomic) CGRect notificationFrame;
@property (assign, nonatomic) CGRect reportedFrame;
@property (assign, nonatomic) BOOL listeningForKeyboard;

@end



@implementation JSQMessagesKeyboardController

#pragma mark - Initialization

- (instancetype)initWithTextView:(UITextView *)textView
                     contextView:(UIView *)contextView
            panGestureRecognizer:(UIPanGestureRecognizer *)panGestureRecognizer
                        delegate:(id<JSQMessagesKeyboardControllerDelegate>)delegate

{
    NSParameterAssert(textView != nil);
    NSParameterAssert(contextView != nil);
    NSParameterAssert(panGestureRecognizer != nil);

    self = [super init];
    if (self) {
        _textView = textView;
        _contextView = contextView;
        _panGestureRecognizer = panGestureRecognizer;
        _delegate = delegate;
        _jsq_isObserving = NO;
        _notificationFrame = CGRectNull;
        _reportedFrame = CGRectNull;
    }
    return self;
}

- (void)dealloc
{
    [self endListeningForKeyboard];
    [self jsq_removeKeyboardFrameObserver];
    [self jsq_unregisterForNotifications];
    _panGestureRecognizer = nil;
    _delegate = nil;
}

#pragma mark - Setters

- (void)setKeyboardTriggerPoint:(CGPoint)keyboardTriggerPoint
{
    _keyboardTriggerPoint = keyboardTriggerPoint;
    // The trigger distance belongs to JSQ's drag handler. The app owns the keyboard guide's touch area.
}

- (void)setKeyboardView:(UIView *)keyboardView
{
    if (_keyboardView) {
        [self jsq_removeKeyboardFrameObserver];
    }

    _keyboardView = keyboardView;

    if (keyboardView && !_jsq_isObserving) {
        [_keyboardView addObserver:self
                        forKeyPath:@"frame"
                           options:(NSKeyValueObservingOptionOld | NSKeyValueObservingOptionNew)
                           context:kJSQMessagesKeyboardControllerKeyValueObservingContext];

        _jsq_isObserving = YES;
    }
}

#pragma mark - Getters

- (BOOL)keyboardIsVisible
{
    if (@available(iOS 18.0, *)) {
        return !CGRectIsNull(self.reportedFrame);
    }
    return self.keyboardView != nil;
}

- (CGRect)currentKeyboardFrame
{
    if (!self.keyboardIsVisible) {
        return CGRectNull;
    }

    if (@available(iOS 18.0, *)) {
        return self.reportedFrame;
    }
    return self.keyboardView.frame;
}

#pragma mark - Keyboard controller

- (void)beginListeningForKeyboard
{
    if (@available(iOS 18.0, *)) {
        if (self.listeningForKeyboard || !self.contextView) {
            return;
        }
        self.listeningForKeyboard = YES;
        [self jsq_registerForNotifications];
        if (self.textView.isFirstResponder && self.contextView.window) {
            [self jsq_installKeyboardTracker];
        }
        return;
    }
    if (self.textView.inputAccessoryView == nil) {
        self.textView.inputAccessoryView = [[UIView alloc] init];
    }

    [self jsq_registerForNotifications];
}

- (void)endListeningForKeyboard
{
    self.listeningForKeyboard = NO;
    [self jsq_unregisterForNotifications];
    [self jsq_setDismissPanActive:NO];
    if (@available(iOS 18.0, *)) {
        [self jsq_removeKeyboardTracker];
        self.notificationFrame = CGRectNull;
        self.reportedFrame = CGRectNull;
    }

    [self jsq_setKeyboardViewHidden:NO];
    self.keyboardView = nil;
}

- (void)jsq_installKeyboardTracker
{
    if (self.trackingView) {
        return;
    }
    UIView *context = self.contextView;
    JSQKeyboardTrackingView *tracker = [[JSQKeyboardTrackingView alloc] init];
    tracker.userInteractionEnabled = NO;
    tracker.accessibilityElementsHidden = YES;
    tracker.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    tracker.layoutChanged = ^{
        [weakSelf jsq_keyboardGuideDidLayout];
    };
    self.trackingView = tracker;
    [context insertSubview:tracker atIndex:0];
    UIKeyboardLayoutGuide *guide = context.keyboardLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [tracker.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor],
        [tracker.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor],
        [tracker.topAnchor constraintEqualToAnchor:guide.topAnchor],
        [tracker.bottomAnchor constraintEqualToAnchor:context.bottomAnchor]
    ]];
}

- (void)jsq_removeKeyboardTracker
{
    self.trackingView.layoutChanged = nil;
    [self.trackingView removeFromSuperview];
    self.trackingView = nil;
}

- (void)jsq_setDismissPanActive:(BOOL)active
{
    if (active == self.panTargetAdded) {
        return;
    }
    SEL action = @selector(jsq_handlePanGestureRecognizer:);
    if (active) {
        [self.panGestureRecognizer addTarget:self action:action];
    } else {
        [self.panGestureRecognizer removeTarget:self action:action];
    }
    self.panTargetAdded = active;
}

#pragma mark - Notifications

- (void)jsq_registerForNotifications
{
    [self jsq_unregisterForNotifications];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(jsq_didReceiveKeyboardDidShowNotification:)
                                                 name:UIKeyboardDidShowNotification
                                               object:nil];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(jsq_didReceiveKeyboardWillChangeFrameNotification:)
                                                 name:UIKeyboardWillChangeFrameNotification
                                               object:nil];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(jsq_didReceiveKeyboardDidHideNotification:)
                                                 name:UIKeyboardDidHideNotification
                                               object:nil];
}

- (void)jsq_didReceiveKeyboardDidHideNotification:(NSNotification *)notification
{
    if (@available(iOS 18.0, *)) {
        [self jsq_handleKeyboardNotification:notification completion:nil];
        return;
    }
    self.keyboardView = nil;

    [self jsq_handleKeyboardNotification:notification completion:^(BOOL finished) {
        [self.panGestureRecognizer removeTarget:self action:@selector(jsq_handlePanGestureRecognizer:)];
        self.panTargetAdded = NO; // flag to prevent duplicate targets
    }];
}

- (void)jsq_unregisterForNotifications
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIView *)jsq_keyboardHostView
{
    if (@available(iOS 18.0, *)) {
        return nil;
    }
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) {
                continue;
            }
            
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            
            for (UIWindow *window in windowScene.windows) {
                for (UIView *view in window.subviews) {
                    NSString *viewName = NSStringFromClass([view class]);
                    
                    if ([viewName containsString:@"UIInputSetContainerView"]) {
                        for (UIView *host in view.subviews) {
                            if ([NSStringFromClass([host class]) containsString:@"UIInputSetHostView"]) {
                                return host;
                            }
                        }
                    }
                }
            }
        }
    } else {
        // Fallback on earlier versions
    }

    return self.textView.inputAccessoryView.superview;
}

- (void)jsq_didReceiveKeyboardDidShowNotification:(NSNotification *)notification
{
    if (@available(iOS 18.0, *)) {
        [self jsq_handleKeyboardNotification:notification completion:nil];
        return;
    }
    // 1️⃣ Get the keyboard view safely
    UIView *keyboardViewProxy = [self jsq_keyboardHostView];
    self.keyboardView = keyboardViewProxy;

    // 2️⃣ Make sure the keyboard is visible
    [self jsq_setKeyboardViewHidden:NO];

    // 3️⃣ Add pan gesture target only once
    [self jsq_handleKeyboardNotification:notification completion:^(BOOL finished) {
        if (!self.panTargetAdded) {
            [self.panGestureRecognizer addTarget:self action:@selector(jsq_handlePanGestureRecognizer:)];
            self.panTargetAdded = YES; // mark it added
        }
    }];
}

- (void)jsq_didReceiveKeyboardWillChangeFrameNotification:(NSNotification *)notification
{
    [self jsq_handleKeyboardNotification:notification completion:nil];
}

- (void)jsq_handleKeyboardNotification:(NSNotification *)notification
                             completion:(JSQAnimationCompletionBlock)completion
{
    NSDictionary *userInfo = notification.userInfo;

    NSValue *frameValue = userInfo[UIKeyboardFrameEndUserInfoKey];
    CGRect keyboardEndFrame = frameValue ? frameValue.CGRectValue : CGRectNull;

    NSTimeInterval duration =
        [userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];

    UIViewAnimationCurve curve =
        [userInfo[UIKeyboardAnimationCurveUserInfoKey] integerValue];

    UIViewAnimationOptions options = (curve << 16) | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction;

    CGRect keyboardEndFrameConverted;
    if (@available(iOS 18.0, *)) {
        UIWindow *window = self.contextView.window;
        UIScreen *screen = window.windowScene.screen ?: window.screen;
        BOOL hiding = [notification.name isEqualToString:UIKeyboardDidHideNotification];
        if ((!hiding && CGRectIsNull(keyboardEndFrame)) || !screen || !self.listeningForKeyboard ||
            (notification.object && notification.object != screen) ||
            (!self.textView.isFirstResponder && CGRectIsNull(self.reportedFrame) && !(hiding && self.trackingView))) {
            return;
        }
        if (CGRectIsNull(keyboardEndFrame)) {
            // Hide can arrive without an end-frame. Still release the pan target and reset the toolbar.
            keyboardEndFrameConverted = self.contextView.bounds;
            keyboardEndFrameConverted.origin.y = CGRectGetMaxY(self.contextView.bounds);
            keyboardEndFrameConverted.size.height = 0.0;
        } else {
            keyboardEndFrameConverted = [self.contextView convertRect:keyboardEndFrame fromCoordinateSpace:screen.coordinateSpace];
        }
        self.notificationFrame = hiding ? CGRectNull : keyboardEndFrameConverted;
        self.reportedFrame = !hiding && CGRectIntersectsRect(self.contextView.bounds, keyboardEndFrameConverted)
            ? keyboardEndFrameConverted : CGRectNull;
        if (self.textView.isFirstResponder && !CGRectIsNull(self.reportedFrame)) {
            [self jsq_installKeyboardTracker];
        }
        [self jsq_setDismissPanActive:self.textView.isFirstResponder && !CGRectIsNull(self.reportedFrame)];
        if (hiding) {
            [self jsq_removeKeyboardTracker];
        }
    } else {
        if (CGRectIsNull(keyboardEndFrame)) {
            return;
        }
        keyboardEndFrameConverted = [self.contextView convertRect:keyboardEndFrame fromView:nil];
    }

    [UIView animateWithDuration:duration
                          delay:0
                        options:options
                     animations:^{
        [self jsq_notifyKeyboardFrameNotificationForFrame:keyboardEndFrameConverted];
    }
                     completion:^(BOOL finished) {
        if (completion) {
            completion(finished);
        }
    }];
}

#pragma mark - Utilities

- (void)jsq_keyboardGuideDidLayout
{
    UIView *context = self.contextView;
    if (!context.window || (!self.textView.isFirstResponder && CGRectIsNull(self.reportedFrame))) {
        return;
    }

    // Notifications retain the full keyboard dimensions. The guide supplies its moving top edge.
    CGRect frame = self.notificationFrame;
    CGFloat bottom = CGRectGetMaxY(context.bounds);
    CGFloat restingTop = bottom - context.safeAreaInsets.bottom;
    CGFloat guideTop = CGRectGetMinY(self.trackingView.frame);
    if (!CGRectIsNull(frame) && (CGRectGetMaxY(frame) < restingTop || CGRectGetMinY(frame) >= bottom)) {
        return; // Floating or fully dismissed keyboards are described by their notifications.
    }
    if (CGRectIsNull(frame)) {
        if (!self.textView.isFirstResponder || guideTop >= restingTop) {
            return;
        }
        frame = self.trackingView.frame;
    }
    frame.origin.y = guideTop >= restingTop ? bottom : guideTop;
    CGRect visibleFrame = frame.origin.y < bottom ? frame : CGRectNull;
    if (!CGRectEqualToRect(visibleFrame, self.reportedFrame)) {
        self.reportedFrame = visibleFrame;
        [self jsq_setDismissPanActive:self.textView.isFirstResponder && !CGRectIsNull(visibleFrame)];
        [self jsq_notifyKeyboardFrameNotificationForFrame:frame];
    }
}

- (void)jsq_setKeyboardViewHidden:(BOOL)hidden
{
    self.keyboardView.hidden = hidden;
    self.keyboardView.userInteractionEnabled = !hidden;
}

- (void)jsq_notifyKeyboardFrameNotificationForFrame:(CGRect)frame
{
    [self.delegate keyboardController:self keyboardDidChangeFrame:frame];

    [[NSNotificationCenter defaultCenter] postNotificationName:JSQMessagesKeyboardControllerNotificationKeyboardDidChangeFrame
                                                        object:self
                                                      userInfo:@{ JSQMessagesKeyboardControllerUserInfoKeyKeyboardDidChangeFrame : [NSValue valueWithCGRect:frame] }];
}

- (void)jsq_resetKeyboardAndTextView
{
    [self jsq_setKeyboardViewHidden:YES];
    [self jsq_removeKeyboardFrameObserver];
    [self.textView resignFirstResponder];
}

#pragma mark - Key-value observing

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context
{
    if (context == kJSQMessagesKeyboardControllerKeyValueObservingContext) {

        if (object == self.keyboardView && [keyPath isEqualToString:NSStringFromSelector(@selector(frame))]) {

            CGRect oldKeyboardFrame = [[change objectForKey:NSKeyValueChangeOldKey] CGRectValue];
            CGRect newKeyboardFrame = [[change objectForKey:NSKeyValueChangeNewKey] CGRectValue];

            if (CGRectEqualToRect(newKeyboardFrame, oldKeyboardFrame) || CGRectIsNull(newKeyboardFrame)) {
                return;
            }

            CGRect keyboardEndFrameConverted = [self.contextView convertRect:newKeyboardFrame
                                                                    fromView:self.keyboardView.superview];
            [self jsq_notifyKeyboardFrameNotificationForFrame:keyboardEndFrameConverted];
        }
    }
}

- (void)jsq_removeKeyboardFrameObserver
{
    if (!_jsq_isObserving) {
        return;
    }

    @try {
        [_keyboardView removeObserver:self
                           forKeyPath:@"frame"
                              context:kJSQMessagesKeyboardControllerKeyValueObservingContext];
    }
    @catch (NSException * __unused exception) { }

    _jsq_isObserving = NO;
}

#pragma mark - Pan gesture recognizer

- (void)jsq_handlePanGestureRecognizer:(UIPanGestureRecognizer *)pan
{
    if (@available(iOS 18.0, *)) {
        if (pan.state != UIGestureRecognizerStateEnded || !self.textView.isFirstResponder || !self.keyboardIsVisible) {
            return;
        }
        UIScrollView *scroll = (UIScrollView *)pan.view;
        if ([scroll isKindOfClass:UIScrollView.class] && scroll.panGestureRecognizer == pan &&
            scroll.keyboardDismissMode != UIScrollViewKeyboardDismissModeNone) {
            return; // UIKit handles the dismissal mode the app selected.
        }
        CGPoint translation = [pan translationInView:self.contextView];
        CGFloat threshold = CGRectGetMinY(self.currentKeyboardFrame) - MAX(0.0, self.keyboardTriggerPoint.y);
        if (translation.y > 0.0 && translation.y > fabs(translation.x) &&
            [pan velocityInView:self.contextView].y >= 0.0 && [pan locationInView:self.contextView].y >= threshold) {
            [self.textView resignFirstResponder];
        }
        return;
    }
    CGPoint touch = [pan locationInView:pan.view.window];

    //  system keyboard is added to a new UIWindow, need to operate in window coordinates
    //  also, keyboard always slides from bottom of screen, not the bottom of a view
    CGFloat contextViewWindowHeight = CGRectGetHeight(self.contextView.window.frame);

    CGFloat keyboardViewHeight = CGRectGetHeight(self.keyboardView.frame);

    CGFloat dragThresholdY = (contextViewWindowHeight - keyboardViewHeight - self.keyboardTriggerPoint.y);

    CGRect newKeyboardViewFrame = self.keyboardView.frame;

    BOOL userIsDraggingNearThresholdForDismissing = (touch.y > dragThresholdY);

    self.keyboardView.userInteractionEnabled = !userIsDraggingNearThresholdForDismissing;

    switch (pan.state) {
        case UIGestureRecognizerStateChanged:
        {
            newKeyboardViewFrame.origin.y = touch.y + self.keyboardTriggerPoint.y;

            //  bound frame between bottom of view and height of keyboard
            newKeyboardViewFrame.origin.y = MIN(newKeyboardViewFrame.origin.y, contextViewWindowHeight);
            newKeyboardViewFrame.origin.y = MAX(newKeyboardViewFrame.origin.y, contextViewWindowHeight - keyboardViewHeight);

            if (CGRectGetMinY(newKeyboardViewFrame) == CGRectGetMinY(self.keyboardView.frame)) {
                return;
            }

            [UIView animateWithDuration:0.0
                                  delay:0.0
                                options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionTransitionNone
                             animations:^{
                                 self.keyboardView.frame = newKeyboardViewFrame;
                             }
                             completion:nil];
        }
            break;

        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed:
        {
            BOOL keyboardViewIsHidden = (CGRectGetMinY(self.keyboardView.frame) >= contextViewWindowHeight);
            if (keyboardViewIsHidden) {
                [self jsq_resetKeyboardAndTextView];
                return;
            }

            CGPoint velocity = [pan velocityInView:self.contextView];
            BOOL userIsScrollingDown = (velocity.y > 0.0f);
            BOOL shouldHide = (userIsScrollingDown && userIsDraggingNearThresholdForDismissing);

            newKeyboardViewFrame.origin.y = shouldHide ? contextViewWindowHeight : (contextViewWindowHeight - keyboardViewHeight);

            [UIView animateWithDuration:0.25
                                  delay:0.0
                                options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationCurveEaseOut
                             animations:^{
                                 self.keyboardView.frame = newKeyboardViewFrame;
                             }
                             completion:^(BOOL finished) {
                                 self.keyboardView.userInteractionEnabled = !shouldHide;

                                 if (shouldHide) {
                                     [self jsq_resetKeyboardAndTextView];
                                 }
                             }];
        }
            break;
            
        default:
            break;
    }
}

@end
