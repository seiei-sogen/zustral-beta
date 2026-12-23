/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once

/* The value of a Decimal[P, S] is its coefficient * 10^-S, with |coefficient| < 10^P and P <= 38. */
typedef __int128 au_decimal_t;

/* The absolute value of a coefficient. */
typedef unsigned __int128 au_decimal_magnitude_t;
