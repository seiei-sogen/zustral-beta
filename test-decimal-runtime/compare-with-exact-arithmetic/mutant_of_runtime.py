"""A copy of the runtime with one fragment replaced by a mistake, which the comparison must detect."""
import pathlib
import shutil
from typing import NamedTuple


class Mutant(NamedTuple):
    name: str
    file: str  # below lib/decimal-runtime/
    fragment: str  # stands exactly once in the file
    mistake: str
    # What detects the mistake: a wrong result, or the sanitizer, which stops the test program.
    detected_by_sanitizer: bool = False


def write_mutant(mutant: Mutant, runtime: pathlib.Path, copy: pathlib.Path) -> None:
    shutil.copytree(runtime, copy)
    source = (copy / mutant.file).read_text()
    if source.count(mutant.fragment) != 1:
        raise ValueError(f"mutant {mutant.name}: the fragment does not stand exactly once in {mutant.file}")
    (copy / mutant.file).write_text(source.replace(mutant.fragment, mutant.mistake))
