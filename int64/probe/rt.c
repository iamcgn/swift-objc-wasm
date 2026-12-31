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
