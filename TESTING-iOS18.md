# iOS 18+ testing release 2

Open the root `JSQMessages.xcworkspace` in Xcode with an iOS 18 or newer simulator. The `JSQMessages` scheme runs the Objective-C demo. The `SwiftExample` scheme runs the Swift demo. Both compile the bundled Objective-C library. Select a scheme and use Run (⌘R) or Test (⌘U). The two root workspace schemes need no downloads or CocoaPods installation.

## What the comparison verified

The starting archive was `JSQMessagesViewController.zip` with SHA-256 `dde8df776eb2ff09aced7da463f312a9bfa5787e400914b3b5c78168f31fdd0f`. Its 299 project files are present, and 259 are byte-identical. Finder metadata was excluded. All 53 Objective-C headers match the original bytes. The source comparison found all 634 original Objective-C method definitions and private declarations in implementation files, 181 header method declarations, all three C functions, all 32 Swift functions with their original argument labels, and all 80 original Interface Builder connections. Counts include the demos and tests.

Both `JSQMessagesBubblesSizeCalculator.m` and `.h` match the original bytes. The implementation SHA-256 is `b568c170c61190ae8bb9897e685d20e4c030528238be474e28ea2cd905c514f1`. The default 200-entry size cache, 500-entry emoji cache, injected-cache initializer, fixed-width branch, custom short-emoji width, and reset methods are present. The compact and solid bubble artwork methods and the original emoji classification code in the cell and controller were also compared. Their implementations match.

## Changes to exercise

| Area | Change | Suggested check |
| --- | --- | --- |
| Conversation layout | Size measurement reads label heights directly, avoiding a recursive request for layout attributes. Bounds-width changes invalidate measured sizes. Empty conversations and trailing empty sections are handled when scrolling. | Send the first message to an empty chat. Rotate with a long message, one emoji, several emoji and mixed text. Toggle the typing footer and load-earlier header. |
| Keyboard | UIKit's keyboard layout guide positions the default composer. Gesture registration and teardown preserve the scroll view's previous dismissal setting. | Open, drag and dismiss the keyboard repeatedly. Navigate back during dismissal. On iPad, also try undocking the keyboard and attaching a hardware keyboard. |
| Media memory | Each media item unregisters its block observer. The audio timer releases its owner and the previous timer is invalidated on restart. Reapplying the same message direction reuses the media view. Cell reuse releases only views that cell still owns. | Scroll quickly through media, start audio and leave the conversation. In Instruments run repeated open/play/close cycles and inspect surviving audio items and timers. |
| Images and maps | Avatar and mask rendering use image renderers with dimension checks. Snapshot completion validates its request before installing the rendered pin. Archived audio restores the incoming/outgoing flag. | Compare avatars and bubble artwork, replace a location while a snapshot is pending, then archive and restore incoming audio. |
| Demos and migration | Both demos use scene lifecycle and target iOS 18. The Swift demo retains original function names and argument labels behind current UIKit entry points. The two file-local C helpers for the old sheet presentation workaround remain in source behind their deployment-target guard. | Present the accessory sheet on iPhone and iPad. In the Swift demo, open a conversation and send a message. |

## Run the checks

From the unpacked project directory, run both native test targets on a Mac with Xcode and a compatible simulator.

```sh
bash Scripts/test-ios.sh
```

To choose a particular device or newer runtime, pass its simulator UDID as the first argument. The runner otherwise chooses the oldest installed eligible iPhone runtime. The added XCTest cases cover the original short-emoji formula, both cache limits and reset behavior, first send, keyboard teardown, media-view transfer, audio-timer deallocation, audio decoding, and photo-cache invalidation.

To repeat the preservation check independently, pass your copy of the original project ZIP.

```sh
python3 Scripts/verify-preservation.py /path/to/JSQMessagesViewController.zip
```

Static checks covered the Xcode project and scheme references, library source and resource membership in both local targets, deployment settings, XML connections, property lists and asset files. The simulator runner was checked with simulated command output. A native build, XCTest execution, visual device comparison and Instruments measurements require Xcode on macOS and are pending for this release.

## CocoaPods integration

For an existing app, use the local copy in its Podfile and adjust the relative directory to the unpacked project.

```ruby
platform :ios, '18.0'
pod 'JSQMessagesViewController', :path => '../JSQMessagesViewController'
```

The original CocoaPods project, workspaces and lockfiles are included for existing workflows. The separate `SwiftExample/SwiftExample.xcworkspace` uses CocoaPods. Its historical lockfile records 7.2.0. To use that separate workspace, run `pod update JSQMessagesViewController --no-repo-update` from `SwiftExample/` to resolve the bundled podspec. The CocoaPods workflow was not executed here.

## Original files edited

The list below identifies every original project file whose bytes changed. Paths are relative to the project root.

- `.travis.yml`
- `JSQMessages.xcodeproj/project.pbxproj`
- `JSQMessages.xcodeproj/xcshareddata/xcschemes/JSQMessages.xcscheme`
- `JSQMessages.xcworkspace/contents.xcworkspacedata`
- `JSQMessagesDemo/AppDelegate.m`
- `JSQMessagesDemo/DemoMessagesViewController.m`
- `JSQMessagesDemo/Info.plist`
- `JSQMessagesTests/ControllerTests/JSQMessagesKeyboardControllerTests.m`
- `JSQMessagesTests/ControllerTests/JSQMessagesViewControllerTests.m`
- `JSQMessagesTests/LayoutTests/JSQMessagesCollectionViewFlowLayoutTests.m`
- `JSQMessagesTests/ModelTests/JSQAudioMediaItemTests.m`
- `JSQMessagesTests/ModelTests/JSQPhotoMediaItemTests.m`
- `JSQMessagesTests/ViewTests/JSQMessagesCollectionViewCellTests.m`
- `JSQMessagesViewController/Categories/UIImage+JSQMessages.m`
- `JSQMessagesViewController/Controllers/JSQMessagesKeyboardController.m`
- `JSQMessagesViewController/Controllers/JSQMessagesViewController.m`
- `JSQMessagesViewController/Controllers/JSQMessagesViewController.xib`
- `JSQMessagesViewController/Factories/JSQMessagesAvatarImageFactory.m`
- `JSQMessagesViewController/Layout/JSQMessagesCollectionViewFlowLayout.m`
- `JSQMessagesViewController/Model/JSQAudioMediaItem.m`
- `JSQMessagesViewController/Model/JSQLocationMediaItem.m`
- `JSQMessagesViewController/Model/JSQMediaItem.m`
- `JSQMessagesViewController/Model/JSQPhotoMediaItem.m`
- `JSQMessagesViewController/Model/JSQVideoMediaItem.m`
- `JSQMessagesViewController/Views/JSQMessagesCellTextView.m`
- `JSQMessagesViewController/Views/JSQMessagesCollectionViewCell.m`
- `JSQMessagesViewController/Views/JSQMessagesComposerTextView.m`
- `JSQMessagesViewController/Views/JSQMessagesInputToolbar.m`
- `JSQMessagesViewController/Views/JSQMessagesTypingIndicatorFooterView.m`
- `JSQMessagesViewController/Views/JSQMessagesTypingView.m`
- `JSQMessagesViewController.podspec`
- `Podfile`
- `SwiftExample/Podfile`
- `SwiftExample/SwiftExample/AppDelegate.swift`
- `SwiftExample/SwiftExample/ChatViewController.swift`
- `SwiftExample/SwiftExample/ConversationListViewController.swift`
- `SwiftExample/SwiftExample/DemoConversation.swift`
- `SwiftExample/SwiftExample/Info.plist`
- `SwiftExample/SwiftExample.xcodeproj/project.pbxproj`
- `SwiftExample/SwiftExampleTests/SwiftExampleTests.swift`
