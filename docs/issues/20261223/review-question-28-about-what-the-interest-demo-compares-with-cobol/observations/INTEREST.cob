      *> Pays the deposit interest of the accounts on standard input.
      *> One line for each balance of an account: number 9(5), the days
      *> it lasted 9(3), balance 9(11). No ON SIZE ERROR, on purpose.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. INTEREST.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT BALANCES ASSIGN TO "/dev/stdin"
               ORGANIZATION IS LINE SEQUENTIAL.
       DATA DIVISION.
       FILE SECTION.
       FD  BALANCES.
       01  BALANCE-LINE.
           05  ACCOUNT      PIC 9(5).
           05  FILLER       PIC X.
           05  DAY-COUNT    PIC 9(3).
           05  FILLER       PIC X.
           05  BALANCE      PIC 9(11).
       WORKING-STORAGE SECTION.
       01  AT-END-FLAG      PIC 9     VALUE 0.
       01  PAID-ACCOUNT     PIC 9(5).
       01  ANNUAL-RATE      PIC V9(5) COMP-3 VALUE 0.00125.
       01  NATIONAL-RATE    PIC V9(5) COMP-3 VALUE 0.15315.
       01  LOCAL-RATE       PIC V9(5) COMP-3 VALUE 0.05.
       01  PRODUCT          PIC 9(11) COMP-3.
       01  INTEREST-AMOUNT  PIC 9(11) COMP-3.
       01  NATIONAL-TAX     PIC 9(11) COMP-3.
       01  LOCAL-TAX        PIC 9(11) COMP-3.
       01  NET-AMOUNT       PIC 9(11) COMP-3.
       PROCEDURE DIVISION.
           OPEN INPUT BALANCES
           PERFORM READ-BALANCE
           PERFORM PAY-ACCOUNT UNTIL AT-END-FLAG = 1
           CLOSE BALANCES
           STOP RUN.
       READ-BALANCE.
           READ BALANCES AT END MOVE 1 TO AT-END-FLAG END-READ.
       ADD-BALANCE.
           COMPUTE PRODUCT = PRODUCT + BALANCE * DAY-COUNT
           PERFORM READ-BALANCE.
       PAY-ACCOUNT.
           MOVE ACCOUNT TO PAID-ACCOUNT
           MOVE 0 TO PRODUCT
           PERFORM ADD-BALANCE
               UNTIL AT-END-FLAG = 1 OR ACCOUNT NOT = PAID-ACCOUNT
           COMPUTE INTEREST-AMOUNT = PRODUCT * ANNUAL-RATE / 365
           COMPUTE NATIONAL-TAX = INTEREST-AMOUNT * NATIONAL-RATE
           COMPUTE LOCAL-TAX = INTEREST-AMOUNT * LOCAL-RATE
           COMPUTE NET-AMOUNT
               = INTEREST-AMOUNT - NATIONAL-TAX - LOCAL-TAX
           DISPLAY PAID-ACCOUNT " " INTEREST-AMOUNT
               " " NATIONAL-TAX " " LOCAL-TAX " " NET-AMOUNT.
