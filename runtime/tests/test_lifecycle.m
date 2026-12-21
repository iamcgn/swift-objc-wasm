// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
/* Objective-C level runtime test of object and class lifecycles: +load and +initialize order,
   classes built at run time (ivars, class methods, properties, indexed ivars, disposal),
   autorelease pool nesting, weak references around dealloc, classes with their own
   retain/release, blocks that capture objects, copy properties and copy associations, and
   instances in caller-owned storage. Needs a clang that targets this runtime on wasm
   (WITH_OBJC=1 in run.sh). */
#import <objc/NSObject.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <objc/objc-internal.h>
#import <Block/Block.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); failures++; } } while (0)

static int deallocs;
static char loadOrder[128], initOrder[128];
static void note(char *log, const char *what) {
    strncat(log, what, 127 - strlen(log));
    strncat(log, ",", 127 - strlen(log));
}

/* Selectors that only exist at run time, declared so that sends type-check. */
@interface NSObject (LifecycleDecls)
- (char)flagValue;
+ (int)answer;
+ (int)lazyAnswer;
@end

@interface Tracked : NSObject
@end
@implementation Tracked
- (void)dealloc { deallocs++; [super dealloc]; }
@end

/* ---- +load and +initialize ---- */

@interface Layered : NSObject
- (int)layer;
@end
@implementation Layered
+ (void)load { note(loadOrder, "Layered"); }
- (int)layer { return 1; }
@end
@implementation Layered (Top)
+ (void)load { note(loadOrder, "Layered+Top"); }
- (int)layer { return 2; }
@end

@interface InitParent : NSObject
+ (int)ping;
@end
@implementation InitParent
+ (void)initialize { note(initOrder, class_getName(self)); }   /* self is whichever class is being set up */
+ (int)ping { return 1; }
@end

@interface InitChild : InitParent
@end
@implementation InitChild
+ (void)initialize { note(initOrder, "InitChild-own"); }
@end

@interface InitQuiet : InitParent   /* no +initialize of its own: the superclass's runs for it */
@end
@implementation InitQuiet
@end

static void testLoadAndInitialize(void) {
    CHECK(strcmp(loadOrder, "Layered,Layered+Top,") == 0);      /* classes before their categories */
    Layered *l = [[Layered alloc] init];
    CHECK([l layer] == 2);                                       /* a category's method wins */
    [l release];

    CHECK(initOrder[0] == 0);                                    /* nothing messaged yet */
    CHECK([InitChild ping] == 1);
    CHECK(strcmp(initOrder, "InitParent,InitChild-own,") == 0);  /* superclass first */
    CHECK([InitQuiet ping] == 1);
    CHECK(strcmp(initOrder, "InitParent,InitChild-own,InitQuiet,") == 0);
    [[[InitQuiet alloc] init] release];
    CHECK([InitParent ping] == 1);
    CHECK(strcmp(initOrder, "InitParent,InitChild-own,InitQuiet,") == 0);   /* once per class */
}

/* ---- classes built at run time ---- */

static char builtFlag(id self, SEL _cmd) {
    (void)_cmd;
    return *((char *)self + ivar_getOffset(class_getInstanceVariable(object_getClass(self), "flag")));
}
static int builtAnswer(id self, SEL _cmd) { (void)self; (void)_cmd; return 314; }

static void testBuiltClass(void) {
    Class built = objc_allocateClassPair([NSObject class], "LifecycleBuilt", 0);
    CHECK(built != Nil);
    CHECK(class_addIvar(built, "flag", sizeof(char), 0, "c"));
    CHECK(class_addIvar(built, "d", sizeof(double), 3, "d"));
    CHECK(class_addIvar(built, "obj", sizeof(id), (uint8_t)__builtin_ctz(__alignof__(id)), "@"));
    CHECK(!class_addIvar(built, "flag", sizeof(char), 0, "c"));             /* already there */
    CHECK(!class_addIvar(object_getClass(built), "meta", sizeof(int), 2, "i")); /* not on a metaclass */
    CHECK(class_addMethod(built, @selector(flagValue), (IMP)builtFlag, "c8@0:4"));
    CHECK(class_addMethod(object_getClass(built), @selector(answer), (IMP)builtAnswer, "i8@0:4"));
    objc_property_attribute_t attrs[] = { { "T", "d" }, { "V", "d" } };
    CHECK(class_addProperty(built, "d", attrs, 2));
    objc_registerClassPair(built);

    CHECK(!class_addIvar(built, "late", sizeof(int), 2, "i"));              /* too late once registered */
    CHECK(objc_getClass("LifecycleBuilt") == built);
    CHECK(objc_allocateClassPair([NSObject class], "LifecycleBuilt", 0) == Nil);
    size_t flagAt = ivar_getOffset(class_getInstanceVariable(built, "flag"));
    size_t dAt = ivar_getOffset(class_getInstanceVariable(built, "d"));
    Ivar objIvar = class_getInstanceVariable(built, "obj");
    CHECK(flagAt == sizeof(Class));                                         /* right after isa */
    CHECK(dAt % 8 == 0 && dAt > flagAt);
    CHECK(ivar_getOffset(objIvar) % __alignof__(id) == 0 && (size_t)ivar_getOffset(objIvar) >= dAt + sizeof(double));
    CHECK(class_getInstanceSize(built) >= (size_t)ivar_getOffset(objIvar) + sizeof(id));
    CHECK(strcmp(ivar_getTypeEncoding(objIvar), "@") == 0);
    char *ivarName = property_copyAttributeValue(class_getProperty(built, "d"), "V");
    CHECK(ivarName && strcmp(ivarName, "d") == 0);
    free(ivarName);

    id inst = [[built alloc] init];
    *((char *)inst + flagAt) = 7;
    *(double *)((char *)inst + dAt) = 2.5;
    CHECK([inst flagValue] == 7);
    CHECK([built answer] == 314);
    CHECK([inst isKindOfClass:[NSObject class]] && [inst respondsToSelector:@selector(flagValue)]);
    CHECK(![built instancesRespondToSelector:@selector(answer)]);
    Tracked *held = [[Tracked alloc] init];
    object_setIvarWithStrongDefault(inst, objIvar, held);                   /* retains */
    CHECK(object_getIvar(inst, objIvar) == held && [held retainCount] == 2);
    object_setIvarWithStrongDefault(inst, objIvar, nil);                    /* and releases */
    CHECK([held retainCount] == 1);
    [held release];
    [inst release];

    /* Extra bytes past the ivars, addressed with object_getIndexedIvars. */
    id extra = class_createInstance(built, 16);
    unsigned char *bytes = object_getIndexedIvars(extra);
    CHECK(bytes == (unsigned char *)extra + class_getInstanceSize(built));
    memset(bytes, 0xab, 16);
    CHECK(object_getIvar(extra, objIvar) == nil && bytes[15] == 0xab);
    [extra release];

    /* A disposed pair leaves the class table, and its name can be used again. */
    Class temp = objc_allocateClassPair([Tracked class], "LifecycleTemp", 0);
    objc_registerClassPair(temp);
    CHECK(objc_getClass("LifecycleTemp") == temp);
    objc_disposeClassPair(temp);
    CHECK(objc_getClass("LifecycleTemp") == Nil);
    Class again = objc_allocateClassPair([Tracked class], "LifecycleTemp", 0);
    CHECK(again != Nil);
    objc_disposeClassPair(again);                                           /* never registered */
}

/* ---- autorelease pools ---- */

@interface Spawner : NSObject
@end
@implementation Spawner
- (void)dealloc {
    deallocs++;
    [[[Tracked alloc] init] autorelease];     /* drained by the pop that is releasing this one */
    [super dealloc];
}
@end

static void testAutoreleasePools(void) {
    int before = deallocs;
    void *outer = objc_autoreleasePoolPush();
    Tracked *a = [[[Tracked alloc] init] autorelease];
    void *inner = objc_autoreleasePoolPush();
    Tracked *b = [[Tracked alloc] init];
    [[b retain] autorelease];
    [b autorelease];                          /* two autoreleases, two releases */
    objc_autoreleasePoolPop(inner);
    CHECK(deallocs == before + 1);            /* b went with the inner pool, a did not */
    CHECK([a retainCount] == 1);
    [[[Spawner alloc] init] autorelease];
    objc_autoreleasePoolPop(outer);
    CHECK(deallocs == before + 4);            /* the spawner, what it spawned, and a */

    void *outer2 = objc_autoreleasePoolPush();
    [[[Tracked alloc] init] autorelease];
    (void)objc_autoreleasePoolPush();         /* left open: popping the outer pool drains it too */
    [[[Tracked alloc] init] autorelease];
    objc_autoreleasePoolPop(outer2);
    CHECK(deallocs == before + 6);
}

/* ---- weak references around dealloc ---- */

static id seenDuringDealloc;

@interface SelfWatcher : NSObject {
@public
    id weakSelf;
}
@end
@implementation SelfWatcher
- (void)dealloc {
    seenDuringDealloc = objc_loadWeakRetained(&weakSelf);   /* nil: it is going away */
    objc_destroyWeak(&weakSelf);
    deallocs++;
    [super dealloc];
}
@end

@interface NoWeak : NSObject
@end
@implementation NoWeak
- (BOOL)allowsWeakReference { return NO; }
@end

static void testWeakAroundDealloc(void) {
    SelfWatcher *w = [[SelfWatcher alloc] init];
    objc_initWeak(&w->weakSelf, w);
    CHECK(w->weakSelf == w);
    seenDuringDealloc = w;
    [w release];
    CHECK(seenDuringDealloc == nil);

    NoWeak *n = [[NoWeak alloc] init];
    id slot = nil;
    CHECK(objc_storeWeak(&slot, n) == nil && slot == nil);
    [n release];

    /* objc_destroyWeak clears the location and forgets it: the object's later dealloc
       leaves the memory alone. */
    Tracked *t = [[Tracked alloc] init];
    id *heapSlot = malloc(sizeof(id));
    objc_initWeak(heapSlot, t);
    objc_destroyWeak(heapSlot);
    CHECK(*heapSlot == nil);
    *heapSlot = (id)heapSlot;                 /* a sentinel the runtime must not overwrite */
    [t release];
    CHECK(*heapSlot == (id)heapSlot);
    free(heapSlot);

    /* Re-pointing a weak reference moves it from one object to the other. */
    Tracked *x = [[Tracked alloc] init], *y = [[Tracked alloc] init];
    id moving = nil;
    objc_storeWeak(&moving, x);
    objc_storeWeak(&moving, y);
    [x release];
    CHECK(moving == y);
    [y release];
    CHECK(moving == nil);
}

/* ---- classes with their own retain/release ---- */

@interface Counted : NSObject {
@public
    int retains, releases;
}
@end
@implementation Counted
- (id)retain { retains++; return [super retain]; }
- (oneway void)release { releases++; [super release]; }
- (void)dealloc { deallocs++; [super dealloc]; }
@end

static void testCustomRetainRelease(void) {
    Counted *c = [[Counted alloc] init];
    CHECK(objc_retain(c) == c && c->retains == 1);
    objc_release(c);
    CHECK(c->releases == 1);
    CHECK(!objc_isUniquelyReferenced(c));     /* a class that counts for itself is never assumed unique */

    void *pool = objc_autoreleasePoolPush();
    objc_autorelease(objc_retain(c));
    objc_autoreleasePoolPop(pool);
    CHECK(c->retains == 2 && c->releases == 2 && [c retainCount] == 1);

    id strong = nil;
    objc_storeStrong(&strong, c);
    CHECK(c->retains == 3 && strong == c);
    objc_storeStrong(&strong, nil);
    CHECK(c->releases == 3 && strong == nil);

    Tracked *plain = [[Tracked alloc] init];
    CHECK(objc_isUniquelyReferenced(plain));
    [plain retain];
    CHECK(!objc_isUniquelyReferenced(plain));
    [plain release];
    [plain release];

    int before = deallocs;
    [c release];                              /* the count reaches zero: c is gone */
    CHECK(deallocs == before + 1);
}

/* ---- blocks that capture objects ---- */

static void testBlockCaptures(void) {
    Counted *c = [[Counted alloc] init];
    int (^onStack)(void) = ^{ return c->retains; };
    CHECK(c->retains == 0);                   /* a block on the stack holds its captures unretained */
    int (^onHeap)(void) = Block_copy(onStack);
    CHECK(c->retains == 1 && [c retainCount] == 2);
    CHECK(onHeap() == 1);
    int (^same)(void) = Block_copy(onHeap);   /* copying a heap block retains the block itself */
    CHECK(same == onHeap && c->retains == 1);
    Block_release(same);
    CHECK(c->releases == 0);
    Block_release(onHeap);                    /* the last release lets the capture go */
    CHECK(c->releases == 1 && [c retainCount] == 1);

    __block int shared = 1;
    void (^bump)(void) = ^{ shared++; };
    void (^copied)(void) = Block_copy(bump);
    copied();
    bump();
    CHECK(shared == 3);                       /* both see the one moved __block variable */
    Block_release(copied);

    int before = deallocs;
    Tracked *t = [[Tracked alloc] init];
    id kept = objc_retainBlock((id)^{ (void)t; });
    [t release];
    CHECK(deallocs == before);                /* the copied block keeps it alive */
    Block_release(kept);
    CHECK(deallocs == before + 1);

    [c release];
}

/* ---- copy properties and copy associations ---- */

@interface Box : NSObject {
@public
    int n;
}
@end
@implementation Box
- (id)copyWithZone:(struct _NSZone *)zone {
    (void)zone;
    Box *b = [[Box alloc] init];
    b->n = n + 100;
    return b;
}
- (void)dealloc { deallocs++; [super dealloc]; }
@end

@interface Holder : NSObject
@property (nonatomic, copy) id box;
@property (atomic, retain) id atomicBox;
@end
@implementation Holder
@synthesize box = _box;
@synthesize atomicBox = _atomicBox;
- (void)dealloc { [_box release]; [_atomicBox release]; [super dealloc]; }
@end

static void testCopies(void) {
    int before = deallocs;
    Holder *h = [[Holder alloc] init];
    Box *b = [[Box alloc] init];
    b->n = 1;
    h.box = b;
    CHECK(h.box != b && ((Box *)h.box)->n == 101 && [b retainCount] == 1);
    h.box = nil;
    CHECK(deallocs == before + 1 && h.box == nil);   /* the copy went */

    void *pool = objc_autoreleasePoolPush();
    h.atomicBox = b;
    CHECK([b retainCount] == 2);
    id got = h.atomicBox;                     /* an atomic getter hands back retained and autoreleased */
    CHECK(got == b && [b retainCount] == 3);
    objc_autoreleasePoolPop(pool);
    CHECK([b retainCount] == 2);

    static char copyKey;
    objc_setAssociatedObject(h, &copyKey, b, OBJC_ASSOCIATION_COPY_NONATOMIC);
    Box *associated = objc_getAssociatedObject(h, &copyKey);
    CHECK(associated != b && associated->n == 101 && [b retainCount] == 2);
    [h release];                              /* takes the association's copy and atomicBox's retain */
    CHECK(deallocs == before + 2 && [b retainCount] == 1);
    [b release];
    CHECK(deallocs == before + 3);
}

/* ---- instances in caller-owned storage ---- */

static id mutated;
static void onMutation(id obj) { mutated = obj; }

static void testInstanceStorage(void) {
    void *bytes = calloc(1, class_getInstanceSize([Tracked class]));
    id o = objc_constructInstance([Tracked class], bytes);
    CHECK(o == (id)bytes && object_getClass(o) == [Tracked class]);
    static char key;
    Tracked *held = [[Tracked alloc] init];
    objc_setAssociatedObject(o, &key, held, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [held release];
    id weak = nil;
    objc_initWeak(&weak, o);
    int before = deallocs;
    CHECK(objc_destructInstance(o) == bytes);
    CHECK(deallocs == before + 1);            /* the association went with it; o's dealloc did not run */
    CHECK(weak == nil);
    free(bytes);

    Box *b = [[Box alloc] init];
    b->n = 5;
    [b retain];
    Box *c = object_copy(b, class_getInstanceSize([Box class]));
    CHECK(c != b && object_getClass(c) == [Box class] && c->n == 5);
    CHECK([c retainCount] == 1);              /* a fresh object, whatever the original's count */
    c->n = 6;
    CHECK(b->n == 5);
    [c release];
    [b release];
    [b release];

    objc_setEnumerationMutationHandler(onMutation);
    objc_enumerationMutation((id)[Tracked class]);
    CHECK(mutated == (id)[Tracked class]);
    objc_setEnumerationMutationHandler(NULL);
}

/* ---- class methods resolved on first use ---- */

static int lazyAnswerImp(id self, SEL _cmd) { (void)self; (void)_cmd; return 42; }
static int resolveCalls;

@interface Lazy : NSObject
@end
@implementation Lazy
+ (BOOL)resolveClassMethod:(SEL)sel {
    resolveCalls++;
    if (sel == @selector(lazyAnswer)) {
        class_addMethod(object_getClass(self), sel, (IMP)lazyAnswerImp, "i8@0:4");
        return YES;
    }
    return [super resolveClassMethod:sel];
}
@end

static void testClassMethodResolution(void) {
    CHECK([Lazy respondsToSelector:@selector(lazyAnswer)]);
    CHECK([Lazy lazyAnswer] == 42);
    CHECK([Lazy lazyAnswer] == 42);
    CHECK(resolveCalls == 1);                 /* resolved once, then found */
    CHECK(![Lazy instancesRespondToSelector:@selector(lazyAnswer)]);
    CHECK(class_getClassMethod([Lazy class], @selector(lazyAnswer)) != NULL);
}

int main(void) {
    testLoadAndInitialize();
    testBuiltClass();
    testAutoreleasePools();
    testWeakAroundDealloc();
    testCustomRetainRelease();
    testBlockCaptures();
    testCopies();
    testInstanceStorage();
    testClassMethodResolution();
    if (failures) { printf("%d failures\n", failures); return 1; }
    printf("test_lifecycle: ok\n");
    return 0;
}
