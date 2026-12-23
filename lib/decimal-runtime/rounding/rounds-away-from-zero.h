/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "dropped-part.h"
#include "rounding-mode.h"

/* Whether the kept digits grow by one unit. If not, dropping the rest rounds toward zero. */
int au_decimal_rounds_away_from_zero(au_rounding_mode_t mode, int negative, int kept_is_odd, au_dropped_part_t dropped) {
  if (dropped == AU_DROPPED_NOTHING) return 0;
  switch (mode) {
    case AU_ROUND_NEAREST_EVEN: return dropped == AU_DROPPED_ABOVE_HALF || (dropped == AU_DROPPED_HALF && kept_is_odd);
    case AU_ROUND_NEAREST_AWAY_FROM_ZERO: return dropped != AU_DROPPED_BELOW_HALF;
    case AU_ROUND_NEAREST_TOWARD_ZERO: return dropped == AU_DROPPED_ABOVE_HALF;
    case AU_ROUND_AWAY_FROM_ZERO: return 1;
    case AU_ROUND_TOWARD_ZERO: return 0;
    case AU_ROUND_TOWARD_GREATER: return !negative;
    case AU_ROUND_TOWARD_LESSER: return negative;
  }
  return 0;
}
