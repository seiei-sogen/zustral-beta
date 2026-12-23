/-!
# Zustral `Decimal[P, S]` 仕様の形式化

`docs/decimal.md` の算術の意味論を Lean 4 に写したもの。Mathlib には頼らない。

* 定義はすべて実行できる。`#guard` で仕様書の表（3.2節、7.2節）を計算し直している。
* 定理は、どれもこのファイルの中で証明してある。`sorry`、`axiom`、`native_decide` は使わない。
* Lean 4.35.0 で `lean Decimal.lean` が通る。

値は係数（値を 10^S 倍した整数）で持つ（2節）。型 `Decimal[P, S]` の値は、
`InRange P c` を満たす係数 `c : Int` である。
-/

namespace Zustral.Decimal

/-! ## 型（1節、2節） -/

/-- `Decimal[P, S]` が型として書けること（1節）。 -/
def ValidType (P S : Nat) : Prop := 1 ≤ P ∧ P ≤ 38 ∧ S ≤ P

/-- 係数 `c` が精度 `P` の範囲にあること（6節の手順3）。範囲は正負で対称である。 -/
def InRange (P : Nat) (c : Int) : Prop := c.natAbs < 10 ^ P

instance (P : Nat) (c : Int) : Decidable (InRange P c) := by
  unfold InRange; infer_instance

/-! ## 丸め（7節） -/

/-- 丸めモード（7.1節）。 -/
inductive RoundingMode where
  | towardGreater
  | towardLesser
  | towardZero
  | awayFromZero
  | nearestEven
  | nearestAwayFromZero
  | nearestTowardZero
  deriving DecidableEq, Repr

/--
正確な値 `n / d`（`0 < d`）を整数へ丸める。6節の手順2にあたる。
`round` も `divide` も、正確な値を分数にしてから、これを1回だけ呼ぶ。

`d > 0` のとき、Lean の `Int` の `/` は床、`%` は 0 以上 `d` 未満の余りである。
`q` が小さい方の目盛り、`q + 1` が大きい方の目盛りになる。
-/
def roundDiv (m : RoundingMode) (n d : Int) : Int :=
  let q := n / d
  let r := n % d
  if r = 0 then q
  else
    let up := q + 1
    match m with
    | .towardGreater => up
    | .towardLesser => q
    | .towardZero => if n < 0 then up else q
    | .awayFromZero => if n < 0 then q else up
    | .nearestEven =>
        if 2 * r < d then q else if d < 2 * r then up
        else if q % 2 = 0 then q else up
    | .nearestAwayFromZero =>
        if 2 * r < d then q else if d < 2 * r then up
        else if n < 0 then q else up
    | .nearestTowardZero =>
        if 2 * r < d then q else if d < 2 * r then up
        else if n < 0 then up else q

/-- スケール `S` の係数 `c` を、スケール `S'` へ丸める（`round`、9.3節）。範囲の検査は別。 -/
def rescale (m : RoundingMode) (S S' : Nat) (c : Int) : Int :=
  if S ≤ S' then c * 10 ^ (S' - S) else roundDiv m c (10 ^ (S - S'))

/--
`divide(a, b, mode)` の、範囲の検査の前の係数（5.3節）。
`a` はスケール `Sa`、`b` はスケール `Sb`、結果はスケール `S`。`b = 0` なら `none`。
正確な値は `(a / 10^Sa) / (b / 10^Sb) = (a * 10^(Sb + S)) / (b * 10^Sa) / 10^S` である。
-/
def divideCoeff (m : RoundingMode) (Sa Sb S : Nat) (a b : Int) : Option Int :=
  if b = 0 then none
  else
    let n := a * 10 ^ (Sb + S)
    let d := b * 10 ^ Sa
    some (if 0 < d then roundDiv m n d else roundDiv m (-n) (-d))

/--
`multiply(a, b, mode)` の、範囲の検査の前の係数（5.2節）。
`a` はスケール `Sa`、`b` はスケール `Sb`、結果はスケール `S`。
正確な積の係数 `a * b` はスケール `Sa + Sb` で、それを1回だけ丸める。
だから、`round(a * b, mode)` と同じ値になる。
-/
def multiplyCoeff (m : RoundingMode) (Sa Sb S : Nat) (a b : Int) : Int :=
  rescale m (Sa + Sb) S (a * b)

/-! ### 7.2節の表 -/

section Table72
open RoundingMode

#guard roundDiv nearestEven 2345 10 = 234
#guard roundDiv nearestEven 2355 10 = 236
#guard roundDiv nearestEven (-2345) 10 = -234
#guard roundDiv nearestEven 2344 10 = 234

#guard roundDiv nearestAwayFromZero 2345 10 = 235
#guard roundDiv nearestAwayFromZero 2355 10 = 236
#guard roundDiv nearestAwayFromZero (-2345) 10 = -235
#guard roundDiv nearestAwayFromZero 2344 10 = 234

#guard roundDiv nearestTowardZero 2345 10 = 234
#guard roundDiv nearestTowardZero 2355 10 = 235
#guard roundDiv nearestTowardZero (-2345) 10 = -234
#guard roundDiv nearestTowardZero 2344 10 = 234

#guard roundDiv awayFromZero 2345 10 = 235
#guard roundDiv awayFromZero 2355 10 = 236
#guard roundDiv awayFromZero (-2345) 10 = -235
#guard roundDiv awayFromZero 2344 10 = 235

#guard roundDiv towardZero 2345 10 = 234
#guard roundDiv towardZero 2355 10 = 235
#guard roundDiv towardZero (-2345) 10 = -234
#guard roundDiv towardZero 2344 10 = 234

#guard roundDiv towardGreater 2345 10 = 235
#guard roundDiv towardGreater 2355 10 = 236
#guard roundDiv towardGreater (-2345) 10 = -234
#guard roundDiv towardGreater 2344 10 = 235

#guard roundDiv towardLesser 2345 10 = 234
#guard roundDiv towardLesser 2355 10 = 235
#guard roundDiv towardLesser (-2345) 10 = -235
#guard roundDiv towardLesser 2344 10 = 234

-- 6節：999.96 を Decimal[4, 1] へ丸めると 1000.0 になり、桁あふれである。
#guard rescale nearestAwayFromZero 2 1 99996 = 10000
#guard ¬ InRange 4 (rescale nearestAwayFromZero 2 1 99996)

-- 5.2節：8.33 と 1.20 の積 9.996 を Decimal[3, 2] へ丸めると、切り捨てなら 9.99、最も近い値なら桁あふれである。
#guard multiplyCoeff towardZero 2 2 2 833 120 = 999
#guard ¬ InRange 3 (multiplyCoeff nearestEven 2 2 2 833 120)

-- 16節：100 円を3人で分けると 33、33、34。
#guard divideCoeff towardZero 0 0 0 100 3 = some 33

end Table72

/-! ## 定理1：乗算は桁あふれしない（5.2節） -/

/-- 積の係数は、必ず `Decimal[P1 + P2, S1 + S2]` の範囲に収まる。 -/
theorem mul_inRange (P1 P2 : Nat) (a b : Int)
    (ha : InRange P1 a) (hb : InRange P2 b) :
    InRange (P1 + P2) (a * b) := by
  unfold InRange at *
  rw [Int.natAbs_mul, Nat.pow_add]
  exact Nat.mul_lt_mul'' ha hb

/-! ## 定理2：`widen` は失敗しない（9.2節） -/

/-- `Decimal[P, S]` から `Decimal[P', S']` へ `widen` が通る条件。 -/
def WidenOk (P S P' S' : Nat) : Prop := S ≤ S' ∧ P - S ≤ P' - S'

/-- 条件を満たせば、元の型のどの値も、変換先で正確に表せる。 -/
theorem widen_inRange (P S P' S' : Nat) (c : Int)
    (hS : S ≤ P) (hS' : S' ≤ P') (hw : WidenOk P S P' S')
    (hc : InRange P c) :
    InRange P' (c * 10 ^ (S' - S)) := by
  unfold InRange at *
  rw [Int.natAbs_mul, Int.natAbs_pow]
  have hpos : 0 < 10 ^ (S' - S) := Nat.pow_pos (by decide)
  have hle : P + (S' - S) ≤ P' := by have := hw.1; have := hw.2; omega
  calc c.natAbs * 10 ^ (S' - S)
      < 10 ^ P * 10 ^ (S' - S) := Nat.mul_lt_mul_of_pos_right hc hpos
    _ = 10 ^ (P + (S' - S)) := (Nat.pow_add ..).symm
    _ ≤ 10 ^ P' := Nat.pow_le_pow_right (by decide) hle

/-- 値が等しいという式は、係数の絶対値についても成り立つ。 -/
theorem widen_natAbs_eq (S S' : Nat) (c c' : Int)
    (h : c' * 10 ^ S = c * 10 ^ S') :
    c'.natAbs * 10 ^ S = c.natAbs * 10 ^ S' := by
  simpa [Int.natAbs_mul, Int.natAbs_pow] using congrArg Int.natAbs h

/-- 条件は必要でもある。満たさなければ、表せない値が元の型にある。 -/
theorem widen_complete (P S P' S' : Nat)
    (hP : 1 ≤ P) (hS : S ≤ P) (hS' : S' ≤ P')
    (hw : ¬ WidenOk P S P' S') :
    ∃ c : Int, InRange P c ∧
      ¬ ∃ c' : Int, InRange P' c' ∧ c' * 10 ^ S = c * 10 ^ S' := by
  by_cases hSS : S ≤ S'
  · refine ⟨10 ^ (P - 1), ?_, fun ⟨c', hc', h⟩ => ?_⟩
    · unfold InRange
      rw [Int.natAbs_pow]
      exact Nat.pow_lt_pow_right (by decide) (by omega)
    · have h' := widen_natAbs_eq _ _ _ _ h
      rw [Int.natAbs_pow] at h'
      have hlt : 10 ^ (P - 1 + S') < 10 ^ (P' + S) := by
        rw [Nat.pow_add, Nat.pow_add]
        exact h' ▸ Nat.mul_lt_mul_of_pos_right hc' (Nat.pow_pos (by decide))
      have := (Nat.pow_lt_pow_iff_right (by decide)).1 hlt
      exact hw ⟨hSS, by omega⟩
  · refine ⟨1, Nat.one_lt_pow (by omega) (by decide), fun ⟨c', _, h⟩ => ?_⟩
    have h' := widen_natAbs_eq _ _ _ _ h
    have hlt : 10 ^ S' < 10 ^ S := Nat.pow_lt_pow_right (by decide) (by omega)
    have hpos : 0 < 10 ^ S' := Nat.pow_pos (by decide)
    rw [Int.natAbs_one, Nat.one_mul] at h'
    rcases Nat.eq_zero_or_pos c'.natAbs with h0 | h0
    · rw [h0] at h'; omega
    · have := Nat.le_mul_of_pos_left (10 ^ S) h0
      omega

/-- 整数型（9.1節）。`index` と `byteSize` は 64 ビットの符号なしとして数える。 -/
inductive IntType where
  | nat8 | nat16 | nat32 | nat64
  | int8 | int16 | int32 | int64
  | index | byteSize
  deriving DecidableEq, Repr

namespace IntType

def minValue : IntType → Int
  | int8 => -(2 ^ 7) | int16 => -(2 ^ 15) | int32 => -(2 ^ 31) | int64 => -(2 ^ 63)
  | _ => 0

def maxValue : IntType → Int
  | nat8 => 2 ^ 8 - 1 | nat16 => 2 ^ 16 - 1 | nat32 => 2 ^ 32 - 1 | nat64 => 2 ^ 64 - 1
  | int8 => 2 ^ 7 - 1 | int16 => 2 ^ 15 - 1 | int32 => 2 ^ 31 - 1 | int64 => 2 ^ 63 - 1
  | index => 2 ^ 64 - 1 | byteSize => 2 ^ 64 - 1

/-- 9.2節の桁数の表。 -/
def digits : IntType → Nat
  | nat8 | int8 => 3
  | nat16 | int16 => 5
  | nat32 | int32 => 10
  | int64 => 19
  | nat64 | index | byteSize => 20

end IntType

/-- 桁数の表は正しい。その型のどの値も `Decimal[桁数, 0]` に収まる。 -/
theorem intType_digits_sound (t : IntType) (n : Int)
    (hlo : t.minValue ≤ n) (hhi : n ≤ t.maxValue) :
    InRange t.digits n := by
  unfold InRange
  cases t <;>
    simp only [IntType.minValue, IntType.maxValue, IntType.digits] at * <;>
    omega

/-- 桁数の表は最小である。1桁減らすと、収まらない値がある。 -/
theorem intType_digits_minimal (t : IntType) :
    ¬ InRange (t.digits - 1) t.maxValue := by
  cases t <;> decide

/-- 整数型からの `widen` は、桁数が `P' - S'` 以下なら失敗しない。 -/
theorem widen_int_inRange (t : IntType) (P' S' : Nat) (n : Int)
    (hS' : S' ≤ P') (hd : t.digits ≤ P' - S')
    (hlo : t.minValue ≤ n) (hhi : n ≤ t.maxValue) :
    InRange P' (n * 10 ^ S') := by
  exact widen_inRange t.digits 0 P' S' n (Nat.zero_le _) hS'
    ⟨Nat.zero_le _, hd⟩ (intType_digits_sound t n hlo hhi)

/-- 整数型がどの値も持てる `Decimal[P, 0]` の、P の最大（9.2節）。符号のない型には、ない。 -/
def IntType.widestDecimal : IntType → Option Nat
  | .int8 => some 2 | .int16 => some 4 | .int32 => some 9 | .int64 => some 18
  | _ => none

/-- `Decimal[P, 0]` から整数型への `widen` は、P がその最大以下なら失敗しない。 -/
theorem widen_to_int_inRange (t : IntType) (w P : Nat) (c : Int)
    (hw : t.widestDecimal = some w) (hP : P ≤ w) (hc : InRange P c) :
    t.minValue ≤ c ∧ c ≤ t.maxValue := by
  have h : c.natAbs < 10 ^ w := Nat.lt_of_lt_of_le hc (Nat.pow_le_pow_right (by decide) hP)
  cases t <;> simp only [IntType.widestDecimal, Option.some.injEq, reduceCtorEq] at hw <;>
    subst hw <;> simp only [IntType.minValue, IntType.maxValue] <;> omega

/--
条件は必要でもある。P がその最大を超えれば、整数型が持てない値がある。符号のない型は、
どの P でも -1 を持てない。小数部のある型から通らないことは、`widen_complete` から出る。
-/
theorem widen_to_int_complete (t : IntType) (P : Nat) (hP : 1 ≤ P)
    (h : ∀ w, t.widestDecimal = some w → w < P) :
    ∃ c : Int, InRange P c ∧ ¬ (t.minValue ≤ c ∧ c ≤ t.maxValue) := by
  have fits (c : Int) (k : Nat) (hc : c.natAbs < 10 ^ k) (hk : k ≤ P) : InRange P c := by
    unfold InRange
    exact Nat.lt_of_lt_of_le hc (Nat.pow_le_pow_right (by decide) hk)
  cases t
  case int8 => exact ⟨999, fits _ 3 (by decide) (h 2 rfl), by decide⟩
  case int16 => exact ⟨99999, fits _ 5 (by decide) (h 4 rfl), by decide⟩
  case int32 => exact ⟨9999999999, fits _ 10 (by decide) (h 9 rfl), by decide⟩
  case int64 => exact ⟨9999999999999999999, fits _ 19 (by decide) (h 18 rfl), by decide⟩
  all_goals exact ⟨-1, fits _ 1 (by decide) hP, by decide⟩

/-! ## 定理3：丸めは隣り合う目盛りのどちらかを取る（7.1節） -/

/-- 正確な値が目盛りの上にあれば、どのモードでも結果はその値である。 -/
theorem roundDiv_exact (m : RoundingMode) (k d : Int) (hd : 0 < d) :
    roundDiv m (k * d) d = k := by
  have hr : k * d % d = 0 := Int.mul_emod_left k d
  have hq : k * d / d = k := Int.mul_ediv_cancel k (by omega)
  simp [roundDiv, hr, hq]

/-- 結果は、小さい方の目盛り `n / d` か、大きい方の目盛り `n / d + 1` である。 -/
theorem roundDiv_neighbors (m : RoundingMode) (n d : Int) (hd : 0 < d) :
    roundDiv m n d = n / d ∨ roundDiv m n d = n / d + 1 := by
  have _ := hd -- 証明には要らない。`d` の符号によらず成り立つ。
  cases m <;> simp only [roundDiv] <;> repeat' split
  all_goals omega

/--
2つの目盛りと余りの関係。`omega` は変数どうしの積と商を1つの項とみなすので、
丸めの定理に要る性質を、ここにまとめて渡す。
-/
theorem roundDiv_floor (n d : Int) (hd : 0 < d) :
    n / d * d + n % d = n ∧ 0 ≤ n % d ∧ n % d < d ∧ (n / d + 1) * d = n / d * d + d :=
  ⟨Int.ediv_mul_add_emod n d, Int.emod_nonneg n (by omega), Int.emod_lt_of_pos n hd,
    by rw [Int.add_mul, Int.one_mul]⟩

/-- 誤差は1目盛り未満である。 -/
theorem roundDiv_error_lt (m : RoundingMode) (n d : Int) (hd : 0 < d) :
    (roundDiv m n d * d - n).natAbs < d.natAbs := by
  have := roundDiv_floor n d hd
  cases m <;> simp only [roundDiv] <;> repeat' split
  all_goals omega

theorem roundDiv_towardLesser (n d : Int) (hd : 0 < d) :
    roundDiv .towardLesser n d * d ≤ n := by
  have := roundDiv_floor n d hd
  simp only [roundDiv]; split <;> omega

theorem roundDiv_towardGreater (n d : Int) (hd : 0 < d) :
    n ≤ roundDiv .towardGreater n d * d := by
  have := roundDiv_floor n d hd
  simp only [roundDiv]; split <;> omega

/-- 小さい方の目盛りが負になるのは、正確な値が負のときで、そのときに限る。 -/
theorem roundDiv_floor_neg_iff (n d : Int) (hd : 0 < d) : n / d < 0 ↔ n < 0 := by
  rw [Int.ediv_lt_iff_lt_mul hd, Int.zero_mul]

/-- 切り捨ては、絶対値を増やさない。 -/
theorem roundDiv_towardZero (n d : Int) (hd : 0 < d) :
    (roundDiv .towardZero n d * d).natAbs ≤ n.natAbs := by
  have := roundDiv_floor n d hd
  have := roundDiv_floor_neg_iff n d hd
  simp only [roundDiv]; repeat' split
  · omega
  · have : (n / d + 1) * d ≤ 0 := Int.mul_nonpos_of_nonpos_of_nonneg (by omega) (by omega)
    omega
  · have : 0 ≤ n / d * d := Int.mul_nonneg (by omega) (by omega)
    omega

/-- 切り上げは、絶対値を減らさない。 -/
theorem roundDiv_awayFromZero (n d : Int) (hd : 0 < d) :
    n.natAbs ≤ (roundDiv .awayFromZero n d * d).natAbs := by
  have := roundDiv_floor n d hd
  simp only [roundDiv]; repeat' split
  all_goals omega

/-- 3つの「近い方」のモードは、誤差が半目盛り以下である。 -/
theorem roundDiv_nearest (m : RoundingMode) (n d : Int) (hd : 0 < d)
    (hm : m = .nearestEven ∨ m = .nearestAwayFromZero ∨ m = .nearestTowardZero) :
    2 * (roundDiv m n d * d - n).natAbs ≤ d.natAbs := by
  have := roundDiv_floor n d hd
  rcases hm with rfl | rfl | rfl <;> simp only [roundDiv] <;> repeat' split
  all_goals omega

/-- 目盛りの上にない値の符号を変えると、2つの目盛りは、符号が変わって入れ替わる。 -/
theorem roundDiv_floor_of_neg (n d : Int) (hd : 0 < d) (hr : n % d ≠ 0) :
    -n / d = -(n / d + 1) ∧ -n % d = d - n % d := by
  have := roundDiv_floor n d hd
  refine (Int.ediv_emod_unique hd).2 ⟨?_, by omega, by omega⟩
  rw [Int.mul_neg, Int.mul_comm d]; omega

/-- 目盛りの上にある値では、どのモードも符号について対称である。 -/
theorem roundDiv_neg_of_exact (m m' : RoundingMode) (n d : Int) (hd : 0 < d)
    (hr : n % d = 0) : roundDiv m (-n) d = -roundDiv m' n d := by
  obtain ⟨k, rfl⟩ := Int.dvd_of_emod_eq_zero hr
  rw [Int.mul_comm d k, ← Int.neg_mul, roundDiv_exact _ _ _ hd, roundDiv_exact _ _ _ hd]

/-- 丸めは符号について対称である。対称でないのは `towardGreater` と `towardLesser` だけ。 -/
theorem roundDiv_neg (m : RoundingMode) (n d : Int) (hd : 0 < d)
    (hm : m ≠ .towardGreater ∧ m ≠ .towardLesser) :
    roundDiv m (-n) d = -roundDiv m n d := by
  by_cases hr : n % d = 0
  · exact roundDiv_neg_of_exact m m n d hd hr
  · have := roundDiv_floor n d hd
    obtain ⟨hq, hs⟩ := roundDiv_floor_of_neg n d hd hr
    have hn : n ≠ 0 := by rintro rfl; simp at hr
    cases m <;> simp at hm <;> simp only [roundDiv, hq, hs] <;> repeat' split
    all_goals omega

theorem roundDiv_neg_towardGreater (n d : Int) (hd : 0 < d) :
    roundDiv .towardGreater (-n) d = -roundDiv .towardLesser n d := by
  by_cases hr : n % d = 0
  · exact roundDiv_neg_of_exact _ _ n d hd hr
  · have := roundDiv_floor n d hd
    obtain ⟨hq, hs⟩ := roundDiv_floor_of_neg n d hd hr
    simp only [roundDiv, hq, hs]; repeat' split
    all_goals omega

/-- 丸めは単調である。 -/
theorem roundDiv_mono (m : RoundingMode) (n n' d : Int) (hd : 0 < d) (h : n ≤ n') :
    roundDiv m n d ≤ roundDiv m n' d := by
  have hq : n / d ≤ n' / d := Int.ediv_le_ediv hd h
  by_cases he : n / d = n' / d
  · have := roundDiv_floor n d hd
    have := roundDiv_floor n' d hd
    have := roundDiv_floor_neg_iff n d hd
    have := roundDiv_floor_neg_iff n' d hd
    cases m <;> simp only [roundDiv, he] at * <;> repeat' split
    all_goals omega
  · have := roundDiv_neighbors m n d hd
    have := roundDiv_neighbors m n' d hd
    omega

/-! ## 定理4：正準の表記は必ず読める（11節） -/

/-- 左を `0` で埋めて、ちょうど `n` 文字にする。 -/
def padZeros (n : Nat) (s : String) : String :=
  String.ofList (List.replicate (n - s.length) '0') ++ s

/-- 正準の表記（11.1節）。 -/
def render (S : Nat) (c : Int) : String :=
  let a := c.natAbs
  let sign := if c < 0 then "-" else ""
  let intPart := toString (a / 10 ^ S)
  if S = 0 then sign ++ intPart
  else sign ++ intPart ++ "." ++ padZeros S (toString (a % 10 ^ S))

/-- 1桁以上の ASCII の数字の列を読む。空の列と、数字でない文字は `none`。 -/
def digitsValue (cs : List Char) : Option Nat :=
  if cs.isEmpty then none
  else cs.foldlM
    (fun acc ch => if ch.isDigit then some (acc * 10 + (ch.toNat - '0'.toNat)) else none) 0

/-- `parse`（11.3節）。値が `Decimal[P, S]` で正確に表せるときだけ `some`。丸めない。 -/
def parse (P S : Nat) (s : String) : Option Int :=
  let cs := s.toList
  let (neg, body) : Bool × List Char :=
    match cs with
    | '-' :: t => (true, t)
    | '+' :: t => (false, t)
    | t => (false, t)
  let (intDigits, rest) := body.span (fun ch => ch != '.')
  -- 小数点があるなら、後ろに1桁以上の数字が要る。
  let frac? : Option (List Char) :=
    match rest with
    | [] => some []
    | _ :: f => if f.isEmpty then none else some f
  match frac?, digitsValue intDigits with
  | some frac, some i =>
    match (if frac.isEmpty then some 0 else digitsValue frac) with
    | none => none
    | some f =>
      let k := frac.length
      let num := i * 10 ^ k + f   -- 値は num / 10^k
      let coeff? : Option Nat :=
        if k ≤ S then some (num * 10 ^ (S - k))
        else if num % 10 ^ (k - S) = 0 then some (num / 10 ^ (k - S))
        else none
      match coeff? with
      | none => none
      | some c =>
        if c < 10 ^ P then some (if neg then -(c : Int) else (c : Int)) else none
  | _, _ => none

-- 11.1節の例
#guard render 2 150 = "1.50"
#guard render 2 (-5) = "-0.05"
#guard render 2 0 = "0.00"
#guard render 0 (-42) = "-42"

-- 11.3節の例（Decimal[7, 2]）
#guard parse 7 2 "1.5" = some 150
#guard parse 7 2 "1.500" = some 150
#guard parse 7 2 "007.50" = some 750
#guard parse 7 2 "+1.50" = some 150
#guard parse 7 2 "-0" = some 0
#guard parse 7 2 "-0.00" = some 0
#guard parse 7 2 "1.234" = none
#guard parse 7 2 "100000.00" = none
#guard parse 7 2 ".5" = none
#guard parse 7 2 "5." = none
#guard parse 7 2 "" = none
#guard parse 7 2 "-" = none
#guard parse 7 2 " 1.50" = none
#guard parse 7 2 "1'000.25" = none
#guard parse 7 2 "1.5e3" = none
#guard parse 7 2 "1.2.3" = none

/-- 数字だけの空でない列では、`digitsValue` は core の `Nat.ofDigitChars` と同じ値を返す。 -/
theorem digitsValue_of_isDigit (cs : List Char) (hne : cs ≠ []) (hd : ∀ ch ∈ cs, ch.isDigit) :
    digitsValue cs = some (Nat.ofDigitChars 10 cs 0) := by
  have foldlM_eq : ∀ (l : List Char) (acc : Nat), (∀ ch ∈ l, ch.isDigit) →
      l.foldlM (fun acc ch =>
        if ch.isDigit then some (acc * 10 + (ch.toNat - '0'.toNat)) else none) acc
        = some (Nat.ofDigitChars 10 l acc) := by
    intro l
    induction l with
    | nil => intro acc _; simp
    | cons ch t ih =>
      intro acc h
      have hch : ch.isDigit := h ch (by simp)
      rw [List.foldlM_cons, ite_eq_left hch, Nat.ofDigitChars_cons, Nat.mul_comm 10 acc]
      exact ih _ (fun x hx => h x (by simp [hx]))
  simp only [digitsValue, List.isEmpty_iff, ite_eq_right hne]
  exact foldlM_eq cs 0 hd

/-- `padZeros` の結果は、`0` の列と `n` の数字の列をつないだものである。 -/
theorem padZeros_toString_toList (S n : Nat) :
    (padZeros S (toString n)).toList
      = List.replicate (S - (Nat.toDigits 10 n).length) '0' ++ Nat.toDigits 10 n := by
  simp [padZeros, ← String.length_toList]

/-- `n` が `S` 桁に収まるなら、`padZeros` の結果は、ちょうど `S` 文字である。 -/
theorem padZeros_toString_length (S n : Nat) (hS : 0 < S) (hn : n < 10 ^ S) :
    (padZeros S (toString n)).length = S := by
  have h := (Nat.length_toDigits_le_iff (b := 10) (by omega) hS).mpr hn
  rw [← String.length_toList, padZeros_toString_toList]
  simp
  omega

/-- 数字の列 `I` のあとが空か小数点なら、`span` は `I` のちょうど終わりで分ける。 -/
theorem parse_span_stops_at_dot (I rest : List Char) (hI : ∀ ch ∈ I, ch.isDigit)
    (hrest : rest = [] ∨ ∃ f, rest = '.' :: f) :
    (I ++ rest).span (fun ch => ch != '.') = (I, rest) := by
  have loop_eq : ∀ (l acc : List Char), (∀ ch ∈ l, ch.isDigit) →
      List.span.loop (fun ch => ch != '.') (l ++ rest) acc = (acc.reverse ++ l, rest) := by
    intro l
    induction l with
    | nil => intro acc _; rcases hrest with rfl | ⟨f, rfl⟩ <;> simp [List.span.loop]
    | cons d t ih =>
      intro acc h
      have hdot : (d != '.') = true := by
        rw [bne_iff_ne]
        rintro rfl
        exact absurd (h '.' (by simp)) (by decide)
      simp only [List.cons_append, List.span.loop, hdot]
      rw [ih _ (fun x hx => h x (by simp [hx]))]
      simp
  simpa [List.span] using loop_eq I [] hI

/-- 整数部 `I` と、ちょうど `S` 桁の小数部 `F` から組んだ文字列を、`parse` は係数に戻す。 -/
theorem parse_of_digit_lists (P S : Nat) (s : String) (neg : Bool) (I F : List Char)
    (hs : s.toList = (if neg then ['-'] else []) ++ (I ++ (if S = 0 then [] else '.' :: F)))
    (hI : I ≠ []) (hId : ∀ ch ∈ I, ch.isDigit) (hFd : ∀ ch ∈ F, ch.isDigit) (hF : F.length = S)
    (hP : Nat.ofDigitChars 10 I 0 * 10 ^ S + Nat.ofDigitChars 10 F 0 < 10 ^ P) :
    let n := Nat.ofDigitChars 10 I 0 * 10 ^ S + Nat.ofDigitChars 10 F 0
    parse P S s = some (if neg then -(n : Int) else (n : Int)) := by
  intro n
  have hstrip : (match s.toList with
      | '-' :: t => (true, t)
      | '+' :: t => (false, t)
      | t => (false, t)) = (neg, I ++ (if S = 0 then [] else '.' :: F)) := by
    rw [hs]
    cases neg with
    | true => rfl
    | false =>
      cases I with
      | nil => exact absurd rfl hI
      | cons d t =>
        have hd : d.isDigit := hId d (by simp)
        have hminus : d ≠ '-' := by rintro rfl; exact absurd hd (by decide)
        have hplus : d ≠ '+' := by rintro rfl; exact absurd hd (by decide)
        simp [hminus, hplus]
  have hspan : (I ++ (if S = 0 then [] else '.' :: F)).span (fun ch => ch != '.')
      = (I, if S = 0 then [] else '.' :: F) :=
    parse_span_stops_at_dot I _ hId (by split <;> simp)
  have hfrac : (if F.isEmpty then some 0 else digitsValue F) = some (Nat.ofDigitChars 10 F 0) := by
    cases F with
    | nil => rfl
    | cons d t => exact digitsValue_of_isDigit _ (by simp) hFd
  have hfrac? : (match (if S = 0 then [] else '.' :: F) with
      | [] => some []
      | _ :: f => if f.isEmpty then none else some f) = some F := by
    cases F with
    | nil => simp at hF; simp [← hF]
    | cons d t => simp at hF; simp [show S ≠ 0 by omega]
  simp only [parse, hstrip, hspan, hfrac?, digitsValue_of_isDigit I hI hId, hfrac, hF]
  simp [n, hP]

/-- 同じ型で、出力したものを `parse` すると、元の値の `some` になる。 -/
theorem parse_render (P S : Nat) (c : Int) (hS : S ≤ P) (hc : InRange P c) :
    parse P S (render S c) = some c := by
  have _ := hS -- 証明には要らない仮定である。文を変えずに、使われない変数の警告を避ける。
  let a := c.natAbs
  let F := if S = 0 then [] else (padZeros S (toString (a % 10 ^ S))).toList
  have hmod : a % 10 ^ S < 10 ^ S := Nat.mod_lt _ (Nat.pow_pos (by omega))
  have hsum : Nat.ofDigitChars 10 (Nat.toDigits 10 (a / 10 ^ S)) 0 * 10 ^ S
      + Nat.ofDigitChars 10 F 0 = a := by
    have hF : Nat.ofDigitChars 10 F 0 = a % 10 ^ S := by
      by_cases hS0 : S = 0
      · simp [F, hS0, Nat.mod_one]
      · simp only [F, ite_eq_right hS0, padZeros_toString_toList, Nat.ofDigitChars_append,
          Nat.ofDigitChars_replicate_zero, Nat.mul_zero, Nat.ofDigitChars_ten_toDigits]
    rw [hF, Nat.ofDigitChars_ten_toDigits, Nat.mul_comm]
    exact Nat.div_add_mod a (10 ^ S)
  have h := parse_of_digit_lists P S (render S c) (decide (c < 0)) (Nat.toDigits 10 (a / 10 ^ S)) F
    (by
      by_cases hS0 : S = 0 <;> by_cases hneg : c < 0 <;> simp [render, F, a, hS0, hneg])
    Nat.toDigits_ne_nil
    (fun ch hch => Nat.isDigit_of_mem_toDigits (by omega) (by omega) hch)
    (by
      intro ch hch
      by_cases hS0 : S = 0
      · simp [F, hS0] at hch
      · simp only [F, ite_eq_right hS0, padZeros_toString_toList, List.mem_append,
          List.mem_replicate] at hch
        rcases hch with ⟨_, rfl⟩ | hch
        · decide
        · exact Nat.isDigit_of_mem_toDigits (by omega) (by omega) hch)
    (by
      by_cases hS0 : S = 0
      · simp [F, hS0]
      · simp only [F, ite_eq_right hS0, String.length_toList]
        exact padZeros_toString_length S _ (by omega) hmod)
    (by rw [hsum]; exact hc)
  rw [h, hsum]
  by_cases hneg : c < 0 <;> simp [hneg, a] <;> omega

/-- 正準の表記の長さは、最大で `P + 3` バイトである（11.1節）。 -/
theorem render_length (P S : Nat) (c : Int) (hP : 1 ≤ P) (hS : S ≤ P) (hc : InRange P c) :
    (render S c).length ≤ P + 3 := by
  have hsign : (if c < 0 then "-" else "").length ≤ 1 := by split <;> decide
  have hint : (toString (c.natAbs / 10 ^ S)).length ≤ max (P - S) 1 := by
    rw [Nat.toString_eq_repr, Nat.length_repr_le_iff (by omega)]
    refine Nat.div_lt_of_lt_mul (Nat.lt_of_lt_of_le hc ?_)
    rw [← Nat.pow_add]
    exact Nat.pow_le_pow_right (by omega) (by omega)
  by_cases hS0 : S = 0
  · simp only [render, ite_eq_left hS0, String.length_append]
    omega
  · have hfrac := padZeros_toString_length S (c.natAbs % 10 ^ S) (by omega)
      (Nat.mod_lt _ (Nat.pow_pos (by omega)))
    have hdot : ".".length = 1 := by decide
    simp only [render, ite_eq_right hS0, String.length_append]
    omega

/-- `parse` が返す値は、必ず型の範囲にある。 -/
theorem parse_inRange (P S : Nat) (s : String) (c : Int) (h : parse P S s = some c) :
    InRange P c := by
  simp only [parse] at h
  repeat' split at h
  all_goals first
    | contradiction
    | (injection h with h; subst h; simpa [InRange] using ‹_ < 10 ^ P›)

/-! ## 定理5：リテラルの型は最小の精度である（3.2節） -/

/-- 10進の桁数。`0` は 1 桁と数える。 -/
def numDigits (n : Nat) : Nat := (Nat.toDigits 10 n).length

/--
型が届かない位置のリテラルの精度。`coeff` は係数の絶対値、`S` は小数点より後ろに書いた桁数。
係数の桁数、`S`、1 のうち、いちばん大きい数である。
-/
def literalPrecision (coeff S : Nat) : Nat := max (max (numDigits coeff) S) 1

-- 3.2節の表
#guard literalPrecision 2 0 = 1      -- `2`      : Decimal[1, 0]
#guard literalPrecision 100 0 = 3    -- `100`    : Decimal[3, 0]
#guard literalPrecision 825 4 = 4    -- `0.0825` : Decimal[4, 4]
#guard literalPrecision 15 1 = 2     -- `1.5`    : Decimal[2, 1]
#guard literalPrecision 150 2 = 3    -- `1.50`   : Decimal[3, 2]
#guard literalPrecision 10 2 = 2     -- `0.10`   : Decimal[2, 2]
#guard literalPrecision 0 2 = 2      -- `0.00`   : Decimal[2, 2]
#guard literalPrecision 10825 4 = 5  -- `1 + 0.0825` : Decimal[5, 4]（3.3節）

/-- 桁数が `P` 以下であることと、精度 `P` の範囲にあることは同じである。 -/
theorem numDigits_le_iff_inRange (n P : Nat) (hP : 1 ≤ P) :
    numDigits n ≤ P ↔ InRange P (n : Int) :=
  Nat.length_toDigits_le_iff (by decide) hP

/-- リテラルの値は、その型で表せる。38 以下かどうかは別に検査する。 -/
theorem literalPrecision_sound (coeff S : Nat) :
    let P := literalPrecision coeff S
    1 ≤ P ∧ S ≤ P ∧ InRange P (coeff : Int) := by
  simp only [literalPrecision]
  exact ⟨by omega, by omega,
    (numDigits_le_iff_inRange _ _ (by omega)).1 (by omega)⟩

/-- その値をスケール `S` で表せる精度のうち、最小である。 -/
theorem literalPrecision_minimal (coeff S P : Nat)
    (hP : 1 ≤ P) (hS : S ≤ P) (hc : InRange P (coeff : Int)) :
    literalPrecision coeff S ≤ P := by
  have := (numDigits_le_iff_inRange coeff P hP).2 hc
  unfold literalPrecision
  omega

/-! ## 定理6：係数は符号付き128ビット整数に入る（2節） -/

theorem pow38_lt_pow127 : (10 : Nat) ^ 38 < 2 ^ 127 := by
  decide

/-- `P ≤ 38` なら、範囲にある係数は符号付き128ビット整数に入る。 -/
theorem inRange_fits_int128 (P : Nat) (c : Int) (hP : P ≤ 38) (hc : InRange P c) :
    -(2 ^ 127 : Int) < c ∧ c < 2 ^ 127 := by
  have := Nat.pow_le_pow_right (show 0 < 10 by decide) hP
  have := pow38_lt_pow127
  unfold InRange at hc; omega

/-- `P1 + P2 ≤ 38` なら、積も符号付き128ビット整数に入る（5.2節）。 -/
theorem mul_fits_int128 (P1 P2 : Nat) (a b : Int) (hP : P1 + P2 ≤ 38)
    (ha : InRange P1 a) (hb : InRange P2 b) :
    -(2 ^ 127 : Int) < a * b ∧ a * b < 2 ^ 127 := by
  exact inRange_fits_int128 _ _ hP (mul_inRange P1 P2 a b ha hb)

/--
`multiply` の実行時は、2つの係数の絶対値を 19 桁ずつの半分に分けて掛け、積を `upper * 10^38 + lower` で持つ。
これは正確な積で、途中の値はどれも符号なし128ビット整数に入る（5.2節、`lib/decimal-runtime/arithmetic/multiply-and-round.h`）。
-/
theorem multiply_halves (a b : Nat) (ha : a < 10 ^ 38) (hb : b < 10 ^ 38) :
    let lowest := (a % 10 ^ 19) * (b % 10 ^ 19)
    let middle := (a / 10 ^ 19) * (b % 10 ^ 19) + (a % 10 ^ 19) * (b / 10 ^ 19) + lowest / 10 ^ 19
    let upper := (a / 10 ^ 19) * (b / 10 ^ 19) + middle / 10 ^ 19
    let lower := middle % 10 ^ 19 * 10 ^ 19 + lowest % 10 ^ 19
    a * b = upper * 10 ^ 38 + lower ∧ lower < 10 ^ 38 ∧ upper < 10 ^ 38 ∧ middle < 2 ^ 128 := by
  intro lowest middle upper lower
  have ha1 : a / 10 ^ 19 < 10 ^ 19 := by omega
  have hb1 : b / 10 ^ 19 < 10 ^ 19 := by omega
  have ha0 : a % 10 ^ 19 < 10 ^ 19 := by omega
  have hb0 : b % 10 ^ 19 < 10 ^ 19 := by omega
  have h10 := Nat.mul_lt_mul'' ha1 hb0
  have h01 := Nat.mul_lt_mul'' ha0 hb1
  have h00 := Nat.mul_lt_mul'' ha0 hb0
  have hab := Nat.mul_lt_mul'' ha hb
  have split : a * b = (a / 10 ^ 19) * (b / 10 ^ 19) * 10 ^ 38
      + ((a / 10 ^ 19) * (b % 10 ^ 19) + (a % 10 ^ 19) * (b / 10 ^ 19)) * 10 ^ 19
      + (a % 10 ^ 19) * (b % 10 ^ 19) := by
    have ea : a = 10 ^ 19 * (a / 10 ^ 19) + a % 10 ^ 19 := (Nat.div_add_mod a (10 ^ 19)).symm
    have eb : b = 10 ^ 19 * (b / 10 ^ 19) + b % 10 ^ 19 := (Nat.div_add_mod b (10 ^ 19)).symm
    generalize a / 10 ^ 19 = a1 at *
    generalize a % 10 ^ 19 = a0 at *
    generalize b / 10 ^ 19 = b1 at *
    generalize b % 10 ^ 19 = b0 at *
    subst ea eb
    have p11 : 10 ^ 19 * a1 * (10 ^ 19 * b1) = a1 * b1 * 10 ^ 38 := by
      rw [Nat.mul_mul_mul_comm, Nat.mul_comm]
    have p10 : 10 ^ 19 * a1 * b0 = a1 * b0 * 10 ^ 19 := by
      rw [Nat.mul_assoc, Nat.mul_comm]
    have p01 : a0 * (10 ^ 19 * b1) = a0 * b1 * 10 ^ 19 := by
      rw [Nat.mul_left_comm, Nat.mul_comm]
    rw [Nat.add_mul, Nat.mul_add, Nat.mul_add, p11, p10, p01, Nat.add_mul]
    omega
  simp only [lowest, middle, upper, lower]
  generalize (a / 10 ^ 19) * (b / 10 ^ 19) = x at *
  generalize (a / 10 ^ 19) * (b % 10 ^ 19) = y at *
  generalize (a % 10 ^ 19) * (b / 10 ^ 19) = z at *
  generalize (a % 10 ^ 19) * (b % 10 ^ 19) = w at *
  generalize a * b = p at *
  omega

set_option exponentiation.threshold 1100 in
/-- `approximate` は失敗しない。値の絶対値は 10^38 未満で、`Float64` の範囲に収まる（9.4節）。 -/
theorem pow38_lt_float64_max : (10 : Nat) ^ 38 < (2 ^ 53 - 1) * 2 ^ 971 := by
  exact Nat.lt_of_lt_of_le pow38_lt_pow127 (by decide)

end Zustral.Decimal