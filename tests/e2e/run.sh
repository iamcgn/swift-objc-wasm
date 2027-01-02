#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Build each e2e package with the interop SDK and run it on WasmKit. A package whose directory
# ends in `.xfail` must fail to compile (a documented unsupported case).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SDK=${SDK:-swift-6.4.4-RELEASE_wasm-objc}
WASMKIT=${WASMKIT:-$HOME/Library/Developer/Toolchains/swift-6.4.4-RELEASE.xctoolchain/usr/bin/wasmkit}
status=0
for pkg in "$HERE"/*/; do
  dir="$(basename "$pkg")"; name="${dir%.xfail}"
  log=$(cd "$pkg" && swift build --swift-sdk "$SDK" --scratch-path .build 2>&1); built=$?
  if [[ "$dir" == *.xfail ]]; then
    if [[ $built -ne 0 ]] && grep -q "error:" <<<"$log"; then echo "XFAIL $name (does not compile, as documented): $(grep -m1 'error:' <<<"$log" | sed -E 's/\x1b\[[0-9;]*m//g' | sed 's/.*error: //')"; else echo "FAIL $name compiled but must not"; status=1; fi
    continue
  fi
  if [[ $built -ne 0 ]]; then
    echo "FAIL $name (build)"; grep -m3 "error:" <<<"$log"
    # A compiler crash says little in its error line; show the assertion and the top of its stack.
    grep -m1 -A2 "Assertion failed" <<<"$log"; grep -m1 -A20 "^Stack dump:" <<<"$log"
    status=1; continue
  fi
  # wasm-ld swaps a call whose type differs from the definition's for a trap, so a mismatch
  # between the SDK's own libraries fails the package even when its run never reaches the call.
  if grep -q "function signature mismatch" <<<"$log"; then
    echo "FAIL $name (link): $(grep "function signature mismatch" <<<"$log" | sed 's/.*mismatch: //' | sort -u | tr '\n' ' ')"
    status=1; continue
  fi
  if "$WASMKIT" run "$pkg/.build/debug/$name.wasm"; then echo "PASS $name"; else echo "FAIL $name (run)"; status=1; fi
done
# patches/swift/0011: no function in WideEnumCopies takes more parameters than a browser accepts.
if [[ -f "$HERE/WideEnumCopies/.build/debug/WideEnumCopies.wasm" ]]; then
  if ! command -v python3 >/dev/null; then
    echo "FAIL python3 is needed to count WideEnumCopies' parameters"; status=1
  else
  most=$(python3 "$HERE/max-params.py" "$HERE/WideEnumCopies/.build/debug/WideEnumCopies.wasm")
  if [[ "$most" -le 1000 ]]; then echo "PASS no function takes more than 1,000 parameters ($most at most)"
  else echo "FAIL a function takes $most parameters, over the browsers' 1,000"; status=1; fi
  fi
fi
# libxml2 is linked only into a package that imports it: LibXML2HTML carries its code, ObjCBasics none.
xml_in() { LC_ALL=C grep -a -c 'htmlReadMemory' "$HERE/$1/.build/debug/$1.wasm" 2>/dev/null || true; }
if [[ -f "$HERE/LibXML2HTML/.build/debug/LibXML2HTML.wasm" && -f "$HERE/ObjCBasics/.build/debug/ObjCBasics.wasm" ]]; then
  if [[ "$(xml_in LibXML2HTML)" -gt 0 && "$(xml_in ObjCBasics)" -eq 0 ]]; then
    echo "PASS libxml2 is linked only into the package that imports it"
  else
    echo "FAIL libxml2 linking: LibXML2HTML $(xml_in LibXML2HTML), ObjCBasics $(xml_in ObjCBasics)"; status=1
  fi
fi
exit $status
