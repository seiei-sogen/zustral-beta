/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
/* The environments that the generated C supports: docs/decimal.md, section 2.
   This file stands before every #include, so that its error is the first one.
   __GNUC__: gcc, and clang except on its MSVC-compatible targets.
   __GNUC__ < 5: gcc before 5 has no __builtin_add_overflow. clang always says that it is gcc 4. */
#if !defined(__GNUC__) || !defined(__SIZEOF_INT128__) || (__GNUC__ < 5 && !defined(__clang__))
#error "Zustral supports gcc 5 or later, and clang except on its MSVC-compatible targets, and only targets that have __int128. This C compiler or target is not supported."
#endif
