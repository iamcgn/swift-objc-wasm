cd /w/pre; ninja -t commands swift-stdlib-wasi-wasm32 | grep -E "swiftc|swift-frontend" | sed 's/ && /\n/g' | grep -E "module-name|swiftc" | cut -c1-3500 | head -40
