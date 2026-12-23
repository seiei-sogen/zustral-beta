"""The coefficients and types that the operations are compared on: every edge, then random ones."""
import itertools
import random

MAX_PRECISION = 38


def signed_below(limit: int, magnitudes) -> list[int]:
    """Each magnitude below the limit, with both signs."""
    return sorted({sign * m for m in magnitudes if 0 <= m < limit for sign in (1, -1)})


def edge_coefficients(precision: int) -> list[int]:
    """Zero, one, the middle and the greatest coefficient of the precision, and their neighbours."""
    limit = 10**precision
    return signed_below(limit, [0, 1, 2, limit // 10, limit // 2 - 1, limit // 2, limit // 2 + 1, limit - 2, limit - 1])


def edges_around(limit: int) -> list[int]:
    """Magnitudes around zero and around a limit, on both sides of it."""
    return [0, 1, 2, limit - 2, limit - 1, limit, limit + 1]


def edge_types() -> list[tuple[int, int]]:
    """Precision and scale: the least, a middle and the greatest, with scale 0 and scale P."""
    return sorted({(p, s) for p in (1, 2, 19, 37, 38) for s in (0, 1, p // 2, p - 1, p) if s <= p})


def random_type(rng: random.Random) -> tuple[int, int]:
    precision = rng.choice([1, 2, 5, 9, 18, 19, 20, 31, 37, 38, rng.randint(1, 38)])
    return precision, rng.choice([0, precision, rng.randint(0, precision)])


def random_coefficient(rng: random.Random, precision: int) -> int:
    kind = rng.randrange(6)
    if kind == 0:
        magnitude = 10**precision - 1 - rng.randrange(3)
    elif kind == 1:
        magnitude = rng.randrange(1, 10) * 10 ** rng.randrange(precision)
    else:
        magnitude = rng.randrange(10 ** rng.randint(1, precision))
    return rng.choice([1, -1]) * magnitude


def pairs_of_one_type(rng: random.Random, random_cases: int):
    """Two coefficients of Decimal[P, S], and P. The edges reach 10^P from both sides."""
    for precision in range(1, MAX_PRECISION + 1):
        for left, right in itertools.product(edge_coefficients(precision), repeat=2):
            yield left, right, precision
    for _ in range(random_cases):
        precision, _ = random_type(rng)
        yield random_coefficient(rng, precision), random_coefficient(rng, precision), precision


def changes_of_scale(rng: random.Random, random_cases: int):
    """A coefficient, its scale, and the precision and scale it is changed to.

    The edges are the coefficients whose result is next to zero or to the limit of the
    precision, with a part to drop that is nothing, next to a half, a half, or almost one."""
    for scale in (0, 1, 19, 37, 38):
        for precision, new_scale in edge_types():
            if new_scale >= scale:
                limit = 10 ** (precision - (new_scale - scale))
                magnitudes = edges_around(limit)
            else:
                unit = 10 ** (scale - new_scale)
                dropped = [0, 1, unit // 2 - 1, unit // 2, unit // 2 + 1, unit - 1]
                magnitudes = [kept * unit + part for kept in edges_around(10**precision) for part in dropped]
            for coefficient in signed_below(10**MAX_PRECISION, magnitudes):
                yield coefficient, scale, precision, new_scale
    for _ in range(random_cases):
        (from_precision, scale), (precision, new_scale) = random_type(rng), random_type(rng)
        coefficient = random_coefficient(rng, from_precision)
        if rng.randrange(4) == 0 and scale > new_scale:
            half = (2 * rng.randrange(500) + 1) * 5 * 10 ** (scale - new_scale - 1)
            coefficient = rng.choice([1, -1]) * min(half, 10**from_precision - 1)
        yield coefficient, scale, precision, new_scale
