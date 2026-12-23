/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once

/* docs/decimal.md, section 7.1. The numbers are the tags of the union RoundingMode, so the
   union must declare its cases in this order. */
typedef enum {
  AU_ROUND_NEAREST_EVEN,
  AU_ROUND_NEAREST_AWAY_FROM_ZERO,
  AU_ROUND_NEAREST_TOWARD_ZERO,
  AU_ROUND_AWAY_FROM_ZERO,
  AU_ROUND_TOWARD_ZERO,
  AU_ROUND_TOWARD_GREATER,
  AU_ROUND_TOWARD_LESSER
} au_rounding_mode_t;
