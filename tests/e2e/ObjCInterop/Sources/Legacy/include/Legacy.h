// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
// An Objective-C class, protocol and category that Swift code subclasses, adopts and calls,
// the way an app's own Objective-C files meet its Swift ones.
#import <objc/NSObject.h>

@class LegacyCounter;

@protocol LegacyObserver <NSObject>
- (void)counter:(LegacyCounter * _Nonnull)counter didReach:(int)value;
@optional
- (int)bonusFor:(LegacyCounter * _Nonnull)counter;
@end

@interface LegacyCounter : NSObject
@property (nonatomic, assign, nullable) id<LegacyObserver> observer;
- (nonnull instancetype)initWithStart:(int)start;
/// The current count. Subclasses may override; -twice and legacy_send_value send it as a message.
- (int)value;
/// Adds one plus the observer's optional bonus, tells the observer, and returns -value.
- (int)bump;
- (int)twice;
+ (nonnull LegacyCounter *)sharedCounter;
+ (int)instancesMade;
@end

@interface NSObject (LegacyTagging)
- (int)legacyTag;
@end

/// Sends -value to any object from C.
int legacy_send_value(id _Nonnull object);
/// How many LegacyCounter (or subclass) instances have run -dealloc.
int legacy_dealloc_count(void);
