*> Results that depend on how many digits the intermediate results keep.
IDENTIFICATION DIVISION.
PROGRAM-ID. INTERMEDIATE.
DATA DIVISION.
WORKING-STORAGE SECTION.
01 R   PIC 9V9(6).
01 BIG PIC 9(36) VALUE 999999999999999999999999999999999999.
01 RB  PIC 9(36).
PROCEDURE DIVISION.
    COMPUTE R = 1 / 3 * 3
    DISPLAY "1 / 3 * 3=" R
    COMPUTE R = 1 * 3 / 3
    DISPLAY "1 * 3 / 3=" R
    COMPUTE R = 2 / 3
    DISPLAY "2 / 3=" R
    COMPUTE R ROUNDED = 2 / 3
    DISPLAY "2 / 3 rounded=" R
    COMPUTE R = 1 / 3 + 1 / 3 + 1 / 3
    DISPLAY "1 / 3 + 1 / 3 + 1 / 3=" R
*> Products of 72 digits. The first line would change if they lost high digits, the second if they lost low ones.
    COMPUTE RB = BIG * BIG / BIG
    DISPLAY "36 nines squared then divided=" RB
    COMPUTE RB = BIG * BIG - (BIG - 1) * (BIG + 1)
    DISPLAY "36 nines squared - (36 nines - 1) * (36 nines + 1)=" RB
*> 2 / 3 keeps 38 decimals, cut and not rounded: 10 to the 37th leaves one 6 after the point, 10 to the 38th none.
    COMPUTE R = 2 / 3 * 1000000000000000000 * 10000000000000000000
        - 6666666666666666666666666666666666666
    DISPLAY "2 / 3 * 10 to the 37th - 37 sixes=" R
    COMPUTE R = 2 / 3 * 10000000000000000000 * 10000000000000000000
        - 66666666666666666666666666666666666666
    DISPLAY "2 / 3 * 10 to the 38th - 38 sixes=" R
    STOP RUN.
