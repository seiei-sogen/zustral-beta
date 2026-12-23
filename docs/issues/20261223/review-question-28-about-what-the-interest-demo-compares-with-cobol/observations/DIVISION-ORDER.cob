      *> The interest of two accounts, with the division at each place
      *> of the formula. B: balance, D: days, R: annual rate.
      *> The exact values are 6232.87... and 57488.0008...
       IDENTIFICATION DIVISION.
       PROGRAM-ID. DIVORDER.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  BALANCE      PIC 9(11) COMP-3.
       01  DAY-COUNT    PIC 9(3)  COMP-3.
       01  ANNUAL-RATE  PIC V9(5) COMP-3.
       01  INTEREST     PIC 9(11) COMP-3.
       PROCEDURE DIVISION.
           MOVE 10000000 TO BALANCE
           MOVE 182 TO DAY-COUNT
           MOVE 0.00125 TO ANNUAL-RATE
           PERFORM DIVIDE-AT-EACH-PLACE
           MOVE 75478850 TO BALANCE
           MOVE 139 TO DAY-COUNT
           MOVE 0.00200 TO ANNUAL-RATE
           PERFORM DIVIDE-AT-EACH-PLACE
           STOP RUN.
       DIVIDE-AT-EACH-PLACE.
           COMPUTE INTEREST = BALANCE * DAY-COUNT * ANNUAL-RATE / 365
           DISPLAY "B * D * R / 365:   " INTEREST
           COMPUTE INTEREST = BALANCE * ANNUAL-RATE / 365 * DAY-COUNT
           DISPLAY "B * R / 365 * D:   " INTEREST
           COMPUTE INTEREST = BALANCE / 365 * ANNUAL-RATE * DAY-COUNT
           DISPLAY "B / 365 * R * D:   " INTEREST
           COMPUTE INTEREST = BALANCE * DAY-COUNT * (ANNUAL-RATE / 365)
           DISPLAY "B * D * (R / 365): " INTEREST.
