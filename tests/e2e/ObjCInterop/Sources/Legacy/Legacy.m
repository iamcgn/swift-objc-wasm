// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
#import "Legacy.h"

static int made = 0;
static int deallocated = 0;

@implementation LegacyCounter {
    int _count;
}
@synthesize observer = _observer;

- (instancetype)initWithStart:(int)start {
    if ((self = [super init])) { _count = start; made += 1; }
    return self;
}
- (int)value { return _count; }
- (int)bump {
    _count += 1;
    id<LegacyObserver> observer = _observer;
    if (observer && [observer respondsToSelector:@selector(bonusFor:)]) _count += [observer bonusFor:self];
    int now = [self value];
    [observer counter:self didReach:now];
    return now;
}
- (int)twice { return [self value] * 2; }
+ (LegacyCounter *)sharedCounter {
    static LegacyCounter *shared = nil;
    if (!shared) shared = [[LegacyCounter alloc] initWithStart:1];
    return shared;
}
+ (int)instancesMade { return made; }
- (void)dealloc {
    deallocated += 1;
#if !__has_feature(objc_arc)
    [super dealloc];
#endif
}
@end

@implementation NSObject (LegacyTagging)
- (int)legacyTag { return 99; }
@end

int legacy_send_value(id object) { return [(LegacyCounter *)object value]; }
int legacy_dealloc_count(void) { return deallocated; }
