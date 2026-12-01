/* Candidate for the first lines of the production Decimal runtime (issue #68). Throwaway.
   It stands before every #include, so that it is the first error an unsupported compiler prints. */
#if !defined(__GNUC__) || !defined(__SIZEOF_INT128__)
#error "Zustral supports gcc and clang on targets that have __int128 (every 64-bit target). This C compiler or target is not supported."
#endif
