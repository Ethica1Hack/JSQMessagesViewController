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

#import "JSQMessagesCollectionViewFlowLayout.h"
#import "JSQMessagesBubblesSizeCalculator.h"
#import "JSQMessagesCollectionView.h"
#import "JSQMessage.h"


@interface JSQMessagesCollectionViewFlowLayoutTests : XCTestCase
@end


@implementation JSQMessagesCollectionViewFlowLayoutTests

- (void)setUp
{
    [super setUp];
}

- (void)tearDown
{
    [super tearDown];
}

- (void)testFlowLayoutInit
{
    JSQMessagesCollectionViewFlowLayout *layout = [[JSQMessagesCollectionViewFlowLayout alloc] init];
    XCTAssertNotNil(layout, @"Layout should not be nil");
}

- (void)testOriginalShortEmojiWidthAndBothCachePolicies
{
    JSQMessagesBubblesSizeCalculator *defaults = [[JSQMessagesBubblesSizeCalculator alloc] init];
    NSCache *defaultSizes = [defaults valueForKey:@"cache"];
    NSCache *defaultEmoji = [defaults valueForKey:@"emojiCache"];
    XCTAssertEqual(defaultSizes.countLimit, 200u);
    XCTAssertEqual(defaultEmoji.countLimit, 500u);

    NSCache *sizes = [[NSCache alloc] init];
    JSQMessagesBubblesSizeCalculator *calculator = [[JSQMessagesBubblesSizeCalculator alloc]
        initWithCache:sizes minimumBubbleWidth:22 usesFixedWidthBubbles:NO];
    NSCache *emoji = [calculator valueForKey:@"emojiCache"];
    JSQMessagesCollectionViewFlowLayout *layout = [[JSQMessagesCollectionViewFlowLayout alloc] init];
    JSQMessagesCollectionView *view = [[JSQMessagesCollectionView alloc]
        initWithFrame:CGRectMake(0, 0, 390, 844) collectionViewLayout:layout];
    JSQMessage *message = [JSQMessage messageWithSenderId:@"1" displayName:@"Test" text:@"😀"];
    NSIndexPath *path = [NSIndexPath indexPathForItem:0 inSection:0];
    CGSize result = [calculator messageBubbleSizeForMessageData:message atIndexPath:path withLayout:layout];

    UIEdgeInsets container = layout.messageBubbleTextViewTextContainerInsets;
    UIEdgeInsets frame = layout.messageBubbleTextViewFrameInsets;
    CGFloat padding = container.left + container.right + frame.left + frame.right + 2;
    CGFloat width = layout.itemWidth - layout.incomingAvatarViewSize.width - layout.messageBubbleLeftRightMargin - padding;
    CGRect text = [message.text boundingRectWithSize:CGSizeMake(width, CGFLOAT_MAX)
                                            options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                                         attributes:@{ NSFontAttributeName : layout.messageBubbleFont }
                                            context:nil];
    CGFloat base = CGRectGetWidth(CGRectIntegral(text)) + padding;
    XCTAssertEqualWithAccuracy(result.width, MAX(base, 22.0) + 2 + MAX(base + 5, 22.0), 0.001);
    XCTAssertEqualWithAccuracy(result.height, CGRectGetHeight(CGRectIntegral(text)) + container.top + container.bottom + frame.top + frame.bottom + 2, 0.001);
    XCTAssertEqualObjects([emoji objectForKey:message.text], @YES);
    XCTAssertEqualObjects([sizes objectForKey:@(message.messageHash)], [NSValue valueWithCGSize:result]);

    NSValue *sentinel = [NSValue valueWithCGSize:CGSizeMake(71, 97)];
    [sizes setObject:sentinel forKey:@(message.messageHash)];
    CGSize hit = [calculator messageBubbleSizeForMessageData:message atIndexPath:path withLayout:layout];
    XCTAssertTrue(CGSizeEqualToSize(hit, sentinel.CGSizeValue));
    [calculator resetBubbleSizeCacheForMessageData:message];
    XCTAssertNil([sizes objectForKey:@(message.messageHash)]);
    [calculator messageBubbleSizeForMessageData:message atIndexPath:path withLayout:layout];
    [calculator prepareForResettingLayout:layout];
    XCTAssertNil([sizes objectForKey:@(message.messageHash)]);
    XCTAssertEqualObjects([emoji objectForKey:message.text], @YES);
    XCTAssertEqual(view.collectionViewLayout, layout);
}

@end
