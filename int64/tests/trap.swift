// Each argument is a program that must stop: a 64-bit Int still checks its arithmetic.
@inline(never) func id(_ x: Int) -> Int { x }
switch CommandLine.arguments.last! {
case "add": print(id(.max) + 1)
case "mul": print(id(419_320_825_566) * id(419_320_825_566))
case "narrow": print(Int32(id(419_320_825_566)))
case "index": print([1, 2, 3][id(4_294_967_297)])   // 2^32 + 1: truncated it would be 1
case "allocate": print([Int](repeating: 0, count: id(8_589_934_592)).count)  // 2^33 elements
case "advance": let p = UnsafeMutablePointer<UInt8>.allocate(capacity: 8); print(UnsafeRawBufferPointer(start: p, count: 8)[id(4_294_967_298)])
default: print("fine")
}
