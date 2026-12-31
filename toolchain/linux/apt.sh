#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# What the Linux build needs beside the swift:6.4.4 image.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
for try in 1 2 3; do
  apt-get update -qq && apt-get install -y -qq --no-install-recommends ninja-build cmake python3 python3-dev python3-setuptools git zstd rsync \
    libncurses-dev libedit-dev uuid-dev libxml2-dev libsqlite3-dev pkg-config file curl binutils >/dev/null && exit 0
  sleep 20
done
exit 1
