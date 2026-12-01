/* Candidate for the first lines of the generated C (issue #68). Throwaway.
   It stands before every #include, so that it is the first error an unsupported compiler prints.
   __GNUC__: gcc, and clang except on its MSVC-compatible targets.
   __SIZEOF_INT128__: the target has __int128. */
#if !defined(__GNUC__) || !defined(__SIZEOF_INT128__)
#error "Zustral supports gcc, and clang except on its MSVC-compatible targets, and only targets that have __int128. This C compiler or target is not supported."
#endif
