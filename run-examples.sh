#!/usr/bin/env bash
# Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
# Modified in the Zustral project, a fork of Austral.
# See LICENSE file for details.
#
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

set -euxo pipefail

dune build --root .

function compile() {
    ./zustral compile \
        ./standard/src/Buffer.zui,./standard/src/Buffer.zum \
        ./standard/src/String.zui,./standard/src/String.zum \
        ./standard/src/StringBuilder.zui,./standard/src/StringBuilder.zum \
        ./standard/src/IO/IO.zui,./standard/src/IO/IO.zum \
        ./standard/src/IO/Terminal.zui,./standard/src/IO/Terminal.zum \
        $1/$2.zui,$1/$2.zum \
        --entrypoint=Example.$2:main --output=testbin

    if [ $# -eq 4 ] 
    then
        echo -n -e $4 | ./testbin > actual.txt
    else
        ./testbin > actual.txt
    fi

    echo -n -e "$3" > expected.txt
    diff actual.txt expected.txt
    rm testbin
    rm actual.txt
    rm expected.txt
}

compile examples/ffi FFI "aHello, world!\n"
compile examples/fib Fibonacci ""
compile examples/generic-record GenericRecord ""
compile examples/generic-union GenericUnion ""
compile examples/haversine Haversine ""
compile examples/hello-world HelloWorld "Hello, world!\n"
compile examples/identity Identity ""
compile examples/memory Memory ""
compile examples/named-argument NamedArgument ""
compile examples/record Record ""
compile examples/union Union ""
compile examples/greet Greet "Hello, Santa!\n" "Santa"
compile examples/pay-deposit-interest-with-tax-withheld DepositInterest "2023: 6232.877 -> 6232 - 1266 = 4966\n2024: 6215.847 -> 6215 - 1262 = 4953\n1900: 6232.877 -> 6232 - 1266 = 4966\n2000: 6215.847 -> 6215 - 1262 = 4953\n2023: 126.839 -> 126 - 25 = 101\n2024: 12499999999.999 -> 12499999999 - 2539374999 = 9960625000\n2023: 1.000 -> 0 - 0 = 0\n2023: 1.000 -> 0 - 0 = 0\n"
compile examples/total-transactions-per-account TransactionTotals "0: -192.00\n1: -20.00\n2: 99999.98\ntotal: 99787.98\nmalformed: 6\noverflowed: 1\n" "0,100.50\n1,-20\n0,1.234\n2,99999.99\n2,0.01\n2,-0.01\n3,5\n1.5\n0,\n0,+7.500\n1,.5\n1,1e3\n0,-300\n"
