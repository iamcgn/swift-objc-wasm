// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
#pragma once

typedef double CGFloat;

typedef struct TestPoint {
    CGFloat x;
    CGFloat y;
} TestPoint;

static inline CGFloat testHalf(CGFloat value) { return value / 2; }
