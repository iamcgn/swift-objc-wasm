# The same two checks with Objective-C interop on, in a build directory of its own.
set +e +o pipefail
I=/w/objcinc; mkdir -p $I; cp -R "$HERE"/../runtime/include/{objc,Block,_stdlib_shims} $I/; cp $I/Block/Block.h $I/Block.h
export SWIFT_OBJC_WASM_RUNTIME=$I
PD=/w/preo; PX=(-DSWIFT_STDLIB_ENABLE_OBJC_INTEROP=TRUE -DSWIFT_WASI_OBJC_INCLUDE_DIR=$I -DSWIFT_WASI_OBJC_SHIMS_DIR=$I/_stdlib_shims -DSWIFT_WASI_OBJC_LIB=/w/none.a -DSWIFT_STDLIB_BUILD_PRIVATE=FALSE)
source "$HERE/steps/pre.sh"; source "$HERE/steps/types.sh"
