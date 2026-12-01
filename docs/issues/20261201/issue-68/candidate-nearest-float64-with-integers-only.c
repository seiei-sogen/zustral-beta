/* Candidate replacement for zd_to_double of the prototype runtime (issue #68). Throwaway.
   The nearest Float64, ties to the even significand. No libc call and no floating-point
   arithmetic, so the floating-point rounding mode cannot change the result. */
double zd_to_double(au_decimal_t x, int s) {
  union { double f; unsigned long long bits; } u;
  zd_u128 n = zd_abs(x), d = zd_pow10(s);
  if (n == 0) { u.bits = 0; return u.f; }
  zd_u128 q = n / d, r = n % d;
  /* The value is (q + r / d) * 2^e. Bring q to exactly 54 bits: the 53 kept bits and the half bit. */
  int e = 0, sticky = 0;
  while (q >> 54) { sticky |= (int)(q & 1); q >>= 1; e++; }
  while (!(q >> 53)) {
    r *= 2; /* r < d <= 10^38 < 2^127, so 2 * r cannot wrap. */
    q *= 2; e--;
    if (r >= d) { r -= d; q |= 1; }
  }
  sticky |= r != 0;
  unsigned long long m = (unsigned long long)(q >> 1);
  if ((q & 1) && (sticky || (m & 1))) m++;
  e++;
  if (m >> 53) { m >>= 1; e++; }
  /* 10^-38 <= |value| < 10^38: the exponent is never subnormal and never overflows. */
  u.bits = ((unsigned long long)(x < 0) << 63) | ((unsigned long long)(e + 52 + 1023) << 52) | (m & 0xfffffffffffffULL);
  return u.f;
}
