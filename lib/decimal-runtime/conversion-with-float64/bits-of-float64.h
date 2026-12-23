/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once

/* A Float64 and its bits: from the top, 1 bit of sign, 11 of exponent, 52 of fraction. */
typedef union {
  double value;
  unsigned long long bits;
} au_float64_t;
