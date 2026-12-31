// The same work for every variant: Int arithmetic, arrays, sorting, a dictionary, bytes, structs.
struct P { var x: Int; var y: Int; var w: Double }
@inline(never) func sum(_ n: Int) -> Int { var a = [Int](); a.reserveCapacity(n); for i in 0..<n { a.append(i &* 7) }
  var t = 0; for _ in 0..<200 { for v in a { t = t &+ v } }; return t }
@inline(never) func index(_ n: Int) -> Int { var a = [Int32](repeating: 3, count: n); var t = 0
  for r in 0..<100 { for i in 1..<n { a[i] = a[i &- 1] &+ Int32(truncatingIfNeeded: r); t += Int(a[i] & 1) } }; return t }
@inline(never) func sort(_ n: Int) -> Int { var s: UInt32 = 1; var a = [Int](); a.reserveCapacity(n)
  for _ in 0..<n { s = s &* 1664525 &+ 1013904223; a.append(Int(s >> 2)) }; a.sort(); return a[n / 2] }
@inline(never) func dict(_ n: Int) -> Int { var d = [Int: Int](); for i in 0..<n { d[i &* 31] = i }
  var t = 0; for i in 0..<n { t = t &+ (d[i &* 31] ?? 0) }; return t & 0xffff }
@inline(never) func bytes(_ n: Int) -> Int { let a = [UInt8](repeating: 65, count: n); var t = 0
  for _ in 0..<50 { for b in a where b != 10 { t += 1 } }; return t }
@inline(never) func structs(_ n: Int) -> Int { var a = [P](); for i in 0..<n { a.append(P(x: i, y: n - i, w: 1)) }
  var t = 0; for _ in 0..<50 { for i in a.indices { a[i].x &+= a[i].y; if a[i].x > n { a[i].x = i; t += 1 } } }; return t }
@inline(never) func matrix(_ n: Int) -> Int { let a = [Double](repeating: 1.5, count: n * n); var c = [Double](repeating: 0, count: n * n)
  for i in 0..<n { for k in 0..<n { let v = a[i * n + k]; for j in 0..<n { c[i * n + j] += v * a[k * n + j] } } }; return Int(c[n]) }

@_expose(wasm, "bench") @_cdecl("bench") public func bench(_ which: Int32) -> Int32 {
  let r: Int
  switch which {
  case 0: r = sum(200_000)
  case 1: r = index(200_000)
  case 2: r = sort(400_000)
  case 3: r = dict(300_000)
  case 4: r = bytes(1_000_000)
  case 5: r = structs(100_000)
  case 6: r = matrix(220)
  default: r = MemoryLayout<Int>.size
  }
  return Int32(truncatingIfNeeded: r)
}
