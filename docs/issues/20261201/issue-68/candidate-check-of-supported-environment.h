/* Candidate for the first lines of the generated C (issue #68). Throwaway.
   It stands before every #include, so that it is the first error an unsupported compiler prints.
   __GNUC__: gcc, and clang except on its MSVC-compatible targets.
   __SIZEOF_INT128__: the target has __int128.
   __GNUC__ < 5: gcc before 5 has no __builtin_add_overflow. clang always says __GNUC__ is 4. */
#if !defined(__GNUC__) || !defined(__SIZEOF_INT128__) || (__GNUC__ < 5 && !defined(__clang__))
#error "Zustral supports gcc 5 or later, and clang except on its MSVC-compatible targets, and only targets that have __int128. This C compiler or target is not supported."
#endif
