typedef __SIZE_TYPE__ size_t; typedef __UINTPTR_TYPE__ up;
extern unsigned char __heap_base; static up top; static void *lists[40];
static int cls(size_t n) { int c = 4; while (((size_t)1 << c) < n) c++; return c; }
int posix_memalign(void **p, size_t al, size_t n) {
  int c = cls(n + 16 + (al > 16 ? al : 0)); char *m;
  if (lists[c]) { m = lists[c]; lists[c] = *(void **)m; }
  else { if (!top) top = ((up)&__heap_base + 15) & ~(up)15; m = (char *)top; top += (size_t)1 << c;
    while (((up)__builtin_wasm_memory_size(0) << 16) < top) if ((long)__builtin_wasm_memory_grow(0, 256) == -1) return 12; }
  up u = ((up)m + 16 + (al > 16 ? al - 1 : 0)); if (al > 16) u &= ~(up)(al - 1);
  ((void **)u)[-1] = m; ((int *)u)[-4] = c; *p = (void *)u; return 0; }
void free(void *p) { if (!p) return; void *m = ((void **)p)[-1]; int c = ((int *)p)[-4]; *(void **)m = lists[c]; lists[c] = m; }
void arc4random_buf(void *p, size_t n) { for (size_t i = 0; i < n; i++) ((char *)p)[i] = 42; }
void *memset(void *d, int v, size_t n) { __builtin_memset(d, v, n); return d; }
void *memcpy(void *d, const void *s, size_t n) { __builtin_memcpy(d, s, n); return d; }
void *memmove(void *d, const void *s, size_t n) { __builtin_memmove(d, s, n); return d; }
int putchar(int c) { return c; }
void *__stack_chk_guard = (void *)0x1234; void __stack_chk_fail(void) { __builtin_trap(); }
#ifdef NEED_MULTI3 /* compiler-rt's, for a 64-bit multiply that checks for overflow */
typedef unsigned long long u64; typedef long long i64;
__int128 __multi3(__int128 a, __int128 b) {
  u64 x = (u64)a, y = (u64)b, m = 0xffffffff, l = (x & m) * (y & m), t = l >> 32; l &= m;
  t += (x >> 32) * (y & m); l += (t & m) << 32; u64 h = t >> 32; t = l >> 32; l &= m; t += (y >> 32) * (x & m);
  l += (t & m) << 32; h += t >> 32; h += (x >> 32) * (y >> 32); h += (u64)(a >> 64) * y + x * (u64)(b >> 64);
  return ((__int128)h << 64) | l; }
#endif
