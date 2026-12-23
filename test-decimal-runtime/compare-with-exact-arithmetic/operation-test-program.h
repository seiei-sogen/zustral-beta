/* The test program of one operation. operations/<operation>.c includes this file first, then the
   file of the runtime that it calls, and defines run_operation.
   stdin: how many times to run the operation, then the arguments of each run.
   stdout: one line per run, the coefficient of the result or the name of the failure. */
#include "check-that-the-c-compiler-and-target-are-supported.h"
#include <stdio.h>
#include <stdlib.h>
#include "decimal-runtime/coefficient/coefficient-type.h"
#include "decimal-runtime/outcome/name-of-failure.h"

/* Reads its arguments, calls the runtime once, and prints one line. */
void run_operation(void);

const char *next_argument(void) {
  static char argument[64];
  if (scanf("%63s", argument) != 1) {
    fputs("the input ends in the middle of an operation\n", stderr);
    exit(2);
  }
  return argument;
}

int next_int(void) {
  return atoi(next_argument());
}

au_decimal_t next_coefficient(void) {
  const char *text = next_argument();
  int negative = *text == '-';
  unsigned __int128 magnitude = 0;
  for (text += negative; *text; text++) magnitude = magnitude * 10 + (unsigned)(*text - '0');
  return negative ? -(au_decimal_t)magnitude : (au_decimal_t)magnitude;
}

void print_coefficient(au_decimal_t coefficient) {
  char digits[40] = {0};
  char *first = digits + sizeof digits - 1;
  unsigned __int128 rest = coefficient < 0 ? -(unsigned __int128)coefficient : (unsigned __int128)coefficient;
  do *--first = (char)('0' + (int)(rest % 10)); while (rest /= 10);
  printf("%s%s\n", coefficient < 0 ? "-" : "", first);
}

void print_outcome(au_decimal_outcome_t outcome, const au_decimal_t *result) {
  if (outcome == AU_DECIMAL_SUCCEEDED) print_coefficient(*result);
  else puts(au_decimal_name_of_failure(outcome));
}

int main(void) {
  for (int runs = next_int(); runs > 0; runs--) run_operation();
  return 0;
}
