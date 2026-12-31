// Prints the same on x86-64 Linux and on wasm32 with a 64-bit Int: every line is a comparison.
import Synchronization
import Observation
import _StringProcessing
#if canImport(WASILibc)
import WASILibc
#else
import Glibc
#endif

struct Price: Hashable, Comparable { var cap: Int; var rank: UInt; var name: String
  static func < (a: Price, b: Price) -> Bool { a.cap < b.cap } }
enum Big: Int, CaseIterable { case small = 1, large = 419_320_825_566, low = -9_000_000_000 }
enum Payload { case none, int(Int), pair(Int, String), ref(Box), text(String) }
final class Box { var value: Int; var next: Box?; init(_ v: Int) { value = v } }
struct Nested { var a: Int8; var b: Int; var c: (UInt, Int32); var d: [Int]; var e: Int? }
struct Oops: Error { var code: Int }
protocol Shape { var area: Int { get }; func scaled(_ n: Int) -> any Shape }
struct Sq: Shape { var s: Int; var area: Int { s * s }; func scaled(_ n: Int) -> any Shape { Sq(s: s * n) } }
struct Gen<T> { var t: T; var n: Int; subscript(i: Int) -> Int { get { n + i } set { n = newValue - i } } }
@Observable final class Model { var total = 419_320_825_566; var items: [Int] = [] }
class Base { var x = 1; func f(_ n: Int) -> Int { n + x } }
final class Derived: Base { var y = Int.max; override func f(_ n: Int) -> Int { super.f(n) + 1 } }

func line(_ n: String, _ v: Any) { print(n, v, separator: ": ") }

func integers() {
  line("size", (MemoryLayout<Int>.size, MemoryLayout<Int>.alignment, Int.bitWidth, UInt.bitWidth))
  line("limits", (Int.min, Int.max, UInt.max))
  let cap = 419_320_825_566
  line("literal", cap); line("math", (cap * 3, cap / 7, cap % 1000, -cap, cap << 3, cap >> 5, cap & 0xffff_ffff, cap ^ -1))
  line("overflow", (Int.max.addingReportingOverflow(1), cap.multipliedReportingOverflow(by: cap), Int.min.subtractingReportingOverflow(1)))
  line("full", (cap.multipliedFullWidth(by: cap), UInt.max.multipliedFullWidth(by: 3), Int(5).dividingFullWidth((1, 7))))
  line("bits", (cap.leadingZeroBitCount, cap.trailingZeroBitCount, cap.nonzeroBitCount, cap.byteSwapped, UInt(cap).words.map { $0 }))
  line("convert", (Int32(truncatingIfNeeded: cap), Int32(exactly: cap) as Any, Double(cap), Float(cap), Int(4.0e12), Int(exactly: 1e300 as Double) as Any, UInt(bitPattern: -1), Int(bitPattern: UInt.max)))
  line("parse", (Int("419320825566") as Any, Int("9223372036854775808") as Any, Int("-ff", radix: 16) as Any, UInt("18446744073709551615") as Any))
  line("format", (String(cap, radix: 16), String(cap, radix: 36, uppercase: true), "\(Int.min)", String(UInt.max, radix: 2)))
  line("i128", (Int128(cap) * Int128(cap), UInt128(UInt.max) << 40, Int(truncatingIfNeeded: Int128.max)))
  line("strides", (Array(stride(from: cap, to: cap + 10, by: 3)), stride(from: 0, through: Int.max, by: Int.max / 2).map { $0 }))
  line("float", (Double(Int.max), Double(sign: .plus, exponent: 40, significand: 1.5).exponent, (1.5e15).rounded(), Double("1e18") as Any, 0.1 + 0.2, Float(16777217 as Int)))
  line("simd", (SIMD4<Int>(1, cap, -cap, .max) &+ SIMD4(repeating: 1), SIMD2<UInt>(3, 4).wrappedSum(), SIMD4<Int>(1, 5, 3, 7) .> 3))
  line("range", ((0..<cap).count, (cap...(cap + 2)).map { $0 }, (0..<Int.max).contains(cap)))
}

func collections() {
  var a = (0..<2000).map { ($0 &* 7_919_919_919) % 1_000_003 }; let h = a.reduce(0, &+); a.sort()
  line("array", (h, a.first!, a.last!, a[1000], a.firstIndex(of: a[77])!, a.capacity >= 2000))
  a.removeSubrange(10..<1990); a.insert(contentsOf: [1, 2, 3], at: 5); line("edit", a)
  var d: [Int: String] = [:]; for i in 0..<500 { d[i * 10_000_000_019] = "\(i)" }
  line("dict", (d.count, d[4_990_000_009_481] as Any, d[7] as Any, d.keys.max()!, d.values.map { Int($0)! }.reduce(0, +)))
  for i in 0..<400 { d[i * 10_000_000_019] = nil }; line("removed", (d.count, d.keys.sorted().prefix(3).map { $0 }))
  var s = Set((0..<300).map { $0 * 5_000_000_000 }); s.formIntersection((0..<300).map { $0 * 10_000_000_000 }); line("set", (s.count, s.min()!, s.max()!))
  let p = [Price(cap: 419_320_825_566, rank: 1, name: "btc"), Price(cap: 9, rank: 2, name: "eth")]
  line("structs", (p.sorted(), Set(p + p).count, p.max()!, Dictionary(grouping: p, by: \.rank).keys.sorted()))
  line("zip", (Array(zip([1, 2], ["a", "b"])).map { "\($0)" }, [3, 1, 2].enumerated().map { $0 * $1 }, [[1], [2, 3]].flatMap { $0 }, Array("héllo".utf8)))
  var c = ContiguousArray<Nested>(); for i in 0..<40 { c.append(Nested(a: 1, b: i * 3_000_000_000, c: (UInt(i), 2), d: [i], e: i % 2 == 0 ? nil : i)) }
  line("nested", (c.count, c[39], c.reduce(0) { $0 + $1.b + ($1.e ?? 0) })); line("slice", (c[3..<5].startIndex, Array(repeating: 7, count: 3), a.suffix(2).map { $0 }))
  line("lazy", (Array((1...Int.max).lazy.filter { $0 % 1_000_003 == 0 }.prefix(3)), (1...20).split { $0 % 7 == 0 }.map(\.count)))
  line("tuple", (a.isEmpty ? 0 : 1, [Int8](repeating: 1, count: 9), [Bool](repeating: true, count: 3), a.withUnsafeBytes { $0.count }))
}

func strings() {
  let small = "BTC", large = String(repeating: "swift 64 ", count: 40), uni = "👩‍👩‍👧‍👦 naïve ünïcödé 日本語テキスト"
  line("strings", (small.count, large.count, uni.count, uni.utf8.count, uni.utf16.count, uni.unicodeScalars.count))
  line("ops", (large.hasPrefix("swift"), uni.uppercased(), large.split(separator: " ").count, String(uni.reversed()), small < large, small + uni))
  var b = ""; for i in 0..<300 { b += "\(i * 10_000_000_000)," }; line("build", (b.count, b.suffix(30), b.utf8.reduce(0) { ($0 &* 31) &+ Int($1) }))
  let i = uni.index(uni.startIndex, offsetBy: 4); line("index", (uni[i...], uni.distance(from: i, to: uni.endIndex), uni.firstIndex(of: "日")!.utf16Offset(in: uni)))
  b.removeAll(keepingCapacity: true); b.append(contentsOf: large.dropFirst(300)); b.insert("X", at: b.startIndex); line("edit", b)
  line("substring", (large[large.index(large.startIndex, offsetBy: 6)..<large.index(large.startIndex, offsetBy: 8)], Substring(uni).count, Character("é").utf8.count))
  line("static", ("\("abc" as StaticString)", ("abc" as StaticString).utf8CodeUnitCount, String(describing: Price.self), String(reflecting: [Price].self)))
  if #available(macOS 13, *) { let r = try! Regex("([0-9]+) ([a-z]+)"); line("regex", ("x 419320825566 usd".firstMatch(of: r)!.output[1].substring!, "a1b22".matches(of: try! Regex("[0-9]+")).count)) }
  line("cstring", (large.withCString { strlen($0) }, String(cString: [72, 105, 0] as [CChar]), String(decoding: [0xe6, 0x97, 0xa5] as [UInt8], as: UTF8.self)))
}

func types() {
  let e: [Payload] = [.none, .int(cap), .pair(-1, "x"), .ref(Box(cap)), .text(String(repeating: "z", count: 30))]; let cap2 = e.map { p -> Int in switch p { case .none: 0; case .int(let i): i; case .pair(let i, let s): i + s.count; case .ref(let b): b.value; case .text(let t): t.count } }
  line("enum", (cap2, Big(rawValue: 419_320_825_566) as Any, Big.allCases.map(\.rawValue), Big(rawValue: 5) as Any))
  line("optional", ([Optional(cap), nil].compactMap { $0 }, MemoryLayout<Int?>.size, MemoryLayout<Int?>.stride))
  let k = \Price.cap, w = \Gen<String>.n; var g = Gen(t: "a", n: 5); g[keyPath: w] = cap; let q = \Gen<String>.[3]; g[keyPath: q] += 1
  let deep = \Nested.d.count, u = \Nested.c.0, o = \Nested.e?.bitWidth; let n = Nested(a: 1, b: cap, c: (9, 1), d: [1, 2, 3], e: 4)
  line("keypath", (Price(cap: cap, rank: 1, name: "")[keyPath: k], g, n[keyPath: deep], n[keyPath: u], n[keyPath: o] as Any, k == \Price.cap, k.hashValue == (\Price.cap).hashValue, (\Price.name).appending(path: \.count) == \Price.name.count))
  line("mirror", Mirror(reflecting: n).children.map { "\($0.label ?? "-")=\($0.value)" }); var dumped = ""; dump(Price(cap: cap, rank: 3, name: "x"), to: &dumped); line("dump", dumped)
  line("mirror2", (Mirror(reflecting: Derived()).children.map { "\($0)" }, "\(Mirror(reflecting: e[2]).children.first!)", Mirror(reflecting: (1, "b")).children.count))
  let s: any Shape = Sq(s: 70_000); line("existential", (s.area, s.scaled(3).area, (s as? Sq)?.s as Any, (cap as Any) as? Int as Any, (cap as Any) as? Int64 as Any, AnyHashable(cap) == AnyHashable(Int64(cap))))
  do { throw Oops(code: cap) } catch let x as Oops { line("error", x.code) } catch {}
  let f: (Int) -> (Int) -> Int = { a in { b in a &* b } }; line("closure", (f(cap)(3), Derived().f(cap), (Derived() as Base).f(1)))
  let b = Box(1); b.next = Box(2); line("class", (b.next!.value, isKnownUniquelyReferenced(&b.next), type(of: b), ObjectIdentifier(b) == ObjectIdentifier(b)))
  line("hash", (cap.hashValue == cap.hashValue, Hasher().finalize() == Hasher().finalize(), Set([cap, cap]).count, "a".hashValue == "a".hashValue))
}

func memory() {
  let p = UnsafeMutablePointer<Int>.allocate(capacity: 10); p.initialize(repeating: cap, count: 10); p[3] = -1
  line("pointer", ((p + 3).pointee, (p + 7) - p, UnsafeBufferPointer(start: p, count: 10).reduce(0, +), Int(bitPattern: p) % 8))
  let raw = UnsafeMutableRawPointer.allocate(byteCount: 64, alignment: 16); raw.storeBytes(of: cap, toByteOffset: 8, as: Int.self)
  line("raw", (raw.load(fromByteOffset: 8, as: Int.self), raw.advanced(by: 8).loadUnaligned(as: UInt32.self), UnsafeRawPointer(bitPattern: 0) as Any, UnsafeRawPointer(bitPattern: UInt(bitPattern: raw)) == UnsafeRawPointer(raw)))
  memset(raw, 0x41, 64); line("libc", (memcmp(raw, raw + 1, 60), abs(-5), Int(strtoll("419320825566", nil, 10)), strnlen(raw.assumingMemoryBound(to: CChar.self), 33)))
  var x = 5; withUnsafeMutablePointer(to: &x) { $0.pointee += cap }; line("inout", x); p.deallocate(); raw.deallocate()
  let m = ManagedBuffer<Int, UInt16>.create(minimumCapacity: 20) { _ in 77 }; m.withUnsafeMutablePointerToElements { $0[19] = 9 }; line("managed", (m.header, m.capacity >= 20))
  let w = [1, 2, 3].withUnsafeTemporary; line("temporary", w)
  let a = Atomic(cap); a.wrappingAdd(1, ordering: .relaxed); let ab = Atomic(false); ab.store(true, ordering: .relaxed); line("atomic", (a.load(ordering: .relaxed), ab.load(ordering: .relaxed), a.compareExchange(expected: 1, desired: 2, ordering: .relaxed).exchanged))
  let mu = Mutex(cap); line("mutex", mu.withLock { $0 += 1; return $0 })
  var qs: [Int32] = [5, 3, 9, 1]; qsort(&qs, 4, 4) { a, b in a!.load(as: Int32.self) - b!.load(as: Int32.self) }; line("qsort", qs)
  var ts = timespec(); clock_gettime(CLOCK_REALTIME, &ts); let ms = Int(ts.tv_sec) * 1000 + Int(ts.tv_nsec) / 1_000_000; line("milliseconds now", ms > 1_700_000_000_000)
}
extension Array { var withUnsafeTemporary: Int { withUnsafeTemporaryAllocation(of: Int.self, capacity: count) { b in for i in b.indices { b[i] = i * 5_000_000_000 }; return b.reduce(0, +) } } }

actor Counter { var n = 0; func add(_ k: Int) -> Int { n += k; return n } }
func fib(_ n: Int) async -> Int { n < 2 ? n : await fib(n - 1) + fib(n - 2) }
func tasks() async {
  let c = Counter(); for _ in 0..<5 { _ = await c.add(cap) }; line("actor", await c.n)
  line("async", await fib(15)); async let l = fib(10); async let r = fib(11); line("async let", await l + r)
  line("group", await withTaskGroup(of: Int.self) { g in for i in 0..<20 { g.addTask { i * cap } }; var t = 0; for await v in g { t += v }; return t })
  let s = AsyncStream<Int> { k in for i in 0..<5 { k.yield(i * cap) }; k.finish() }; var t = 0; for await v in s { t += v }; line("stream", t)
  let t0 = ContinuousClock.now; try? await Task.sleep(nanoseconds: 3_000_000); line("slept", ContinuousClock.now - t0 >= .milliseconds(3))
  line("checked", await withCheckedContinuation { $0.resume(returning: cap) }); let tk = Task(priority: .high) { Task.currentPriority.rawValue > 0 }; line("priority", await tk.value)
  let m = Model(); var changed = false; withObservationTracking { _ = m.total } onChange: { changed = true }; m.total += 1; m.items.append(cap); line("observable", (changed, m.total, m.items))
  line("duration", (Duration.seconds(5_000_000_000), Duration.milliseconds(1_767_163_200_000).components.seconds))
}
let cap = 419_320_825_566
@main struct Main { static func main() async { integers(); collections(); strings(); types(); memory(); await tasks()
  line("arguments", CommandLine.arguments.count); print("done") } }
