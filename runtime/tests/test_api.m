// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
/* Objective-C level runtime test of the entry points that the other tests leave out: the helpers
   behind synthesized properties (strong, copied and struct, atomic and not), ivars read and
   written by name, ivar layouts and class versions, method return and argument types, the
   compiler's alloc / new / self / class / isKindOfClass / respondsToSelector shortcuts, super
   lookups, selector lookups, protocol property lists, image names, the retain-autorelease
   helpers, the root retain-count functions, object_dispose and the weak "OrNil" variants.
   Needs a clang that targets this runtime on wasm (WITH_OBJC=1 in run.sh). */
#import <objc/NSObject.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); failures++; } } while (0)

/* Runtime entry points the headers keep private or that clang only emits for newer targets.
   The property helpers take bool flags here, as clang declares them for the accessors it
   synthesizes in this same file: with BOOL (signed char) the two declarations disagree and the
   WebAssembly backend turns the accessors' calls into traps. */
void *objc_autoreleasePoolPush(void);
void objc_autoreleasePoolPop(void *pool);
id objc_retainAutorelease(id obj);
id objc_retainAutoreleaseReturnValue(id obj);
id objc_unsafeClaimAutoreleasedReturnValue(id obj);
id objc_alloc(Class cls);
id objc_allocWithZone(Class cls);
id objc_alloc_init(Class cls);
id objc_opt_new(Class cls);
id objc_opt_self(id obj);
Class objc_opt_class(id obj);
BOOL objc_opt_isKindOfClass(id obj, Class cls);
BOOL objc_opt_respondsToSelector(id obj, SEL sel);
id objc_getProperty(id self, SEL _cmd, ptrdiff_t offset, bool atomic);
void objc_setProperty(id self, SEL _cmd, ptrdiff_t offset, id newValue, bool atomic, bool shouldCopy);
void objc_setProperty_atomic(id self, SEL _cmd, id newValue, ptrdiff_t offset);
void objc_setProperty_nonatomic(id self, SEL _cmd, id newValue, ptrdiff_t offset);
void objc_setProperty_atomic_copy(id self, SEL _cmd, id newValue, ptrdiff_t offset);
void objc_setProperty_nonatomic_copy(id self, SEL _cmd, id newValue, ptrdiff_t offset);
void objc_copyStruct(void *dest, const void *src, ptrdiff_t size, bool atomic, bool hasStrong);
IMP objc_msgLookupSuper2(struct objc_super *super, SEL sel);
id _objc_rootRetain(id obj);
void _objc_rootRelease(id obj);
bool _objc_rootReleaseWasZero(id obj);
uintptr_t _objc_rootRetainCount(id obj);
bool _objc_rootTryRetain(id obj);
bool _objc_rootIsDeallocating(id obj);
id _objc_rootInit(id obj);
uintptr_t _objc_rootHash(id obj);
void *_objc_rootZone(id obj);
id objc_storeWeakOrNil(id *location, id obj);
id objc_initWeakOrNil(id *location, id val);
void objc_destroyWeak(id *location);
id objc_loadWeakRetained(id *location);

static int deallocs;
static int copies;

/* A value class that counts its copies and its deallocations. */
@interface Box : NSObject {
@public
    int value;
}
+ (instancetype)boxWith:(int)v;
@end
@implementation Box
+ (instancetype)boxWith:(int)v { Box *b = [self new]; b->value = v; return b; }
- (id)copyWithZone:(void *)zone { (void)zone; copies++; return [Box boxWith:value]; }
- (void)dealloc { deallocs++; [super dealloc]; }
@end

/* ---- synthesized properties ---- */

typedef struct { int x, y, z; } Triple;

@interface Holder : NSObject
@property (atomic, retain) Box *atomicStrong;
@property (nonatomic, retain) Box *plainStrong;
@property (atomic, copy) Box *atomicCopy;
@property (nonatomic, copy) Box *plainCopy;
@property (atomic) Triple triple;
@end
@implementation Holder
@synthesize atomicStrong, plainStrong, atomicCopy, plainCopy, triple;
- (void)dealloc {
    [atomicStrong release]; [plainStrong release]; [atomicCopy release]; [plainCopy release];
    [super dealloc];
}
@end

static void testProperties(void) {
    printf("-- testProperties\n");
    int before = deallocs;
    void *pool = objc_autoreleasePoolPush();
    Holder *h = [Holder new];
    Box *a = [Box boxWith:1];

    h.atomicStrong = a;
    CHECK(h.atomicStrong == a);
    CHECK([a retainCount] >= 2);
    h.plainStrong = a;
    CHECK(h.plainStrong == a);

    int copiesBefore = copies;
    h.atomicCopy = a;
    CHECK(copies == copiesBefore + 1);
    CHECK(h.atomicCopy != a && h.atomicCopy->value == 1);
    h.plainCopy = a;
    CHECK(copies == copiesBefore + 2);
    CHECK(h.plainCopy != a && h.plainCopy->value == 1);

    /* Replacing a value releases the old one: the copies go as soon as they are replaced. */
    int mid = deallocs;
    h.atomicCopy = nil;
    h.plainCopy = nil;
    objc_autoreleasePoolPop(pool);           /* atomic getters retain-autorelease what they return */
    CHECK(deallocs == mid + 2);
    CHECK(h.atomicCopy == nil && h.plainCopy == nil);

    pool = objc_autoreleasePoolPush();
    h.atomicStrong = nil;
    h.plainStrong = nil;
    objc_autoreleasePoolPop(pool);
    CHECK([a retainCount] == 1);

    Triple t = { 7, 8, 9 };
    h.triple = t;
    Triple back = h.triple;
    CHECK(back.x == 7 && back.y == 8 && back.z == 9);

    /* The helpers called directly, on the ivar of the atomicStrong property. */
    Ivar iv = class_getInstanceVariable([Holder class], "atomicStrong");
    CHECK(iv != NULL);
    ptrdiff_t off = ivar_getOffset(iv);
    SEL s = @selector(setAtomicStrong:);
    objc_setProperty(h, s, off, a, YES, 0);
    CHECK([a retainCount] == 2);
    pool = objc_autoreleasePoolPush();
    CHECK(objc_getProperty(h, @selector(atomicStrong), off, YES) == a);
    CHECK([a retainCount] == 3);             /* held by the pool until it drains */
    objc_autoreleasePoolPop(pool);
    CHECK([a retainCount] == 2);
    CHECK(objc_getProperty(h, @selector(atomicStrong), off, NO) == a);
    CHECK([a retainCount] == 2);
    objc_setProperty_nonatomic(h, s, nil, off);
    CHECK([a retainCount] == 1);
    objc_setProperty_atomic(h, s, a, off);
    CHECK([a retainCount] == 2);
    objc_setProperty_atomic(h, s, a, off);   /* setting the same value keeps it alive */
    CHECK([a retainCount] == 2);
    copiesBefore = copies;
    objc_setProperty_atomic_copy(h, s, a, off);
    CHECK(copies == copiesBefore + 1 && [a retainCount] == 1);
    objc_setProperty_nonatomic_copy(h, s, a, off);
    CHECK(copies == copiesBefore + 2);
    objc_setProperty_nonatomic(h, s, nil, off);

    Triple src = { 1, 2, 3 }, dst = { 0, 0, 0 };
    objc_copyStruct(&dst, &src, sizeof(Triple), YES, NO);
    CHECK(dst.x == 1 && dst.y == 2 && dst.z == 3);

    [a release];
    [h release];
    CHECK(deallocs == before + 5);           /* a and the four copies */
}

/* ---- ivars by name, layouts, versions ---- */

@interface Fields : NSObject {
@public
    int count;
    id thing;
    void *raw;
}
@end
@implementation Fields
@end

static void testIvars(void) {
    printf("-- testIvars\n");
    Fields *f = [Fields new];
    Box *b = [Box boxWith:3];

    void *out = (void *)1;
    CHECK(object_setInstanceVariable(f, "raw", (void *)0x1234) != NULL);
    CHECK(f->raw == (void *)0x1234);
    CHECK(object_getInstanceVariable(f, "raw", &out) != NULL && out == (void *)0x1234);
    CHECK(object_getInstanceVariable(f, "missing", &out) == NULL);
    CHECK(object_setInstanceVariable(f, "missing", NULL) == NULL);
    CHECK(object_getInstanceVariable(nil, "raw", &out) == NULL);

    CHECK(object_setInstanceVariable(f, "thing", b) != NULL);   /* unretained */
    CHECK(f->thing == b && [b retainCount] == 1);
    f->thing = nil;
    CHECK(object_setInstanceVariableWithStrongDefault(f, "thing", b) != NULL);
    CHECK(f->thing == b && [b retainCount] == 2);
    CHECK(object_setInstanceVariableWithStrongDefault(f, "thing", nil) != NULL);
    CHECK(f->thing == nil && [b retainCount] == 1);

    CHECK(class_getClassVariable([Fields class], "count") == NULL);   /* metaclasses hold no ivars */
    CHECK(class_getClassVariable(Nil, "count") == NULL);

    Class c = objc_allocateClassPair([NSObject class], "LaidOut", 0);
    CHECK(class_addIvar(c, "a", sizeof(id), sizeof(id) == 8 ? 3 : 2, "@"));
    static const uint8_t strong[] = { 0x01, 0x00 };
    static const uint8_t weak[] = { 0x11, 0x00 };
    class_setIvarLayout(c, strong);
    class_setWeakIvarLayout(c, weak);
    CHECK(class_getIvarLayout(c) == strong);
    CHECK(class_getWeakIvarLayout(c) == weak);
    objc_registerClassPair(c);
    CHECK(class_getIvarLayout(c) == strong);
    CHECK(class_getIvarLayout(Nil) == NULL && class_getWeakIvarLayout(Nil) == NULL);

    CHECK(class_getVersion([Fields class]) == 0);
    class_setVersion([Fields class], 42);
    CHECK(class_getVersion([Fields class]) == 42);
    CHECK(class_getVersion([NSObject class]) == 0);   /* not inherited */
    CHECK(class_getVersion(Nil) == 0);

    [b release];
    [f release];
}

/* ---- method types ---- */

@interface Typed : NSObject
- (double)scale:(int)by with:(id)other;
@end
@implementation Typed
- (double)scale:(int)by with:(id)other { (void)other; return by * 1.5; }
@end

static void testMethodTypes(void) {
    printf("-- testMethodTypes\n");
    Method m = class_getInstanceMethod([Typed class], @selector(scale:with:));
    CHECK(m != NULL);
    char buf[16];
    method_getReturnType(m, buf, sizeof buf);  CHECK(strcmp(buf, "d") == 0);
    method_getArgumentType(m, 0, buf, sizeof buf); CHECK(strcmp(buf, "@") == 0);
    method_getArgumentType(m, 1, buf, sizeof buf); CHECK(strcmp(buf, ":") == 0);
    method_getArgumentType(m, 2, buf, sizeof buf); CHECK(strcmp(buf, "i") == 0);
    method_getArgumentType(m, 3, buf, sizeof buf); CHECK(strcmp(buf, "@") == 0);
    strcpy(buf, "x");
    method_getArgumentType(m, 4, buf, sizeof buf); CHECK(buf[0] == 0);   /* past the end */
    char tiny[1] = { 'x' };
    method_getReturnType(m, tiny, sizeof tiny); CHECK(tiny[0] == 0);     /* truncated to fit */

    struct objc_method_description *d = method_getDescription(m);
    CHECK(d->name == method_getName(m));
    CHECK(strcmp(d->types, method_getTypeEncoding(m)) == 0);
}

/* ---- compiler shortcuts ---- */

static int allocCalls, newCalls, initCalls;

@interface Counted : NSObject
@end
@implementation Counted
+ (id)alloc { allocCalls++; return [super alloc]; }
+ (id)new { newCalls++; return [super new]; }
- (id)init { initCalls++; return [super init]; }
@end

@interface Pretender : NSObject
@end
@implementation Pretender
- (Class)class { return [Counted class]; }
- (BOOL)isKindOfClass:(Class)cls { return cls == [Counted class] || [super isKindOfClass:cls]; }
- (BOOL)respondsToSelector:(SEL)sel { return sel == @selector(fly) || [super respondsToSelector:sel]; }
@end

@interface NSObject (FlyDecl)
- (void)fly;
@end

static void testShortcuts(void) {
    printf("-- testShortcuts\n");
    allocCalls = newCalls = initCalls = 0;
    id a = objc_alloc([Counted class]);
    CHECK(a && allocCalls == 1 && initCalls == 0 && object_getClass(a) == [Counted class]);
    [a release];
    id z = objc_allocWithZone([Counted class]);
    CHECK(z && object_getClass(z) == [Counted class]);
    [z release];
    id ai = objc_alloc_init([Counted class]);
    CHECK(ai && allocCalls == 2 && initCalls == 1);
    [ai release];
    id n = objc_opt_new([Counted class]);
    CHECK(n && newCalls == 1);
    [n release];
    CHECK(objc_alloc(Nil) == nil && objc_opt_new(Nil) == nil);

    Pretender *p = [Pretender new];
    CHECK(objc_opt_self(p) == p);
    CHECK(objc_opt_class(p) == [Counted class]);           /* goes through -class */
    CHECK(object_getClass(p) == [Pretender class]);
    CHECK(objc_opt_isKindOfClass(p, [Counted class]));
    CHECK(objc_opt_isKindOfClass(p, [NSObject class]));
    CHECK(!objc_opt_isKindOfClass(p, [Typed class]));
    CHECK(objc_opt_respondsToSelector(p, @selector(fly)));
    CHECK(objc_opt_respondsToSelector(p, @selector(description)));
    CHECK(!objc_opt_respondsToSelector(p, @selector(scale:with:)));
    CHECK(objc_opt_class(nil) == Nil && objc_opt_self(nil) == nil);
    CHECK(!objc_opt_isKindOfClass(nil, [NSObject class]));
    CHECK(!objc_opt_respondsToSelector(nil, @selector(description)));
    [p release];
}

/* ---- super lookups ---- */

@interface Base : NSObject
- (int)level;
@end
@implementation Base
- (int)level { return 1; }
@end
@interface Middle : Base
@end
@implementation Middle
- (int)level { return 2; }
@end
@interface Top : Middle
@end
@implementation Top
- (int)level { return 3 + [super level]; }
@end

static void testSuperLookup(void) {
    printf("-- testSuperLookup\n");
    Top *t = [Top new];
    CHECK([t level] == 5);
    struct objc_super sup = { t, [Top class] };                /* super2: the current class */
    IMP imp = objc_msgLookupSuper2(&sup, @selector(level));
    CHECK(imp == class_getMethodImplementation([Middle class], @selector(level)));
    CHECK(((int (*)(id, SEL))imp)(t, @selector(level)) == 2);
    struct objc_super sup2 = { t, [Middle class] };
    imp = objc_msgLookupSuper2(&sup2, @selector(level));
    CHECK(((int (*)(id, SEL))imp)(t, @selector(level)) == 1);
    [t release];
}

/* ---- selectors ---- */

static void testSelectors(void) {
    printf("-- testSelectors\n");
    SEL a = sel_getUid("apiTestSelector:");
    CHECK(a == sel_registerName("apiTestSelector:"));
    CHECK(strcmp(sel_getName(a), "apiTestSelector:") == 0);
    CHECK(sel_isMapped(a));
    CHECK(sel_isMapped(@selector(description)));
    CHECK(!sel_isMapped((SEL)"neverRegisteredAnywhere:"));
    SEL none = NULL;
    CHECK(!sel_isMapped(none));
}

/* ---- protocol property lists ---- */

@protocol Shaped
@property (readonly) int sides;
@optional
@property (readonly) int corners;
@required
@property (class, readonly) int kinds;
@end

@interface Square : NSObject <Shaped>
@end
@implementation Square
- (int)sides { return 4; }
+ (int)kinds { return 1; }
@end

static int hasProperty(objc_property_t *list, unsigned n, const char *name) {
    for (unsigned i = 0; i < n; i++) if (strcmp(property_getName(list[i]), name) == 0) return 1;
    return 0;
}

static void testProtocolProperties(void) {
    printf("-- testProtocolProperties\n");
    Protocol *p = @protocol(Shaped);
    CHECK([[Square new] sides] == 4);   /* keeps the protocol and class in the image */
    unsigned n = 99;
    objc_property_t *l = protocol_copyPropertyList(p, &n);
    /* Protocol metadata keeps one list of instance properties, @optional ones included, and
       optional property lists are not supported, as on Apple's runtime. */
    CHECK(n == 2 && l && hasProperty(l, n, "sides") && hasProperty(l, n, "corners") && l[n] == NULL);
    free(l);
    l = protocol_copyPropertyList2(p, &n, NO, YES);
    CHECK(n == 0 && l == NULL);
    l = protocol_copyPropertyList2(p, &n, YES, NO);
    CHECK(n == 1 && hasProperty(l, n, "kinds"));
    free(l);
    l = protocol_copyPropertyList2(p, &n, NO, NO);
    CHECK(n == 0 && l == NULL);
    Protocol *noProto = NULL;
    l = protocol_copyPropertyList(noProto, &n);
    CHECK(n == 0 && l == NULL);
}

/* ---- images ---- */

static void testImages(void) {
    printf("-- testImages\n");
    unsigned n = 0;
    const char **images = objc_copyImageNames(&n);
    CHECK(n >= 1 && images && images[n] == NULL);
    const char *mine = class_getImageName([Square class]);
    CHECK(mine != NULL);
    int listed = 0;
    for (unsigned i = 0; i < n; i++) if (strcmp(images[i], mine) == 0) listed = 1;
    CHECK(listed);
    unsigned count = 0;
    const char **names = objc_copyClassNamesForImage(mine, &count);
    int found = 0;
    for (unsigned i = 0; i < count; i++) if (strcmp(names[i], "Square") == 0) found = 1;
    CHECK(found && names[count] == NULL);
    CHECK(class_getImageName(Nil) == NULL);
    free(names);
    free(images);
}

/* ---- retain helpers and the root functions ---- */

static void testRetainHelpers(void) {
    printf("-- testRetainHelpers\n");
    int before = deallocs;
    Box *b = [Box boxWith:9];
    void *pool = objc_autoreleasePoolPush();
    CHECK(objc_retainAutorelease(b) == b && [b retainCount] == 2);
    CHECK(objc_retainAutoreleaseReturnValue(b) == b && [b retainCount] == 3);
    CHECK(objc_unsafeClaimAutoreleasedReturnValue(b) == b && [b retainCount] == 3);
    CHECK(objc_retainAutorelease(nil) == nil);
    objc_autoreleasePoolPop(pool);
    CHECK([b retainCount] == 1);

    CHECK(_objc_rootRetain(b) == b && _objc_rootRetainCount(b) == 2);
    CHECK(!_objc_rootReleaseWasZero(b) && _objc_rootRetainCount(b) == 1);
    CHECK(_objc_rootTryRetain(b) && _objc_rootRetainCount(b) == 2);
    _objc_rootRelease(b);
    CHECK(_objc_rootRetainCount(b) == 1 && !_objc_rootIsDeallocating(b));
    CHECK(_objc_rootInit(b) == b);
    CHECK(_objc_rootHash(b) == (uintptr_t)b && _objc_rootZone(b) == NULL);
    [b release];
    CHECK(deallocs == before + 1);
}

/* ---- object_dispose and the weak OrNil variants ---- */

static void testDisposeAndWeak(void) {
    printf("-- testDisposeAndWeak\n");
    static char key;
    int before = deallocs;
    Box *target = [Box boxWith:1];
    Box *attached = [Box boxWith:2];
    objc_setAssociatedObject(target, &key, attached, OBJC_ASSOCIATION_RETAIN);
    [attached release];                       /* the association keeps it */
    CHECK(deallocs == before);

    id w1 = nil, w2 = nil;
    CHECK(objc_initWeakOrNil(&w1, target) == target);
    CHECK(objc_initWeakOrNil(&w2, nil) == nil && w2 == nil);
    CHECK(objc_storeWeakOrNil(&w2, target) == target);
    id strong = objc_loadWeakRetained(&w2);
    CHECK(strong == target);
    [strong release];

    object_dispose(target);                   /* no -dealloc, but weak and associated go */
    CHECK(deallocs == before + 1);            /* attached, not target */
    CHECK(objc_loadWeakRetained(&w1) == nil);
    CHECK(objc_loadWeakRetained(&w2) == nil);
    objc_destroyWeak(&w1);
    objc_destroyWeak(&w2);
    CHECK(object_dispose(nil) == nil);
}

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);   /* so a trap still shows how far the test got */
    testProperties();
    testIvars();
    testMethodTypes();
    testShortcuts();
    testSuperLookup();
    testSelectors();
    testProtocolProperties();
    testImages();
    testRetainHelpers();
    testDisposeAndWeak();
    if (failures) { printf("%d failure(s)\n", failures); return 1; }
    printf("test_api ok\n");
    return 0;
}
