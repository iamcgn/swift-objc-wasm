// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
/* Objective-C level runtime test of the introspection and mutation API that apps and their
   packages reach for at run time: swizzling, ivar/property/protocol lists, associated objects,
   isa changes, weak-reference moves, the return-value handoff and the @synchronized entry points. Needs a clang
   that targets this runtime on wasm (WITH_OBJC=1 in run.sh). */
#import <objc/NSObject.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <objc/objc-internal.h>
#import <objc/Protocol.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); failures++; } } while (0)

static int deallocs;

@protocol Named
- (const char *)name;
@optional
+ (int)count;
@end

@protocol Titled <Named>
- (const char *)title;
@end

@protocol Unrelated
- (void)nothing;
@end

@interface Thing : NSObject <Titled> {
    int _number;
    id _payload;
}
@property (nonatomic) int number;
@property (nonatomic, retain) id payload;
@property (nonatomic, readonly) const char *label;
- (int)left;
- (int)right;
@end

@implementation Thing
@synthesize number = _number;
@synthesize payload = _payload;
- (const char *)label { return "thing"; }
- (const char *)name { return "name"; }
- (const char *)title { return "title"; }
- (int)left { return 1; }
- (int)right { return 2; }
- (void)dealloc { deallocs++; [_payload release]; [super dealloc]; }
@end

@interface OtherThing : Thing
- (int)other;
@end

@implementation OtherThing
- (int)other { return 3; }
- (int)left { return 10; }
@end

@interface Tracked : NSObject
@end
@implementation Tracked
- (void)dealloc { deallocs++; [super dealloc]; }
@end

static int replacement(id self, SEL _cmd) { (void)self; (void)_cmd; return 50; }
static int added(id self, SEL _cmd) { (void)self; (void)_cmd; return 60; }

static int hasName(const char **names, unsigned n, const char *want) {
    for (unsigned i = 0; i < n; i++) if (strcmp(names[i], want) == 0) return 1;
    return 0;
}

static id handOff(Tracked *t) { return objc_autoreleaseReturnValue(t); }

static void testSwizzling(void) {
    Thing *t = [[Thing alloc] init];
    Method left = class_getInstanceMethod([Thing class], @selector(left));
    Method right = class_getInstanceMethod([Thing class], @selector(right));
    CHECK(left && right);
    CHECK(strcmp(sel_getName(method_getName(left)), "left") == 0);
    CHECK(method_getTypeEncoding(left) && method_getTypeEncoding(left)[0] == 'i');
    CHECK(method_getNumberOfArguments(left) == 2);

    method_exchangeImplementations(left, right);
    CHECK([t left] == 2 && [t right] == 1);
    method_exchangeImplementations(left, right);
    CHECK([t left] == 1 && [t right] == 2);

    /* A subclass's own override is untouched by swizzling the superclass's method. */
    OtherThing *o = [[OtherThing alloc] init];
    IMP old = method_setImplementation(right, (IMP)replacement);
    CHECK([t right] == 50 && [o right] == 50);
    CHECK(class_getMethodImplementation([Thing class], @selector(right)) == (IMP)replacement);
    method_setImplementation(right, old);
    CHECK([t right] == 2 && [o left] == 10);

    /* class_replaceMethod adds when the class doesn't define the method itself. */
    IMP previous = class_replaceMethod([OtherThing class], @selector(right), (IMP)replacement, "i16@0:8");
    CHECK(previous == NULL);
    CHECK([o right] == 50 && [t right] == 2);
    CHECK(class_addMethod([Thing class], @selector(added), (IMP)added, "i16@0:8"));
    CHECK(!class_addMethod([Thing class], @selector(added), (IMP)replacement, "i16@0:8"));
    CHECK((int)(intptr_t)[t performSelector:@selector(added)] == 60);
    CHECK((int)(intptr_t)[o performSelector:@selector(added)] == 60);   /* inherited, caches refreshed */
    [o release];
    [t release];
}

static void testLists(void) {
    unsigned n = 0;
    Ivar *ivars = class_copyIvarList([Thing class], &n);
    CHECK(n == 2);
    const char *ivarNames[2] = { n > 0 ? ivar_getName(ivars[0]) : "", n > 1 ? ivar_getName(ivars[1]) : "" };
    CHECK(hasName(ivarNames, n, "_number") && hasName(ivarNames, n, "_payload"));
    free(ivars);

    Thing *t = [[Thing alloc] init];
    t.number = 7;
    Ivar number = class_getInstanceVariable([Thing class], "_number");
    CHECK(number && ivar_getTypeEncoding(number)[0] == 'i');
    CHECK(*(int *)((char *)t + ivar_getOffset(number)) == 7);
    Ivar payload = class_getInstanceVariable([Thing class], "_payload");
    Tracked *p = [[Tracked alloc] init];
    object_setIvar(t, payload, p);              /* no retain: an unretained store */
    CHECK(object_getIvar(t, payload) == p);
    CHECK(t.payload == p);
    object_setIvar(t, payload, nil);

    objc_property_t *props = class_copyPropertyList([Thing class], &n);
    CHECK(n == 3);
    const char *propNames[3] = { "", "", "" };
    for (unsigned i = 0; i < n && i < 3; i++) propNames[i] = property_getName(props[i]);
    CHECK(hasName(propNames, n, "number") && hasName(propNames, n, "payload") && hasName(propNames, n, "label"));
    free(props);
    objc_property_t numberProp = class_getProperty([Thing class], "number");
    CHECK(numberProp && strcmp(property_getAttributes(numberProp), "Ti,N,V_number") == 0);
    char *ivarName = property_copyAttributeValue(class_getProperty([Thing class], "payload"), "V");
    CHECK(ivarName && strcmp(ivarName, "_payload") == 0);
    free(ivarName);
    char *readonly = property_copyAttributeValue(class_getProperty([Thing class], "label"), "R");
    CHECK(readonly != NULL);
    free(readonly);
    CHECK(class_getProperty([Thing class], "missing") == NULL);

    Method *methods = class_copyMethodList([OtherThing class], &n);
    const char *methodNames[8] = { 0 };
    for (unsigned i = 0; i < n && i < 8; i++) methodNames[i] = sel_getName(method_getName(methods[i]));
    CHECK(hasName(methodNames, n < 8 ? n : 8, "other") && hasName(methodNames, n < 8 ? n : 8, "left"));
    CHECK(!hasName(methodNames, n < 8 ? n : 8, "title"));   /* the superclass's are not listed */
    free(methods);

    Protocol * __unsafe_unretained *protocols = class_copyProtocolList([Thing class], &n);
    CHECK(n == 1 && protocol_isEqual(protocols[0], @protocol(Titled)));
    free(protocols);
    CHECK(class_conformsToProtocol([Thing class], @protocol(Titled)));
    CHECK([Thing conformsToProtocol:@protocol(Named)]);          /* through Titled */
    CHECK([OtherThing conformsToProtocol:@protocol(Named)]);     /* through the superclass */
    CHECK(!class_conformsToProtocol([Thing class], @protocol(Unrelated)));
    CHECK(class_addProtocol([OtherThing class], @protocol(Unrelated)));
    CHECK(class_conformsToProtocol([OtherThing class], @protocol(Unrelated)));
    CHECK(!class_conformsToProtocol([Thing class], @protocol(Unrelated)));
    CHECK(protocol_conformsToProtocol(@protocol(Titled), @protocol(Named)));
    CHECK(!protocol_conformsToProtocol(@protocol(Named), @protocol(Titled)));
    CHECK(strcmp(protocol_getName(@protocol(Titled)), "Titled") == 0);

    struct objc_method_description *required = protocol_copyMethodDescriptionList(@protocol(Named), YES, YES, &n);
    CHECK(n == 1 && required && strcmp(sel_getName(required[0].name), "name") == 0);
    free(required);
    struct objc_method_description optionalClass = protocol_getMethodDescription(@protocol(Named), @selector(count), NO, NO);
    CHECK(optionalClass.name == @selector(count) && optionalClass.types != NULL);
    struct objc_method_description notRequired = protocol_getMethodDescription(@protocol(Named), @selector(count), YES, NO);
    CHECK(notRequired.name == NULL);

    unsigned classCount = 0;
    Class *classes = objc_copyClassList(&classCount);
    int sawThing = 0, sawOther = 0;
    for (unsigned i = 0; i < classCount; i++) {
        if (classes[i] == [Thing class]) sawThing = 1;
        if (classes[i] == [OtherThing class]) sawOther = 1;
    }
    CHECK(classCount > 2 && sawThing && sawOther);
    free(classes);

    [p release];
    [t release];
}

static void testAssociatedObjects(void) {
    static char retainedKey, assignedKey;
    int before = deallocs;
    Thing *owner = [[Thing alloc] init];
    Tracked *value = [[Tracked alloc] init];
    objc_setAssociatedObject(owner, &retainedKey, value, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(owner, &assignedKey, value, OBJC_ASSOCIATION_ASSIGN);
    [value release];
    CHECK(deallocs == before);                                  /* the association keeps it */
    CHECK(objc_getAssociatedObject(owner, &retainedKey) == value);
    CHECK(objc_getAssociatedObject(owner, &assignedKey) == value);

    /* Replacing a retained association releases the old value. */
    Tracked *second = [[Tracked alloc] init];
    objc_setAssociatedObject(owner, &retainedKey, second, OBJC_ASSOCIATION_RETAIN);
    CHECK(deallocs == before + 1);
    objc_setAssociatedObject(owner, &assignedKey, nil, OBJC_ASSOCIATION_ASSIGN);
    CHECK(objc_getAssociatedObject(owner, &assignedKey) == nil);

    objc_removeAssociatedObjects(owner);
    CHECK(objc_getAssociatedObject(owner, &retainedKey) == nil);
    CHECK([second retainCount] == 1);
    objc_setAssociatedObject(owner, &retainedKey, second, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [second release];
    [owner release];                                            /* owner and second go together */
    CHECK(deallocs == before + 3);
}

static void testIsaChanges(void) {
    Thing *t = [[Thing alloc] init];
    CHECK(object_getClass(t) == [Thing class]);
    Class previous = object_setClass(t, [OtherThing class]);
    CHECK(previous == [Thing class]);
    CHECK([t isKindOfClass:[OtherThing class]] && [t left] == 10);
    CHECK([(OtherThing *)t other] == 3);
    object_setClass(t, [Thing class]);
    CHECK([t left] == 1);
    CHECK(object_isClass([Thing class]) && !object_isClass(t));
    CHECK(class_isMetaClass(object_getClass([Thing class])));
    CHECK(class_getSuperclass([OtherThing class]) == [Thing class]);
    [t release];
}

static void testWeakMoves(void) {
    Tracked *t = [[Tracked alloc] init];
    id a = nil, b = nil, c = nil;
    void *pool = objc_autoreleasePoolPush();                    /* objc_loadWeak autoreleases */
    objc_initWeak(&a, t);
    CHECK(objc_loadWeak(&a) == t);
    objc_copyWeak(&b, &a);
    CHECK(objc_loadWeak(&b) == t && objc_loadWeak(&a) == t);
    objc_moveWeak(&c, &b);
    CHECK(b == nil && objc_loadWeak(&c) == t);
    objc_autoreleasePoolPop(pool);
    CHECK([t retainCount] == 1);
    id retained = objc_loadWeakRetained(&c);
    CHECK(retained == t && [t retainCount] == 2);
    [retained release];
    objc_destroyWeak(&a);                                       /* a's value is unspecified after this */
    [t release];
    CHECK(c == nil && objc_loadWeakRetained(&c) == nil);        /* cleared when t went */
    objc_destroyWeak(&c);
    CHECK(objc_initWeak(&a, nil) == nil && a == nil);
}

static void testReturnHandoffAndSync(void) {
    int before = deallocs;
    void *pool = objc_autoreleasePoolPush();
    Tracked *t = [[Tracked alloc] init];
    id got = objc_retainAutoreleasedReturnValue(handOff(t));
    CHECK(got == t);
    objc_autoreleasePoolPop(pool);
    CHECK(deallocs == before);                                  /* the caller's retain survives the pool */
    CHECK([t retainCount] == 1);
    [got release];
    CHECK(deallocs == before + 1);

    /* What @synchronized compiles to: entering twice on one object (recursion) and leaving both
       times succeeds; a nil object is accepted too. */
    Thing *lock = [[Thing alloc] init];
    CHECK(objc_sync_enter(lock) == 0);
    CHECK(objc_sync_enter(lock) == 0);
    CHECK(objc_sync_exit(lock) == 0);
    CHECK(objc_sync_exit(lock) == 0);
    CHECK(objc_sync_enter(nil) == 0 && objc_sync_exit(nil) == 0);
    [lock release];
}

int main(void) {
    testSwizzling();
    testLists();
    testAssociatedObjects();
    testIsaChanges();
    testWeakMoves();
    testReturnHandoffAndSync();
    if (failures) { printf("%d failures\n", failures); return 1; }
    printf("test_introspection: ok\n");
    return 0;
}
