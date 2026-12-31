# Leave out what this build does not use: the threads variant of the WASI stdlib and sysroot,
# swift-testing and XCTest for wasm.
import os,re
S=os.environ['S']; P=S+'/swift/utils/swift_build_support/swift_build_support/'
def sub(f,a,b):
    t=open(P+f).read()
    if b in t and a not in t: return
    assert a in t,(f,a); open(P+f,'w').write(t.replace(a,b,1))
sub('build_script_invocation.py',"""        builder.add_product(products.WASIThreadsStdlib,
                            is_enabled=self.args.build_wasistdlib)
""","")
t=open(P+'products/wasisysroot.py').read()
i=t.find("        self._build_target(\n            host_target,\n            enable_wasi_threads=True"); 
if i>=0:
    j=t.index("\n\n",i); open(P+'products/wasisysroot.py','w').write(t[:i]+t[j+1:])
t=open(P+'products/wasiswiftsdk.py').read()
t=t.replace("        self._build_swift_testing(swift_host_triple, has_pthread, wasi_sysroot)\n","",1).replace("        self._build_xctest(swift_host_triple, has_pthread, wasi_sysroot)\n","",1)
open(P+'products/wasiswiftsdk.py','w').write(t)
# The SDK bundle is put together by our own step, not by swift-sdk-generator, and Foundation's
# macros come from the installed Swift.
t=open(P+'products/wasiswiftsdk.py').read()
a="        swift_version = os.environ.get('TOOLCHAIN_VERSION',"
if 'return  # int64' not in t: t=t.replace(a,"        return  # int64\n"+a,1)
t=t.replace("os.path.join(host_toolchain, 'lib', 'swift', 'host', 'plugins')","'/usr/lib/swift/host/plugins'")
open(P+'products/wasiswiftsdk.py','w').write(t)
