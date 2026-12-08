enum e { A = 1 << 3, B = A | 2, C = sizeof(int) * 2 };
typedef int (*cb_t)(int, const char *, ...);
extern int printf(const char *fmt, ...);