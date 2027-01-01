// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
// The emulated threads library links, and pthread_create answers as wasi-libc's does where no
// thread can start (EAGAIN, 6 in wasi-libc), so the caller takes its single-threaded path.
import Spawn

let answer = spawn_and_join()
guard answer != 0 else { fatalError("a thread started, where wasip1 has none") }
print("emulated threads link; pthread_create answers \(answer)")
