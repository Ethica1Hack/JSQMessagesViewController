//
//  Created by Jesse Squires
//  http://www.jessesquires.com
//
//
//  MIT License
//  Copyright (c) 2014 Jesse Squires
//  http://opensource.org/licenses/MIT
//

#import <XCTest/XCTest.h>

#import "JSQMessagesKeyboardController.h"


@interface JSQMessagesKeyboardControllerTests : XCTestCase
@end


@implementation JSQMessagesKeyboardControllerTests

- (void)setUp
{
    [super setUp];
}

- (void)tearDown
{
    [super tearDown];
}

- (void)testKeyboardControllerInit
{
    JSQMessagesKeyboardController *keyboardController = [[JSQMessagesKeyboardController alloc] initWithTextView:[UITextView new]
                                                                                                    contextView:[UIView new]
                                                                                           panGestureRecognizer:[UIPanGestureRecognizer new]
                                                                                                       delegate:nil];
    XCTAssertNotNil(keyboardController, @"Keyboard controller should not be nil");
    
    XCTAssertThrows([[JSQMessagesKeyboardController alloc] initWithTextView:nil
                                                                contextView:nil
                                                       panGestureRecognizer:nil
                                                                   delegate:nil], @"Invalid init should throw");
}

- (void)testListeningRestoresScrollConfigurationAndPreservesCustomAccessory
{
    UIView *view = [UIView new];
    UIScrollView *scroll = [UIScrollView new];
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    UITextView *composer = [UITextView new];
    UIView *accessory = [UIView new];
    composer.inputAccessoryView = accessory;
    JSQMessagesKeyboardController *keyboard = [[JSQMessagesKeyboardController alloc]
        initWithTextView:composer contextView:view panGestureRecognizer:scroll.panGestureRecognizer delegate:nil];
    [keyboard beginListeningForKeyboard];
    [keyboard beginListeningForKeyboard];
    XCTAssertEqual(scroll.keyboardDismissMode, UIScrollViewKeyboardDismissModeInteractive);
    [keyboard endListeningForKeyboard];
    [keyboard endListeningForKeyboard];
    XCTAssertEqual(scroll.keyboardDismissMode, UIScrollViewKeyboardDismissModeOnDrag);
    XCTAssertEqual(composer.inputAccessoryView, accessory);
    XCTAssertTrue(CGRectIsNull(keyboard.currentKeyboardFrame));
}

@end
