"""Writes the Equality and Order modules of the standard library, and their tests, into DIR (issue #44; compareReturnsEqual is the name of issue #232).
usage: python3 generate-equality-and-order-instances-of-builtin-types.py standard [tests-only]
It replaces the six files whole: move a hand edit of them into this script before running it again."""
import sys, pathlib
root = pathlib.Path(sys.argv[1]); tests_only = len(sys.argv) > 2
LICENSE = """--
-- Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
-- Modified in the Zustral project, a fork of Austral.
-- See LICENSE file for details.
--
-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
"""
INTEGER_TYPES = ["Nat8", "Nat16", "Nat32", "Nat64", "Int8", "Int16", "Int32", "Int64", "Index", "ByteSize"]
FLOATING_POINT_TYPES = ["Float32", "Float64"]
TOTALLY_ORDERED_TYPES = ["Bool"] + INTEGER_TYPES      # the comparison of these is a total order
TYPES_WITH_A_PARTIAL_INSTANCE = TOTALLY_ORDERED_TYPES + FLOATING_POINT_TYPES

def instance_definition(cls, ty, method, rt, body):
    return f"""    instance {cls}({ty}) is
        generic [R: Region, S: Region]
        method {method}(a: &[{ty}, R], b: &[{ty}, S]): {rt} is
            {body}
        end;
    end;
"""

def equality_zui():
    decls = "".join(f"    instance PartialEquality({t});\n" for t in ["Unit"] + TYPES_WITH_A_PARTIAL_INSTANCE)
    decls += "".join(f"    instance Equality({t});\n" for t in ["Unit"] + TOTALLY_ORDERED_TYPES)
    return LICENSE + '''
"""
Type classes for representing partial and total equivalence relations.
"""
module Standard.Equality is
    """
    Represents a partial equivalence relation, that is, a total equivalence
    relation that is non-reflexive.
    """
    typeclass PartialEquality(T: Type) is
        generic [R: Region, S: Region]
        method partialEq(a: &[T, R], b: &[T, S]): Bool;
    end;

    """
    Represents a total equivalence relation.
    """
    typeclass Equality(T: Type) is
        generic [R: Region, S: Region]
        method equal(a: &[T, R], b: &[T, S]): Bool;
    end;

    -- Unit, Bool, the integer types and the floating-point types are partially
    -- equal by `=`. Float32 and Float64 are not `Equality`: a NaN is not equal
    -- to itself. `=` also compares Address, Pointer and function pointers,
    -- which have no instance.
''' + decls + "end module.\n"

def equality_zum():
    out = LICENSE + "module body Standard.Equality is\n"
    out += instance_definition("PartialEquality", "Unit", "partialEq", "Bool", "return true;")
    for t in TYPES_WITH_A_PARTIAL_INSTANCE: out += instance_definition("PartialEquality", t, "partialEq", "Bool", "return !a = !b;")
    out += instance_definition("Equality", "Unit", "equal", "Bool", "return true;")
    for t in TOTALLY_ORDERED_TYPES: out += instance_definition("Equality", t, "equal", "Bool", "return !a = !b;")
    return out + "end module body.\n"

def order_zui():
    decls = "".join(f"    instance PartialOrder({t});\n" for t in TYPES_WITH_A_PARTIAL_INSTANCE)
    decls += "".join(f"    instance TotalOrder({t});\n" for t in TOTALLY_ORDERED_TYPES)
    return LICENSE + '''
"""
Type classes for representing partial and total ordering relations.
"""
module Standard.Order is
    """
    Represents the result of comparing the order of two values.
    """
    union Ordering: Free is
        case LessThan;
        case Equal;
        case GreaterThan;
    end;

    """
    Represents the result of comparing two values for (partial) order.
    """
    union PartialOrdering: Free is
        case Comparable is
            order: Ordering;
        case Incomparable;
    end;

    """
    Represents a partial order.
    """
    typeclass PartialOrder(T: Type) is
        generic [R: Region, S: Region]
        method partialCompare(a: &[T, R], b: &[T, S]): PartialOrdering;
    end;

    """
    Represents a total order.
    """
    typeclass TotalOrder(T: Type) is
        generic [R: Region, S: Region]
        method compare(a: &[T, R], b: &[T, S]): Ordering;
    end;

    """
    Whether `compare` returns `Equal` for the two values. It needs only a
    `TotalOrder` instance: the method `equal` of `Standard.Equality` needs an
    `Equality` instance.
    """
    generic [T: Type(TotalOrder), R: Region, S: Region]
    function compareReturnsEqual(a: &[T, R], b: &[T, S]): Bool;

    -- Bool, the integer types and the floating-point types are partially
    -- ordered by `<`. For Bool, false is less than true. Float32 and Float64
    -- are not `TotalOrder`: a NaN is incomparable with every value, itself
    -- included. `<` also compares Unit, Address, Pointer and function
    -- pointers, which have no instance.
''' + decls + "end module.\n"

def order_zum():
    out = LICENSE + '''module body Standard.Order is
    generic [T: Type(TotalOrder), R: Region, S: Region]
    function compareReturnsEqual(a: &[T, R], b: &[T, S]): Bool is
        case compare(a, b) of
             when Equal do
                  return true;
             when LessThan do
                  return false;
             when GreaterThan do
                  return false;
        end case;
    end;

    -- The ordering of a left value against a right value of a totally ordered
    -- type, from what `<` and `=` say of them.
    function orderingFromLessAndEqual(leftIsLess: Bool, leftIsEqual: Bool): Ordering is
        if leftIsLess then
            return LessThan();
        end if;
        if leftIsEqual then
            return Equal();
        end if;
        return GreaterThan();
    end;

    -- The same for a floating-point type, where a NaN is neither less than,
    -- equal to, nor greater than any value.
    function partialOrderingFromLessEqualAndGreater(leftIsLess: Bool, leftIsEqual: Bool, leftIsGreater: Bool): PartialOrdering is
        if leftIsLess or leftIsEqual then
            return Comparable(order => orderingFromLessAndEqual(leftIsLess, leftIsEqual));
        end if;
        if leftIsGreater then
            return Comparable(order => GreaterThan());
        end if;
        return Incomparable();
    end;

'''
    for t in TOTALLY_ORDERED_TYPES: out += instance_definition("PartialOrder", t, "partialCompare", "PartialOrdering", "return Comparable(order => compare(a, b));")
    for t in FLOATING_POINT_TYPES: out += instance_definition("PartialOrder", t, "partialCompare", "PartialOrdering", "return partialOrderingFromLessEqualAndGreater(!a < !b, !a = !b, !a > !b);")
    for t in TOTALLY_ORDERED_TYPES: out += instance_definition("TotalOrder", t, "compare", "Ordering", "return orderingFromLessAndEqual(!a < !b, !a = !b);")
    return out + "end module body.\n"

def small_or_large_literal_of_type(t, n): return {"Bool": ["false", "true"][n - 1]}.get(t, f"{n}.5" if t in FLOATING_POINT_TYPES else str(n))

def per_type_test(t, asserts, nan):
    name = t[0].lower() + t[1:] + "Test"
    body = f"""    function {name}(): Unit is
        testHeading("{t}");
        let small: {t} := {small_or_large_literal_of_type(t, 1)};
        let large: {t} := {small_or_large_literal_of_type(t, 2)};
""" + "".join(f"        {a}(&small, &large);\n" for a in asserts)
    if t in FLOATING_POINT_TYPES:
        body += f"""        let huge: {t} := {'1.0e38' if t == 'Float32' else '1.0e308'};
        let infinity: {t} := huge * 10.0;
        let nan: {t} := infinity - infinity;
        {nan}(&nan);
"""
    return name, body + "        return nil;\n    end;\n\n"

def equality_test():
    out = LICENSE + '''import Standard.Equality (
    PartialEquality,
    Equality,
    partialEq,
    equal
);
import Standard.Test.Unit (
    suiteHeading,
    testHeading,
    assertTrue,
    assertFalse
);

module body Standard.Test.Equality is
    function unitTest(): Unit is
        testHeading("Unit");
        let u: Unit := nil;
        assertTrue(partialEq(&u, &u), "nil is partially equivalent to itself.");
        assertTrue(equal(&u, &u), "nil is equal to itself.");
        return nil;
    end;

    generic [T: Type(PartialEquality), R: Region, S: Region]
    function assertPartialEqualityOfTwoDifferentValues(small: &[T, R], large: &[T, S]): Unit is
        assertTrue(partialEq(small, small), "a value is partially equivalent to itself.");
        assertFalse(partialEq(small, large), "a value is not partially equivalent to a different one.");
        return nil;
    end;

    generic [T: Type(Equality), R: Region, S: Region]
    function assertEqualityOfTwoDifferentValues(small: &[T, R], large: &[T, S]): Unit is
        assertTrue(equal(small, small), "a value is equal to itself.");
        assertFalse(equal(small, large), "a value is not equal to a different one.");
        return nil;
    end;

    generic [T: Type(PartialEquality), R: Region]
    function assertNanIsNotPartiallyEquivalentToItself(nan: &[T, R]): Unit is
        assertFalse(partialEq(nan, nan), "a NaN is not partially equivalent to itself.");
        return nil;
    end;

'''
    names = ["unitTest"]
    for t in TYPES_WITH_A_PARTIAL_INSTANCE:
        asserts = ["assertPartialEqualityOfTwoDifferentValues"] + (["assertEqualityOfTwoDifferentValues"] if t in TOTALLY_ORDERED_TYPES else [])
        n, b = per_type_test(t, asserts, "assertNanIsNotPartiallyEquivalentToItself"); names.append(n); out += b
    out += '    function equalityTestSuite(): Unit is\n        suiteHeading("Standard.Equality");\n' + "".join(f"        {n}();\n" for n in names) + "        return nil;\n    end;\nend module body.\n"
    return out

def order_test():
    out = LICENSE + '''import Standard.Order (
    Ordering,
    LessThan,
    Equal,
    GreaterThan,
    PartialOrdering,
    Comparable,
    Incomparable,
    PartialOrder,
    TotalOrder,
    partialCompare,
    compare,
    compareReturnsEqual
);
import Standard.Equality (
    Equality,
    equal
);
import Standard.Test.Unit (
    suiteHeading,
    testHeading,
    assertTrue,
    assertFalse
);

module body Standard.Test.Order is
    -- 1 for LessThan, 2 for Equal, 3 for GreaterThan: a number `=` compares.
    function numberOfOrdering(ordering: Ordering): Nat8 is
        case ordering of
            when LessThan do
                return 1;
            when Equal do
                return 2;
            when GreaterThan do
                return 3;
        end case;
    end;

    -- The number of the ordering, and 0 for Incomparable.
    function numberOfPartialOrdering(ordering: PartialOrdering): Nat8 is
        case ordering of
            when Comparable(order: Ordering) do
                return numberOfOrdering(order);
            when Incomparable do
                return 0;
        end case;
    end;

    generic [T: Type(TotalOrder), R: Region, S: Region]
    function assertTotalOrderOfSmallAndLargeValue(small: &[T, R], large: &[T, S]): Unit is
        assertTrue(numberOfOrdering(compare(small, large)) = 1, "the small value is less than the large one.");
        assertTrue(numberOfOrdering(compare(small, small)) = 2, "a value is equal to itself.");
        assertTrue(numberOfOrdering(compare(large, small)) = 3, "the large value is greater than the small one.");
        assertTrue(compareReturnsEqual(small, small), "compareReturnsEqual() says a value is equal to itself.");
        assertFalse(compareReturnsEqual(small, large), "compareReturnsEqual() says the small value is not equal to the large one.");
        assertFalse(compareReturnsEqual(large, small), "compareReturnsEqual() says the large value is not equal to the small one.");
        return nil;
    end;

    -- One module imports both compareReturnsEqual and the method equal of
    -- Standard.Equality, and calls both (issue #232).
    generic [T: Type(TotalOrder, Equality), R: Region, S: Region]
    function assertCompareReturnsEqualAgreesWithEqualityEqual(small: &[T, R], large: &[T, S]): Unit is
        assertTrue(compareReturnsEqual(small, small) = equal(small, small), "compareReturnsEqual() and equal() agree on a value and itself.");
        assertTrue(compareReturnsEqual(small, large) = equal(small, large), "compareReturnsEqual() and equal() agree on two different values.");
        return nil;
    end;

    generic [T: Type(PartialOrder), R: Region, S: Region]
    function assertPartialOrderOfSmallAndLargeValue(small: &[T, R], large: &[T, S]): Unit is
        assertTrue(numberOfPartialOrdering(partialCompare(small, large)) = 1, "the small value is partially less than the large one.");
        assertTrue(numberOfPartialOrdering(partialCompare(small, small)) = 2, "a value is partially equal to itself.");
        assertTrue(numberOfPartialOrdering(partialCompare(large, small)) = 3, "the large value is partially greater than the small one.");
        return nil;
    end;

    generic [T: Type(PartialOrder), R: Region]
    function assertNanIsIncomparableWithItself(nan: &[T, R]): Unit is
        assertTrue(numberOfPartialOrdering(partialCompare(nan, nan)) = 0, "a NaN is incomparable with itself.");
        return nil;
    end;

'''
    names = []
    for t in TYPES_WITH_A_PARTIAL_INSTANCE:
        asserts = ["assertPartialOrderOfSmallAndLargeValue"] + (["assertTotalOrderOfSmallAndLargeValue", "assertCompareReturnsEqualAgreesWithEqualityEqual"] if t in TOTALLY_ORDERED_TYPES else [])
        n, b = per_type_test(t, asserts, "assertNanIsIncomparableWithItself"); names.append(n); out += b
    out += '    function orderTestSuite(): Unit is\n        suiteHeading("Standard.Order");\n' + "".join(f"        {n}();\n" for n in names) + "        return nil;\n    end;\nend module body.\n"
    return out

(root / "test/Equality.zum").write_text(equality_test())
(root / "test/Order.zum").write_text(order_test())
if not tests_only:
    (root / "src/Equality.zui").write_text(equality_zui())
    (root / "src/Equality.zum").write_text(equality_zum())
    (root / "src/Order.zui").write_text(order_zui())
    (root / "src/Order.zum").write_text(order_zum())
