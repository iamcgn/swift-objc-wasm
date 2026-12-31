# EasyCrypto with the Objective-C library's modules.
set +e +o pipefail
export I=/w/objcinc PD=/w/preo FD=/w/fndo SN=wasm-objc-types; O2="-Xfrontend -enable-objc-interop -Xfrontend -disable-objc-attr-requires-foundation-module"
FX="$O2 -I $I -Xcc -I$I" FT="FoundationEssentials FoundationInternationalization _FoundationCollections"
source "$HERE/steps/preobjc.sh"; source "$HERE/steps/fnd.sh"
AX=', "-Xfrontend", "-enable-objc-interop", "-Xfrontend", "-disable-objc-attr-requires-foundation-module"' CX=', "-fobjc-runtime=ios-7.0"'
source "$HERE/steps/apps.sh"
