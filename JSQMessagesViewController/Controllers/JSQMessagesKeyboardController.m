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


NSString * const JSQMessagesKeyboardControllerNotificationKeyboardDidChangeFrame = @"JSQMessagesKeyboardControllerNotificationKeyboardDidChangeFrame";
NSString * const JSQMessagesKeyboardControllerUserInfoKeyKeyboardDidChangeFrame = @"JSQMessagesKeyboardControllerUserInfoKeyKeyboardDidChangeFrame";

static void * kJSQMessagesKeyboardControllerKeyValueObservingContext = &kJSQMessagesKeyboardControllerKeyValueObservingContext;

typedef void (^JSQAnimationCompletionBlock)(BOOL finished);



@interface JSQMessagesKeyboardController () <UIGestureRecognizerDelegate>

@property (assign, nonatomic) BOOL jsq_isObserving;
@property (assign, nonatomic) BOOL panTargetAdded;
@property (assign, nonatomic) BOOL listening;
@property (assign, nonatomic) CGRect reportedFrame;
@property (assign, nonatomic) UIScrollViewKeyboardDismissMode savedDismissMode;
@property (assign, nonatomic) CGFloat savedDismissPadding;
@property (strong, nonatomic) UIView *keyboardView;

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
    return !CGRectIsNull(self.reportedFrame) || self.keyboardView != nil;
}

- (CGRect)currentKeyboardFrame
{
    if (!self.keyboardIsVisible) {
        return CGRectNull;
    }

    return self.keyboardView ? self.keyboardView.frame : self.reportedFrame;
}

#pragma mark - Keyboard controller

- (void)beginListeningForKeyboard
{
    if (self.listening) { return; }
    self.listening = YES;
    UIScrollView *scroll = (UIScrollView *)self.panGestureRecognizer.view;
    if ([scroll isKindOfClass:UIScrollView.class]) {
        self.savedDismissMode = scroll.keyboardDismissMode;
        scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    }
    self.savedDismissPadding = self.contextView.keyboardLayoutGuide.keyboardDismissPadding;
    self.contextView.keyboardLayoutGuide.keyboardDismissPadding = MAX(0, self.keyboardTriggerPoint.y);
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 180000
    if (self.textView.inputAccessoryView == nil) {
        self.textView.inputAccessoryView = [[UIView alloc] init];
    }

#endif
    [self jsq_registerForNotifications];
    if (self.textView.isFirstResponder) {
        [self jsq_handlePanGestureRecognizer:self.panGestureRecognizer];
    }
}

- (void)setKeyboardTriggerPoint:(CGPoint)keyboardTriggerPoint
{
    if (CGPointEqualToPoint(_keyboardTriggerPoint, keyboardTriggerPoint)) { return; }
    _keyboardTriggerPoint = keyboardTriggerPoint;
    if (self.listening) {
        self.contextView.keyboardLayoutGuide.keyboardDismissPadding = MAX(0, keyboardTriggerPoint.y);
    }
}

- (void)endListeningForKeyboard
{
    if (!self.listening) { return; }
    self.listening = NO;
    self.reportedFrame = CGRectNull;
    [self.panGestureRecognizer removeTarget:self action:@selector(jsq_handlePanGestureRecognizer:)];
    self.panTargetAdded = NO;
    UIScrollView *scroll = (UIScrollView *)self.panGestureRecognizer.view;
    if ([scroll isKindOfClass:UIScrollView.class]) { scroll.keyboardDismissMode = self.savedDismissMode; }
    self.contextView.keyboardLayoutGuide.keyboardDismissPadding = self.savedDismissPadding;
    [self jsq_unregisterForNotifications];

    [self jsq_setKeyboardViewHidden:NO];
    self.keyboardView = nil;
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
    self.keyboardView = nil;

    [self jsq_handleKeyboardNotification:notification completion:^(BOOL finished) {
        if (!self.keyboardIsVisible) {
            [self.panGestureRecognizer removeTarget:self action:@selector(jsq_handlePanGestureRecognizer:)];
            self.panTargetAdded = NO;
        } // flag to prevent duplicate targets
    }];
}

- (void)jsq_unregisterForNotifications
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIView *)jsq_keyboardHostView
{
#if __IPHONE_OS_VERSION_MIN_REQUIRED >= 180000
    // Modern UIKit owns the keyboard hierarchy and performs the interactive pan.
    return nil;
#else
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
#endif
}

- (void)jsq_didReceiveKeyboardDidShowNotification:(NSNotification *)notification
{
    // 1️⃣ Get the keyboard view safely
    UIView *keyboardViewProxy = [self jsq_keyboardHostView];
    self.keyboardView = keyboardViewProxy;

    // 2️⃣ Make sure the keyboard is visible
    [self jsq_setKeyboardViewHidden:NO];

    // 3️⃣ Add pan gesture target only once
    [self jsq_handleKeyboardNotification:notification completion:^(BOOL finished) {
        if (self.listening && self.keyboardIsVisible && !self.panTargetAdded) {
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

    UIScreen *screen = self.contextView.window.windowScene.screen;
    if (!screen || !userInfo[UIKeyboardFrameEndUserInfoKey] ||
        ([notification.object isKindOfClass:UIScreen.class] && notification.object != screen)) { return; }
    BOOL isHide = [notification.name isEqualToString:UIKeyboardDidHideNotification];
    if (!self.textView.isFirstResponder && !self.keyboardIsVisible && !(isHide && self.panTargetAdded)) { return; }
    CGRect keyboardEndFrame = [userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    if (CGRectIsNull(keyboardEndFrame)) {
        return;
    }

    NSTimeInterval duration =
        [userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];

    UIViewAnimationCurve curve =
        [userInfo[UIKeyboardAnimationCurveUserInfoKey] integerValue];

    UIViewAnimationOptions options = (curve << 16) | UIViewAnimationOptionBeginFromCurrentState;

    CGRect keyboardEndFrameConverted =
        [self.contextView convertRect:keyboardEndFrame fromCoordinateSpace:screen.coordinateSpace];
    BOOL overlaps = !CGRectIsEmpty(CGRectIntersection(self.contextView.bounds, keyboardEndFrameConverted));
    if (overlaps && !isHide && !self.textView.isFirstResponder) {
        self.reportedFrame = CGRectNull;
        return;
    }
    self.reportedFrame = overlaps && !isHide ? keyboardEndFrameConverted : CGRectNull;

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
    } else {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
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
#if __IPHONE_OS_VERSION_MIN_REQUIRED >= 180000
    if (!self.listening || !self.textView.isFirstResponder || !self.contextView.window) { return; }
    CGRect frame = self.contextView.keyboardLayoutGuide.layoutFrame;
    if (CGRectGetHeight(frame) > self.contextView.safeAreaInsets.bottom && !CGRectEqualToRect(frame, self.reportedFrame)) {
        self.reportedFrame = frame;
        [self jsq_notifyKeyboardFrameNotificationForFrame:frame];
    }
#else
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
#endif
}

@end
