// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
/*
 * NSObjCRuntime.h — NSInteger/NSUInteger (objc4 copy), libobjc-wasm.
 */
#ifndef _OBJC_NSOBJCRUNTIME_H_
#define _OBJC_NSOBJCRUNTIME_H_

#include <stdint.h>
#include <limits.h>

#if defined(SWIFT_WIDE_INT)
/* As wide as Swift's Int in a build with a 64-bit Int (patches/int64). */
typedef long long NSInteger;
typedef unsigned long long NSUInteger;
#elif __LP64__ || NS_BUILD_32_LIKE_64
typedef long NSInteger;
typedef unsigned long NSUInteger;
#else
typedef int NSInteger;
typedef unsigned int NSUInteger;
#endif

#if defined(SWIFT_WIDE_INT)
#define NSIntegerMax    LLONG_MAX
#define NSIntegerMin    LLONG_MIN
#define NSUIntegerMax   ULLONG_MAX
#else
#define NSIntegerMax    LONG_MAX
#define NSIntegerMin    LONG_MIN
#define NSUIntegerMax   ULONG_MAX
#endif

#define NSINTEGER_DEFINED 1

#endif /* _OBJC_NSOBJCRUNTIME_H_ */
