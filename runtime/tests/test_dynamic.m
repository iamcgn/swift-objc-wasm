// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
/* Objective-C level runtime test of changes made while a program runs: method caches that must
   forget an implementation once it is replaced, exchanged or overridden (instance and class
   methods, down the subclass tree), a class moved under another superclass, protocols built at
   run time (methods, properties, incorporated protocols, conformance through them), and
   properties replaced in place. Needs a clang that targets this runtime on wasm (WITH_OBJC=1 in
   run.sh). */
#import <objc/NSObject.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); failures++; } } while (0)

/* Selectors that only exist at run time, declared so that sends type-check. */
@interface NSObject (DynamicDecls)
- (int)added;
- (char)who;
+ (char)whoClass;
@end

/* ---- method caches ---- */

@interface Greeter : NSObject
- (int)value;
- (int)left;
- (int)right;
+ (int)kind;
@end
@implementation Greeter
- (int)value { return 1; }
- (int)left { return 10; }
- (int)right { return 20; }
+ (int)kind { return 100; }
@end

@interface SubGreeter : Greeter
@end
@implementation SubGreeter
@end

@interface LeafGreeter : SubGreeter
@end
@implementation LeafGreeter
@end

static int two(id self, SEL _cmd) { (void)self; (void)_cmd; return 2; }
static int three(id self, SEL _cmd) { (void)self; (void)_cmd; return 3; }
static int four(id self, SEL _cmd) { (void)self; (void)_cmd; return 4; }
static int five(id self, SEL _cmd) { (void)self; (void)_cmd; return 5; }
static int classTwoHundred(id self, SEL _cmd) { (void)self; (void)_cmd; return 200; }
static int classThreeHundred(id self, SEL _cmd) { (void)self; (void)_cmd; return 300; }

static void testCaches(void) {
    Greeter *g = [Greeter new];
    SubGreeter *s = [SubGreeter new];
    LeafGreeter *l = [LeafGreeter new];
    SEL value = @selector(value);

    /* Warm every cache, then change the implementation behind it. */
    CHECK([g value] == 1 && [g value] == 1 && [s value] == 1 && [l value] == 1);
    Method m = class_getInstanceMethod([Greeter class], value);
    IMP original = method_setImplementation(m, (IMP)two);
    CHECK([g value] == 2 && [s value] == 2 && [l value] == 2);

    /* An override added to a subclass after its cache holds the inherited one. */
    CHECK(class_addMethod([SubGreeter class], value, (IMP)three, "i@:"));
    CHECK(!class_addMethod([SubGreeter class], value, (IMP)four, "i@:"));   /* already there */
    CHECK([g value] == 2 && [s value] == 3 && [l value] == 3);

    /* Replacing the superclass's method leaves the override alone. */
    CHECK(class_replaceMethod([Greeter class], value, (IMP)four, "i@:") == (IMP)two);
    CHECK([g value] == 4 && [s value] == 3 && [l value] == 3);
    CHECK(class_getMethodImplementation([LeafGreeter class], value) == (IMP)three);

    /* Exchanged implementations, after both were cached. */
    CHECK([l left] == 10 && [l right] == 20);
    method_exchangeImplementations(class_getInstanceMethod([Greeter class], @selector(left)),
                                   class_getInstanceMethod([Greeter class], @selector(right)));
    CHECK([g left] == 20 && [l left] == 20 && [l right] == 10);
    method_exchangeImplementations(class_getInstanceMethod([Greeter class], @selector(left)),
                                   class_getInstanceMethod([Greeter class], @selector(right)));
    CHECK([l left] == 10 && [l right] == 20);

    /* A selector no class had: not answered, then answered once added. */
    SEL added = sel_registerName("added");
    CHECK(![l respondsToSelector:added] && !class_respondsToSelector([LeafGreeter class], added));
    CHECK(class_addMethod([Greeter class], added, (IMP)five, "i@:"));
    CHECK([l respondsToSelector:added] && [l added] == 5 && [s added] == 5);

    /* Class methods: the metaclass's subclasses forget an inherited class method too. */
    Class meta = object_getClass([Greeter class]);
    CHECK([LeafGreeter kind] == 100 && [SubGreeter kind] == 100);
    CHECK(class_addMethod(object_getClass([SubGreeter class]), @selector(kind), (IMP)classTwoHundred, "i@:"));
    CHECK([Greeter kind] == 100 && [SubGreeter kind] == 200 && [LeafGreeter kind] == 200);
    CHECK(class_replaceMethod(meta, @selector(kind), (IMP)classThreeHundred, "i@:") != NULL);
    CHECK([Greeter kind] == 300 && [LeafGreeter kind] == 200);

    /* class_replaceMethod changed the same method, so restoring through it undoes both. */
    CHECK(method_getImplementation(m) == (IMP)four);
    method_setImplementation(m, original);
    CHECK([g value] == 1 && [s value] == 3);
    [g release]; [s release]; [l release];
}

/* ---- class_setSuperclass ---- */

@interface OldBase : NSObject
@end
@implementation OldBase
- (char)who { return 'O'; }
+ (char)whoClass { return 'o'; }
@end

@interface NewBase : NSObject
@end
@implementation NewBase
- (char)who { return 'N'; }
+ (char)whoClass { return 'n'; }
@end

@interface Mover : OldBase
@end
@implementation Mover
@end

static void testSetSuperclass(void) {
    Mover *m = [Mover new];
    CHECK([m who] == 'O' && [Mover whoClass] == 'o');
    CHECK([m isKindOfClass:[OldBase class]] && ![m isKindOfClass:[NewBase class]]);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    Class old = class_setSuperclass([Mover class], [NewBase class]);
#pragma clang diagnostic pop
    CHECK(old == [OldBase class]);
    CHECK(class_getSuperclass([Mover class]) == [NewBase class]);
    CHECK(class_getSuperclass(object_getClass([Mover class])) == object_getClass([NewBase class]));
    CHECK([m who] == 'N' && [Mover whoClass] == 'n');   /* both caches were warm */
    CHECK([m isKindOfClass:[NewBase class]] && ![m isKindOfClass:[OldBase class]]);
    CHECK([Mover isSubclassOfClass:[NewBase class]] && ![Mover isSubclassOfClass:[OldBase class]]);

    /* The old superclass no longer lists it among its subclasses: a method added there later
       doesn't reach it. */
    CHECK(class_addMethod([OldBase class], @selector(added), (IMP)five, "i@:"));
    CHECK(![m respondsToSelector:@selector(added)]);
    [m release];
}

/* ---- protocols built at run time ---- */

@interface Adopter : NSObject
@end
@implementation Adopter
@end

@interface SubAdopter : Adopter
@end
@implementation SubAdopter
@end

static BOOL listHas(Protocol **list, unsigned n, Protocol *p) {
    for (unsigned i = 0; i < n; i++) if (protocol_isEqual(list[i], p)) return YES;
    return NO;
}

static void testRuntimeProtocols(void) {
    Protocol *base = objc_allocateProtocol("DynamicBase");
    CHECK(base != NULL);
    CHECK(objc_getProtocol("DynamicBase") == NULL);   /* not until registered */
    SEL ping = sel_registerName("ping"), make = sel_registerName("make");
    protocol_addMethodDescription(base, ping, "v@:", YES, YES);
    protocol_addMethodDescription(base, make, "@@:", NO, NO);
    objc_property_attribute_t attrs[] = { { "T", "@\"NSString\"" }, { "C", "" }, { "N", "" } };
    protocol_addProperty(base, "title", attrs, 3, YES, YES);
    objc_registerProtocol(base);

    CHECK(objc_getProtocol("DynamicBase") == base);
    CHECK(objc_allocateProtocol("DynamicBase") == NULL);   /* the name is taken */
    CHECK(strcmp(protocol_getName(base), "DynamicBase") == 0);

    /* Registered protocols can't change. */
    protocol_addMethodDescription(base, sel_registerName("late"), "v@:", YES, YES);
    unsigned n = 0;
    struct objc_method_description *required = protocol_copyMethodDescriptionList(base, YES, YES, &n);
    CHECK(n == 1 && required && required[0].name == ping && strcmp(required[0].types, "v@:") == 0);
    free(required);
    struct objc_method_description *optionalClass = protocol_copyMethodDescriptionList(base, NO, NO, &n);
    CHECK(n == 1 && optionalClass && optionalClass[0].name == make);
    free(optionalClass);
    CHECK(protocol_getMethodDescription(base, ping, NO, YES).name == NULL);   /* not optional */

    objc_property_t title = protocol_getProperty(base, "title", YES, YES);
    CHECK(title != NULL && strcmp(property_getName(title), "title") == 0);
    char *copyAttr = title ? property_copyAttributeValue(title, "C") : NULL;
    CHECK(copyAttr && copyAttr[0] == '\0');
    free(copyAttr);

    /* A protocol that incorporates the first. */
    Protocol *child = objc_allocateProtocol("DynamicChild");
    protocol_addProtocol(child, base);
    protocol_addMethodDescription(child, sel_registerName("pong"), "v@:", YES, YES);
    objc_registerProtocol(child);
    CHECK(protocol_conformsToProtocol(child, base) && !protocol_conformsToProtocol(base, child));
    CHECK(protocol_getMethodDescription(child, ping, YES, YES).name == ping);   /* through base */
    unsigned pn = 0;
    Protocol **incorporated = protocol_copyProtocolList(child, &pn);
    CHECK(pn == 1 && incorporated && incorporated[0] == base);
    free(incorporated);

    /* A class adopting the child conforms to both; its subclass answers through it. */
    CHECK(!class_conformsToProtocol([Adopter class], base));
    CHECK(class_addProtocol([Adopter class], child));
    CHECK(!class_addProtocol([Adopter class], child));   /* already adopted */
    CHECK(class_conformsToProtocol([Adopter class], child) && class_conformsToProtocol([Adopter class], base));
    CHECK(!class_conformsToProtocol([SubAdopter class], base));   /* the class's own list only */
    CHECK([SubAdopter conformsToProtocol:base] && [[SubAdopter new] conformsToProtocol:child]);

    unsigned all = 0;
    Protocol **everything = objc_copyProtocolList(&all);
    CHECK(listHas(everything, all, base) && listHas(everything, all, child));
    free(everything);

    /* A protocol never registered isn't found, and its name stays free. */
    Protocol *draft = objc_allocateProtocol("DynamicDraft");
    CHECK(draft != NULL && objc_getProtocol("DynamicDraft") == NULL);
}

/* ---- class_replaceProperty ---- */

@interface Holder : NSObject
@property (nonatomic) int count;
@end
@implementation Holder
@end

static void testReplaceProperty(void) {
    objc_property_t count = class_getProperty([Holder class], "count");
    char *type = count ? property_copyAttributeValue(count, "T") : NULL;
    CHECK(type && strcmp(type, "i") == 0);
    free(type);

    objc_property_attribute_t wide[] = { { "T", "q" }, { "N", "" }, { "R", "" } };
    class_replaceProperty([Holder class], "count", wide, 3);
    count = class_getProperty([Holder class], "count");
    type = count ? property_copyAttributeValue(count, "T") : NULL;
    CHECK(type && strcmp(type, "q") == 0);
    free(type);
    char *readonly = count ? property_copyAttributeValue(count, "R") : NULL;
    CHECK(readonly != NULL);
    free(readonly);
    unsigned n = 0;
    objc_property_t *props = class_copyPropertyList([Holder class], &n);
    CHECK(n == 1);   /* replaced, not added */
    free(props);

    /* Replacing a property the class doesn't have adds it. */
    objc_property_attribute_t flag[] = { { "T", "B" } };
    class_replaceProperty([Holder class], "enabled", flag, 1);
    CHECK(class_getProperty([Holder class], "enabled") != NULL);
    props = class_copyPropertyList([Holder class], &n);
    CHECK(n == 2);
    free(props);
    CHECK(!class_addProperty([Holder class], "enabled", flag, 1));   /* now taken */
}

int main(void) {
    testCaches();
    testSetSuperclass();
    testRuntimeProtocols();
    testReplaceProperty();
    if (failures) { printf("%d failures\n", failures); return 1; }
    printf("test_dynamic: ok\n");
    return 0;
}
