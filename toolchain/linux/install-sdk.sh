#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# swift sdk install <archive or URL> [checksum], again when it crashes after its download (Swift
# 6.4.4 on Linux: "_MultiHandle deallocated with non-zero retain count").
set -uo pipefail
for try in 1 2 3 4 5; do
  log=$(swift sdk install "$1" ${2:+--checksum "$2"} 2>&1) && { echo "$log" | tail -1; exit 0; }
  case "$log" in *"already installed"*) exit 0;; esac
  echo "$log" | tail -3
done
exit 1
