#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# The checks of the -int64 SDK: see Package.swift.
set -uo pipefail
cd "$(dirname "$0")"
SDK=${SDK:-swift-6.4.4-RELEASE_wasm-objc-int64}
WASMKIT=${WASMKIT:-$(command -v wasmkit)}
status=0; OUT=$(mktemp -d)
swift build --scratch-path .build/host >"$OUT/log" 2>&1 && "$(swift build --scratch-path .build/host --show-bin-path)/Core" > "$OUT/host.txt" || { tail -20 "$OUT/log"; exit 1; }
for c in debug release; do
  B=(--build-system native -c $c --swift-sdk "$SDK" --scratch-path ".build/wasm-$c")
  swift build "${B[@]}" >"$OUT/log" 2>&1 || { echo "FAIL $c (build)"; grep -E "error|Assertion" "$OUT/log" | sort -u | head -20; status=1; continue; }
  if grep "function signature mismatch" "$OUT/log" | sort -u; then status=1; fi
  bin=$(swift build "${B[@]}" --show-bin-path)
  "$WASMKIT" run "$bin/Core.wasm" > "$OUT/wasm.txt" 2> "$OUT/err.txt" || { tail -5 "$OUT/err.txt"; status=1; }
  if diff "$OUT/host.txt" "$OUT/wasm.txt"; then echo "PASS Core, $c: the same $(wc -l < "$OUT/host.txt") lines as a 64-bit computer"; else echo "FAIL Core, $c"; status=1; fi
  for a in add mul narrow index allocate; do
    if "$WASMKIT" run "$bin/Trap.wasm" $a >/dev/null 2>&1; then echo "FAIL Trap $a, $c: it went on"; status=1; else echo "PASS Trap $a, $c"; fi
  done
  "$WASMKIT" run "$bin/Trap.wasm" fine
done
exit $status
