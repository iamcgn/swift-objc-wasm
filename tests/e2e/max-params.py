#!/usr/bin/env python3
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
"""Print the largest parameter count of any function type in a wasm module (browsers refuse a
module with a function type of more than 1,000 parameters)."""
import sys

def leb(data, i):
    result = shift = 0
    while True:
        b = data[i]; i += 1
        result |= (b & 0x7f) << shift; shift += 7
        if b < 0x80: return result, i

data = open(sys.argv[1], "rb").read()
assert data[:4] == b"\0asm", "not a wasm module"
i, most = 8, 0
while i < len(data):
    section, i = data[i], i + 1
    size, i = leb(data, i)
    if section == 1:   # the type section
        j = i
        count, j = leb(data, j)
        for _ in range(count):
            assert data[j] == 0x60; j += 1
            params, j = leb(data, j); j += params
            results, j = leb(data, j); j += results
            most = max(most, params)
    i += size
print(most)
