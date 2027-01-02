#!/usr/bin/env python3
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
"""Apply the libobjc-wasm standard-library build patches to the swift checkout.
Idempotent. Usage: apply-stdlib-patches.py [SWIFT_SOURCE]"""
import os, sys, shutil

root = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/Development/swift-source")
here = os.path.dirname(os.path.abspath(__file__))
repo = os.path.dirname(here)

def patch(path, edits):
    p = os.path.join(root, path)
    s = open(p).read()
    changed = False
    for old, new, marker in edits:
        if marker in s:
            continue
        if old not in s:
            sys.exit(f"{path}: anchor not found:\n{old[:300]}")
        s = s.replace(old, new, 1)
        changed = True
    if changed:
        open(p, "w").write(s)
    print(("patched " if changed else "already patched ") + path)
    return changed

# C/C++/ObjC++ flags for the WASI runtime build with interop on.
patch("swift/stdlib/cmake/modules/AddSwiftStdlib.cmake", [
("""  if(NOT SWIFT_STDLIB_ENABLE_OBJC_INTEROP)
    list(APPEND result "-DSWIFT_OBJC_INTEROP=0")
  endif()
""",
"""  if(NOT SWIFT_STDLIB_ENABLE_OBJC_INTEROP)
    list(APPEND result "-DSWIFT_OBJC_INTEROP=0")
  elseif("${CFLAGS_SDK}" STREQUAL "WASI")
    # libobjc-wasm: Objective-C interop on WebAssembly. The is-Swift bit the
    # compiler emits off-Darwin is 2; the runtime's non-Apple default is 1.
    list(APPEND result "-DSWIFT_OBJC_INTEROP=1" "-DSWIFT_CLASS_IS_SWIFT_MASK=2ULL"
         "-fobjc-runtime=ios-7.0")
    if(SWIFT_WASI_OBJC_INCLUDE_DIR)
      list(APPEND result "-I${SWIFT_WASI_OBJC_INCLUDE_DIR}")
    endif()
    if(SWIFT_WASI_OBJC_SHIMS_DIR)
      list(APPEND result "-I${SWIFT_WASI_OBJC_SHIMS_DIR}")
    endif()
  endif()
""",
'list(APPEND result "-DSWIFT_OBJC_INTEROP=1"'),
])

# Swift flags: the frontend defaults interop off for non-Darwin triples.
patch("swift/stdlib/cmake/modules/SwiftSource.cmake", [
("""  if(NOT SWIFT_STDLIB_ENABLE_OBJC_INTEROP)
    list(APPEND swift_flags "-Xfrontend" "-disable-objc-interop")
  endif()
""",
"""  if(NOT SWIFT_STDLIB_ENABLE_OBJC_INTEROP)
    list(APPEND swift_flags "-Xfrontend" "-disable-objc-interop")
  elseif("${SWIFTFILE_SDK}" STREQUAL "WASI")
    # libobjc-wasm: Objective-C interop on WebAssembly.
    list(APPEND swift_flags "-Xfrontend" "-enable-objc-interop"
         "-Xfrontend" "-disable-objc-attr-requires-foundation-module"
         "-Xfrontend" "-validate-tbd-against-ir=none")   # TBDGen omits ObjC class symbols off Mach-O
    if(SWIFT_WASI_OBJC_INCLUDE_DIR)
      list(APPEND swift_flags "-Xcc" "-I${SWIFT_WASI_OBJC_INCLUDE_DIR}" "-I${SWIFT_WASI_OBJC_INCLUDE_DIR}")
    endif()
  endif()
""",
'list(APPEND swift_flags "-Xfrontend" "-enable-objc-interop"'),
])

# SwiftObject's -performSelector: family casts objc_msgSend.
patch("swift/stdlib/public/runtime/SwiftObject.mm", [
("""- (id)performSelector:(SEL)aSelector {
  return ((id(*)(id, SEL))objc_msgSend)(self, aSelector);
}

- (id)performSelector:(SEL)aSelector withObject:(id)object {
  return ((id(*)(id, SEL, id))objc_msgSend)(self, aSelector, object);
}

- (id)performSelector:(SEL)aSelector withObject:(id)object1
                                     withObject:(id)object2 {
  return ((id(*)(id, SEL, id, id))objc_msgSend)(self, aSelector, object1,
                                                                 object2);
}
""",
"""#if defined(__wasm__)
// libobjc-wasm: WebAssembly type-checks indirect calls; the runtime provides a
// typed perform (objc/message.h) that selects the call signature from the
// method's type encoding.
- (id)performSelector:(SEL)aSelector {
  return objc_performSelector(self, aSelector, 0, nil, nil);
}

- (id)performSelector:(SEL)aSelector withObject:(id)object {
  return objc_performSelector(self, aSelector, 1, object, nil);
}

- (id)performSelector:(SEL)aSelector withObject:(id)object1
                                     withObject:(id)object2 {
  return objc_performSelector(self, aSelector, 2, object1, object2);
}
#else
- (id)performSelector:(SEL)aSelector {
  return ((id(*)(id, SEL))objc_msgSend)(self, aSelector);
}

- (id)performSelector:(SEL)aSelector withObject:(id)object {
  return ((id(*)(id, SEL, id))objc_msgSend)(self, aSelector, object);
}

- (id)performSelector:(SEL)aSelector withObject:(id)object1
                                     withObject:(id)object2 {
  return ((id(*)(id, SEL, id, id))objc_msgSend)(self, aSelector, object1,
                                                                 object2);
}
#endif
""",
"objc_performSelector(self, aSelector, 0, nil, nil)"),
])

# FoundationHelpers: no dlsym and no dyld on WebAssembly.
patch("swift/stdlib/public/stubs/FoundationHelpers.mm", [
("""static void _initializeBridgingFunctionsImpl(void *ctxt) {
  auto getStringTypeID =
    (CFTypeID(*)(void))
    dlsym(RTLD_DEFAULT, "CFStringGetTypeID");
  assert(getStringTypeID);
  _CFStringTypeID = getStringTypeID();
  
  _CFGetTypeID = (CFTypeID(*)(CFTypeRef obj))dlsym(RTLD_DEFAULT, "CFGetTypeID");
  _CFStringHashNSString = (CFHashCode(*)(id))dlsym(RTLD_DEFAULT,
                                                   "CFStringHashNSString");
  _CFStringHashCString = (CFHashCode(*)(const uint8_t *, CFIndex))dlsym(
                                                   RTLD_DEFAULT,
                                                   "CFStringHashCString");
}
""",
"""static void _initializeBridgingFunctionsImpl(void *ctxt) {
#if defined(__wasm__)
  // libobjc-wasm: static linking, no dlsym; CoreFoundation-lite is linked in.
  _CFStringTypeID = CFStringGetTypeID();
  _CFGetTypeID = &CFGetTypeID;
  _CFStringHashNSString = &CFStringHashNSString;
  _CFStringHashCString = &CFStringHashCString;
#else
  auto getStringTypeID =
    (CFTypeID(*)(void))
    dlsym(RTLD_DEFAULT, "CFStringGetTypeID");
  assert(getStringTypeID);
  _CFStringTypeID = getStringTypeID();
  
  _CFGetTypeID = (CFTypeID(*)(CFTypeRef obj))dlsym(RTLD_DEFAULT, "CFGetTypeID");
  _CFStringHashNSString = (CFHashCode(*)(id))dlsym(RTLD_DEFAULT,
                                                   "CFStringHashNSString");
  _CFStringHashCString = (CFHashCode(*)(const uint8_t *, CFIndex))dlsym(
                                                   RTLD_DEFAULT,
                                                   "CFStringHashCString");
#endif
}
""",
"_CFGetTypeID = &CFGetTypeID;"),
("""__swift_uint8_t
_swift_stdlib_dyld_is_objc_constant_string(const void *addr) {
  return (SWIFT_RUNTIME_WEAK_CHECK(_dyld_is_objc_constant)
          && SWIFT_RUNTIME_WEAK_USE(_dyld_is_objc_constant(dyld_objc_string_kind, addr))) ? 1 : 0;
}
""",
"""__swift_uint8_t
_swift_stdlib_dyld_is_objc_constant_string(const void *addr) {
#if defined(__wasm__)
  return 0;   // libobjc-wasm: no dyld
#else
  return (SWIFT_RUNTIME_WEAK_CHECK(_dyld_is_objc_constant)
          && SWIFT_RUNTIME_WEAK_USE(_dyld_is_objc_constant(dyld_objc_string_kind, addr))) ? 1 : 0;
#endif
}
""",
"return 0;   // libobjc-wasm: no dyld"),
])

# ObjCRuntimeGetImageNameFromClass.mm: Mach-O only; stub the setup on wasm.
p = os.path.join(root, "swift/stdlib/public/runtime/ObjCRuntimeGetImageNameFromClass.mm")
s = open(p).read()
if "__wasm__" not in s:
    first = "#if SWIFT_OBJC_INTEROP\n"; i = s.index(first) + len(first)
    s = s[:i] + "#if defined(__wasm__)\n// libobjc-wasm: one static image; no hook needed.\nvoid swift::setUpObjCRuntimeGetImageNameFromClass() {}\n#else\n" + s[i:]
    last = "#endif // SWIFT_OBJC_INTEROP"; j = s.rindex(last)
    s = s[:j] + "#endif // !defined(__wasm__)\n" + s[j:]
    open(p, "w").write(s)
    print("patched ObjCRuntimeGetImageNameFromClass.mm")

# The ObjectiveC overlay for WASI.
dst = os.path.join(root, "swift/stdlib/public/ObjectiveC")
os.makedirs(dst, exist_ok=True)
for f in ("ObjectiveC.swift", "CMakeLists.txt"):
    shutil.copyfile(os.path.join(repo, "runtime/overlay", f), os.path.join(dst, f))
print("installed swift/stdlib/public/ObjectiveC")

patch("swift/stdlib/public/CMakeLists.txt", [
("""if(SWIFT_BUILD_SDK_OVERLAY OR (SWIFT_BUILD_TEST_SUPPORT_MODULES AND SWIFT_BUILD_DYNAMIC_SDK_OVERLAY_default))
  add_subdirectory(Platform)
endif()
""",
"""if(SWIFT_BUILD_SDK_OVERLAY OR (SWIFT_BUILD_TEST_SUPPORT_MODULES AND SWIFT_BUILD_DYNAMIC_SDK_OVERLAY_default))
  add_subdirectory(Platform)
  # libobjc-wasm: the ObjectiveC overlay for WebAssembly with interop enabled.
  if(SWIFT_STDLIB_ENABLE_OBJC_INTEROP AND "WASI" IN_LIST SWIFT_SDKS)
    add_subdirectory(ObjectiveC)
  endif()
endif()
""",
"add_subdirectory(ObjectiveC)"),
])

# Static executables link libobjc.
patch("swift/stdlib/public/Resources/wasi/static-executable-args.lnk", [
("-lswiftSwiftOnoneSupport\n", "-lswiftSwiftOnoneSupport\n-lobjc\n", "-lobjc\n"),
])

# build-script: enable interop for the wasm stdlib when SWIFT_OBJC_WASM_RUNTIME is set.
patch("swift/utils/swift_build_support/swift_build_support/products/wasistdlib.py", [
("""    def add_extra_cmake_options(self):
        self.cmake_options.define('SWIFT_THREADING_PACKAGE:STRING', 'none')
""",
"""    def add_extra_cmake_options(self):
        self.cmake_options.define('SWIFT_THREADING_PACKAGE:STRING', 'none')
        # libobjc-wasm: Objective-C interop, when the runtime's install dir is given.
        objc_runtime = os.environ.get('SWIFT_OBJC_WASM_RUNTIME')
        if objc_runtime:
            self.cmake_options.define('SWIFT_STDLIB_ENABLE_OBJC_INTEROP:BOOL', 'TRUE')
            self.cmake_options.define('SWIFT_WASI_OBJC_INCLUDE_DIR:PATH',
                                      os.path.join(objc_runtime, 'include'))
            self.cmake_options.define('SWIFT_WASI_OBJC_SHIMS_DIR:PATH',
                                      os.path.join(objc_runtime, 'include', '_stdlib_shims'))
            self.cmake_options.define('SWIFT_WASI_OBJC_LIB:FILEPATH',
                                      os.path.join(objc_runtime, 'lib', 'libobjc.a'))
            # The private test-support modules import Foundation under _runtime(_ObjC).
            self.cmake_options.define('SWIFT_STDLIB_BUILD_PRIVATE:BOOL', 'FALSE')
            self.cmake_options.define('SWIFT_INCLUDE_TESTS:BOOL', 'FALSE')
""",
"SWIFT_OBJC_WASM_RUNTIME"),
])
patch("swift/utils/swift_build_support/swift_build_support/products/wasistdlib.py", [
("""    def should_test(self, host_target):
        return self.args.test_wasistdlib
""",
"""    def should_test(self, host_target):
        # libobjc-wasm: the interop build has no test-support modules yet.
        if os.environ.get('SWIFT_OBJC_WASM_RUNTIME'):
            return False
        return self.args.test_wasistdlib
""",
"the interop build has no test-support modules"),
])
patch("swift/utils/swift_build_support/swift_build_support/products/wasiswiftsdk.py", [("        swift_flags = ['-sdk', wasi_sysroot, '-resource-dir',\n                       swift_resource_dir] + extra_swift_flags\n        c_flags = ['-resource-dir', clang_resource_dir]\n        cxx_flags = c_flags + ['-fno-exceptions']\n", "        swift_flags = ['-sdk', wasi_sysroot, '-resource-dir',\n                       swift_resource_dir] + extra_swift_flags\n        c_flags = ['-resource-dir', clang_resource_dir]\n        cxx_flags = c_flags + ['-fno-exceptions']\n        # libobjc-wasm: everything built against the interop stdlib must also\n        # compile with Objective-C interop on.\n        objc_runtime = os.environ.get('SWIFT_OBJC_WASM_RUNTIME')\n        if objc_runtime:\n            objc_include = os.path.join(objc_runtime, 'include')\n            swift_flags += ['-Xfrontend', '-enable-objc-interop',\n                            '-Xfrontend', '-disable-objc-attr-requires-foundation-module',\n                            '-I', objc_include, '-Xcc', '-I' + objc_include]\n            c_flags += ['-fobjc-runtime=ios-7.0', '-I' + objc_include]\n            cxx_flags += ['-fobjc-runtime=ios-7.0', '-I' + objc_include]\n", "SWIFT_OBJC_WASM_RUNTIME")])
# build-script's SDK stage: with interop on, corelibs Foundation takes its _runtime(_ObjC)
# paths (ObjCBool, Selector, NSZone from Apple's ObjectiveC) and does not compile against the
# runtime's Foundation-lite. The interop SDK ships only swift-foundation's modules
# (sdk/assemble-artifactbundle.sh), so build just those, for wasip1 only, and skip
# XCTest, Swift Testing and the swift-sdk-generator run.
patch("swift/utils/swift_build_support/swift_build_support/products/wasiswiftsdk.py", [
("""        foundation.build_with_cmake([], self.args.build_variant, [],
                                    prefer_native_toolchain=not self.args.build_runtime_with_host_compiler,
                                    ignore_extra_cmake_options=True)
""",
"""        if os.environ.get('SWIFT_OBJC_WASM_RUNTIME'):
            # libobjc-wasm: swift-foundation's modules only (no corelibs Foundation).
            foundation.build_with_cmake(
                ['FoundationEssentials', 'FoundationInternationalization', '_FoundationCollections'],
                self.args.build_variant, [],
                prefer_native_toolchain=not self.args.build_runtime_with_host_compiler,
                ignore_extra_cmake_options=True)
            return
        foundation.build_with_cmake([], self.args.build_variant, [],
                                    prefer_native_toolchain=not self.args.build_runtime_with_host_compiler,
                                    ignore_extra_cmake_options=True)
""",
"swift-foundation's modules only (no corelibs Foundation)"),
("""        self._build_foundation(swift_host_triple, clang_multiarch_triple, has_pthread, wasi_sysroot)
        # Build swift-testing
""",
"""        self._build_foundation(swift_host_triple, clang_multiarch_triple, has_pthread, wasi_sysroot)
        if os.environ.get('SWIFT_OBJC_WASM_RUNTIME'):
            # libobjc-wasm: no XCTest or Swift Testing in the interop SDK.
            return dest_dir
        # Build swift-testing
""",
"no XCTest or Swift Testing in the interop SDK"),
("""            if build_sdk:
                target_packages.append((swift_host_triple, wasi_sysroot, package_path))
""",
"""            if build_sdk:
                target_packages.append((swift_host_triple, wasi_sysroot, package_path))
            if os.environ.get('SWIFT_OBJC_WASM_RUNTIME'):
                # libobjc-wasm: wasip1 only; sdk/assemble-artifactbundle.sh builds the bundle.
                return
""",
"wasip1 only; sdk/assemble-artifactbundle.sh builds the bundle"),
])
# ---- wasm32 weak-reference marker and spare bits (runtime ABI constants) ----
patch("swift/stdlib/public/SwiftShims/swift/shims/System.h", [
("#define SWIFT_ABI_WASM32_LEAST_VALID_POINTER 4096\n",
"""#define SWIFT_ABI_WASM32_LEAST_VALID_POINTER 4096

// libobjc-wasm: objects are at least 4-byte aligned; the low bit marks native
// Swift weak references (no Objective-C tagged pointers exist on wasm32).
#define SWIFT_ABI_WASM32_SWIFT_SPARE_BITS_MASK 0x00000003U
#define SWIFT_ABI_WASM32_OBJC_WEAK_REFERENCE_MARKER_MASK  \\
  (SWIFT_ABI_DEFAULT_OBJC_RESERVED_BITS_MASK |            \\
   1<<SWIFT_ABI_DEFAULT_OBJC_NUM_RESERVED_LOW_BITS)
#define SWIFT_ABI_WASM32_OBJC_WEAK_REFERENCE_MARKER_VALUE \\
  (1<<SWIFT_ABI_DEFAULT_OBJC_NUM_RESERVED_LOW_BITS)
""", "SWIFT_ABI_WASM32_OBJC_WEAK_REFERENCE_MARKER_MASK"),
])
patch("swift/stdlib/public/SwiftShims/swift/shims/HeapObject.h", [
("""#elif defined(__wasm32__)

#define _swift_abi_LeastValidPointerValue                                      \\
  (__swift_uintptr_t) SWIFT_ABI_WASM32_LEAST_VALID_POINTER

#define _swift_abi_SwiftSpareBitsMask                                          \\
  (__swift_uintptr_t) SWIFT_ABI_DEFAULT_SWIFT_SPARE_BITS_MASK
""",
"""#elif defined(__wasm32__)

#define _swift_abi_LeastValidPointerValue                                      \\
  (__swift_uintptr_t) SWIFT_ABI_WASM32_LEAST_VALID_POINTER

#define _swift_abi_SwiftSpareBitsMask                                          \\
  (__swift_uintptr_t) SWIFT_ABI_WASM32_SWIFT_SPARE_BITS_MASK
""", "SWIFT_ABI_WASM32_SWIFT_SPARE_BITS_MASK"),
])
patch("swift/stdlib/public/runtime/WeakReference.h", [
("""#elif defined(__arm64__) || defined(__aarch64__) || defined(_M_ARM64)
    NativeMarkerMask  = SWIFT_ABI_ARM64_OBJC_WEAK_REFERENCE_MARKER_MASK,
    NativeMarkerValue = SWIFT_ABI_ARM64_OBJC_WEAK_REFERENCE_MARKER_VALUE
#else""",
"""#elif defined(__arm64__) || defined(__aarch64__) || defined(_M_ARM64)
    NativeMarkerMask  = SWIFT_ABI_ARM64_OBJC_WEAK_REFERENCE_MARKER_MASK,
    NativeMarkerValue = SWIFT_ABI_ARM64_OBJC_WEAK_REFERENCE_MARKER_VALUE
#elif defined(__wasm32__)
    NativeMarkerMask  = SWIFT_ABI_WASM32_OBJC_WEAK_REFERENCE_MARKER_MASK,
    NativeMarkerValue = SWIFT_ABI_WASM32_OBJC_WEAK_REFERENCE_MARKER_VALUE
#else""", "__wasm32__"),
])
# swift-foundation's ProcessInfo has only the implicit internal init. Apple's Foundation lets an
# app write ProcessInfo() (RevenueCat does), and each instance reads the one process's state.
patch("swift-foundation/Sources/FoundationEssentials/ProcessInfo/ProcessInfo+API.swift", [
("""    private let _processInfo: _ProcessInfo = _ProcessInfo.processInfo
}
""",
"""    private let _processInfo: _ProcessInfo = _ProcessInfo.processInfo

    // libobjc-wasm: a public init, as Apple's Foundation has.
    public init() {}
}
""", "libobjc-wasm: a public init, as Apple's Foundation has."),
])
# wasm-ld replaces a direct call whose type differs from the definition's with a trap
# ("function signature mismatch" warnings). Apple's targets tolerate these differences; on
# WebAssembly two of them are live calls and one is a function pointer the stdlib calls.
# Builtin.swift declares _swift_setClassMetadata `-> Bool`; the runtime defines it void, so
# bridging an array of class instances to NSArray trapped.
patch("swift/stdlib/public/runtime/Casting.cpp", [
("""SWIFT_CC(swift) SWIFT_RUNTIME_STDLIB_API
void _swift_setClassMetadata(const HeapMetadata *newClassMetadata,
                             HeapObject* onObject,
                             const Metadata *T) {
  assert(T == newClassMetadata);
  onObject->metadata = newClassMetadata;
}
""",
"""SWIFT_CC(swift) SWIFT_RUNTIME_STDLIB_API
#if defined(__wasm__)
// libobjc-wasm: the stdlib declares this `-> Bool`, and WebAssembly checks return types.
bool
#else
void
#endif
_swift_setClassMetadata(const HeapMetadata *newClassMetadata,
                             HeapObject* onObject,
                             const Metadata *T) {
  assert(T == newClassMetadata);
  onObject->metadata = newClassMetadata;
#if defined(__wasm__)
  return true;
#endif
}
""", "libobjc-wasm: the stdlib declares this `-> Bool`"),
])
# RuntimeShims.h declares _swift_stdlib_immortalize with the C convention, and every caller
# (swift-collections' empty Deque and hash-tree singletons) calls it that way. The definition
# uses the Swift convention, which on WebAssembly adds two parameters.
patch("swift/stdlib/public/runtime/RefCount.cpp", [
("""SWIFT_CC(swift) SWIFT_RUNTIME_STDLIB_API
void _swift_stdlib_immortalize(void *obj) {
""",
"""#if !defined(__wasm__)
SWIFT_CC(swift)
#endif
// libobjc-wasm: the C convention its declaration in RuntimeShims.h has.
SWIFT_RUNTIME_STDLIB_API
void _swift_stdlib_immortalize(void *obj) {
""", "libobjc-wasm: the C convention its declaration in RuntimeShims.h has."),
])
# The stdlib takes these two functions' addresses and calls them through casts; declare the
# runtime's own types so the references match the definitions in libobjc.
patch("swift/stdlib/public/SwiftShims/swift/shims/ObjCShims.h", [
("""extern void objc_setAssociatedObject(void);
extern void objc_getAssociatedObject(void);
""",
"""#if defined(__wasm__)
// libobjc-wasm: the runtime's own types, which WebAssembly checks.
extern void objc_setAssociatedObject(id _Nonnull object, const void * _Nonnull key,
                                     id _Nullable value, __swift_uintptr_t policy);
extern id _Nullable objc_getAssociatedObject(id _Nonnull object, const void * _Nonnull key);
#else
extern void objc_setAssociatedObject(void);
extern void objc_getAssociatedObject(void);
#endif
""", "libobjc-wasm: the runtime's own types, which WebAssembly checks."),
])
# An NSError that is thrown as itself ("pure", not boxed) takes its Error and Hashable conformances
# from the Foundation and ObjectiveC overlays, found by dlsym. WebAssembly has neither dlsym nor
# those overlays, so the lookup came back empty and the conformance was garbage: `error._domain` on
# a thrown NSError called through it and trapped (OldOS's keychain library). On wasm the error's
# own class, the SDK's NSError or a subclass, carries both conformances.
patch("swift/stdlib/public/runtime/ErrorObject.mm", [
("""static const WitnessTable *getNSErrorConformanceToError() {
""",
"""static const WitnessTable *getNSErrorConformanceToError(const Metadata *type) {
#if defined(__wasm__)
  // libobjc-wasm: no dlsym and no Foundation overlay; the error's own class
  // (the SDK's NSError or a subclass of it) conforms to Error.
  if (auto witness = findErrorWitness(type))
    return witness;
#endif
""", "libobjc-wasm: no dlsym and no Foundation overlay; the error's own class"),
("""static const HashableWitnessTable *getNSErrorConformanceToHashable() {
""",
"""static const HashableWitnessTable *getNSErrorConformanceToHashable(const Metadata *type) {
#if defined(__wasm__)
  // libobjc-wasm: no dlsym and no ObjectiveC overlay conformance to look up.
  return reinterpret_cast<const HashableWitnessTable *>(
      swift_conformsToProtocolCommon(type, &HashableProtocolDescriptor));
#endif
""", "libobjc-wasm: no dlsym and no ObjectiveC overlay conformance to look up."),
("""  if (isPureNSError()) {
    return getNSErrorConformanceToError();
  }
  return errorConformance;""",
"""  if (isPureNSError()) {
    return getNSErrorConformanceToError(getType());
  }
  return errorConformance;""", "return getNSErrorConformanceToError(getType());"),
("""  if (isPureNSError()) {
    return getNSErrorMetadata();
  }
  if (auto type = hashableBaseType""",
"""  if (isPureNSError()) {
#if defined(__wasm__)
    // libobjc-wasm: the SDK's NSError need not be the class named NSError.
    return findHashableBaseType(getType());
#else
    return getNSErrorMetadata();
#endif
  }
  if (auto type = hashableBaseType""", "libobjc-wasm: the SDK's NSError need not be the class named NSError."),
("""  if (isPureNSError()) {
    return getNSErrorConformanceToHashable();
  }""",
"""  if (isPureNSError()) {
    return getNSErrorConformanceToHashable(getType());
  }""", "return getNSErrorConformanceToHashable(getType());"),
("""    out->errorConformance = getNSErrorConformanceToError();""",
"""    out->errorConformance = getNSErrorConformanceToError(out->type);""", "getNSErrorConformanceToError(out->type);"),
])
# The core module's build doesn't track that header, so an existing build tree keeps its old
# references: keep the core source that calls through it newer than the header.
shim = os.path.join(root, "swift/stdlib/public/SwiftShims/swift/shims/ObjCShims.h")
user = os.path.join(root, "swift/stdlib/public/core/ArrayBuffer.swift")
if os.path.getmtime(user) <= os.path.getmtime(shim):
    os.utime(user)
    print("touched swift/stdlib/public/core/ArrayBuffer.swift")
print("done")
