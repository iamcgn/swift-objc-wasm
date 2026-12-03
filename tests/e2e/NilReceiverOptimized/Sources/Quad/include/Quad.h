// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
// A C struct, so that an @objc method can return it (indirectly, on wasm32).
typedef struct Quad { double a, b, c, d; } Quad;
