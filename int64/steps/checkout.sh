# Only the repositories this build reads, each at the release tag's version.
TAG=swift-6.4.4-RELEASE; cd $S
get() { [ -d "$1" ] || git clone -q --depth 1 --branch "$2" "https://github.com/$3" "$1"; }
get swift $TAG swiftlang/swift
get llvm-project $TAG swiftlang/llvm-project
for r in swift-syntax swift-experimental-string-processing swift-corelibs-foundation swift-foundation swift-foundation-icu swift-testing swift-corelibs-libdispatch swift-corelibs-blocksruntime; do get $r $TAG swiftlang/$r; done
get cmark $TAG swiftlang/swift-cmark
ver() { python3 -c "import json,sys;c=json.load(open('swift/utils/update_checkout/update-checkout-config.json'));print(c['branch-schemes']['release/6.4.x']['repos'][sys.argv[1]])" $1; }
get wasi-libc $(ver wasi-libc) WebAssembly/wasi-libc
get libxml2 $(ver libxml2) GNOME/libxml2
get swift-collections $(ver swift-collections) apple/swift-collections
get swift-argument-parser $(ver swift-argument-parser) apple/swift-argument-parser
(cd wasi-libc && git submodule update --init --depth 1 || true)
du -sh * | sort -h
python3 "$HERE/edit-build-script.py"
