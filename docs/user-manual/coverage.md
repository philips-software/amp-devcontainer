# Code coverage

Code coverage shows which parts of your code are executed by your tests, so you can find the parts that are not tested.
This page is for developers who set up coverage measurement for a C++ project, locally or in continuous integration.
Which tool you should use depends on the compiler that builds your tests, because every combination can report different things.

## Choosing a toolchain

|                            | GCC with gcov and gcovr                                     | Clang with llvm-cov                                           | Clang with gcov data and gcovr |
|----------------------------|-------------------------------------------------------------|---------------------------------------------------------------|--------------------------------|
| Instrumentation            | `--coverage -fcondition-coverage`                           | `-fprofile-instr-generate -fcoverage-mapping -fcoverage-mcdc` | `--coverage`                   |
| Line and function coverage | ✅                                                          | ✅                                                            | ✅                             |
| Branch coverage            | ✅                                                          | ✅                                                            | ✅                             |
| Decision coverage          | ✅ (`gcovr --decisions`)                                    | –                                                             | –                              |
| Condition coverage (MC/DC) | ✅ (condition outcomes)                                     | ✅ (MC/DC)                                                    | ❌                             |
| Region coverage            | –                                                           | ✅                                                            | –                              |
| Needs llvm-cov             | no                                                          | yes                                                           | yes (`llvm-cov gcov`)          |
| Reports                    | gcovr: text, HTML, Cobertura, LCOV, SonarQube generic, JSON | llvm-cov: text, HTML, LCOV, JSON                              | gcovr                          |
| Fail under a threshold     | `gcovr --fail-under-*`                                      | no option in llvm-cov                                         | `gcovr --fail-under-*`         |

All of these run in the container.
Windows executables that you cross-compile with clang-cl can be instrumented, but not run in the container, see [below](#windows-executables-with-clang-cl).

Pick **GCC with gcov and gcovr** when you build with GCC, when you need the reports that CI tools read (Cobertura, SonarQube generic) or when you want a threshold that fails the build.
Pick **Clang with llvm-cov** when you build with Clang and want MC/DC and region coverage.
Don't combine Clang with GCC's gcov, as explained [below](#clang-data-and-gcov).

> [!NOTE]
> GCC has no separate statement coverage metric. Line coverage is the closest one.
> The coverage that this page describes is measured by running the tests, on the host that built them.

## The example

The examples on this page measure a decision with three conditions.

```cpp
int decide(bool a, bool b, bool c)
{
    if ((a && b) || c)
    {
        return 1;
    }

    return 0;
}
```

Executing the function with `decide(true, true, false)` and `decide(false, true, false)` takes both outcomes of the decision, so the decision is covered and every line of the function runs.
It does not show that condition `b` or `c` affects the outcome on its own.
Condition coverage (MC/DC) asks for exactly that, and needs two more input vectors: `decide(true, false, false)` and `decide(false, true, true)`.
Line coverage can not tell the two sets of input apart; condition coverage can.

## GCC with gcov and gcovr

Add the coverage options to the targets that run your tests, with optimizations off, so that the numbers refer to the lines you wrote.

```cmake
target_compile_options(my-tests PRIVATE -g -O0 -fno-inline --coverage -fcondition-coverage)
target_link_options(my-tests PRIVATE --coverage)
```

Build, then run the tests.
Running them writes a `.gcda` file next to every object file; delete the old ones before a new run.

```bash
cmake --build build
ctest --test-dir build
gcovr --root . --exclude '.*/_deps/.*' build
```

Add the options for the metrics and formats that you need to `gcovr`.

```bash
# Decision coverage next to line, function, branch and condition coverage, as JSON
gcovr --root . --decisions --json-summary summary.json build

# Reports for CI tooling and people
gcovr --root . --merge-lines --sonarqube sonarqube.xml --cobertura cobertura.xml --lcov coverage.info --html-details index.html build

# Fail the build when not every condition shows its independent effect
gcovr --root . --fail-under-condition 100 build
```

The JSON summary has `line_`, `function_`, `branch_`, `condition_` and `decision_` totals.
`gcovr --fail-under-condition 100` exits with status 8 when a condition outcome is missing.
`gcov --conditions` prints the same condition outcomes for a single `.gcda` file.

## Clang with llvm-cov

Clang measures coverage with *source-based* instrumentation, which also reports regions and MC/DC.

```cmake
target_compile_options(my-tests PRIVATE -g -O0 -fno-inline -fprofile-instr-generate -fcoverage-mapping -fcoverage-mcdc)
target_link_options(my-tests PRIVATE -fprofile-instr-generate)
```

The tests write a raw profile.
A raw profile is merged with an existing one, so remove the old file first.
`llvm-profdata` merges the raw profiles into the file that `llvm-cov` reads.

```bash
rm -f coverage.profraw
LLVM_PROFILE_FILE=coverage.profraw build/my-tests
llvm-profdata merge -sparse coverage.profraw -o coverage.profdata

# Summary per file, with the branch and MC/DC columns
llvm-cov report build/my-tests -instr-profile=coverage.profdata -show-branch-summary -show-mcdc-summary

# The conditions and the test vectors that are missing for MC/DC
llvm-cov show build/my-tests -instr-profile=coverage.profdata -show-mcdc

# Formats for other tools
llvm-cov export build/my-tests -instr-profile=coverage.profdata -format=lcov
llvm-cov export build/my-tests -instr-profile=coverage.profdata -summary-only
llvm-cov show build/my-tests -instr-profile=coverage.profdata -format=html -output-dir=coverage-html
```

`llvm-cov show -show-mcdc` lists the executed test vectors and, per condition, whether its independent effect is covered.
With the first two input vectors of the example condition `C1` is covered and `C2` and `C3` are not; with all four vectors every condition is.
`llvm-cov` can not write the SonarQube generic or Cobertura formats, and it has no option to fail on a threshold.
For those, check the numbers in the JSON that `llvm-cov export` writes.

## Clang data and gcov

Clang can also write gcov-style data with `--coverage`, but GCC's `gcov` can not read it: it stops with a version mismatch, because the two compilers write different versions of the format.
`gcovr` has to run `llvm-cov gcov` for Clang builds.

```bash
gcovr --root . --gcov-executable "llvm-cov gcov" build
```

That route reports line and branch coverage only: there is no condition coverage, and the branch numbers do not change with the input vectors of the example.
Use the source-based instrumentation when you build with Clang.

## Windows executables with clang-cl

The `clang-cl` driver can instrument the Windows executables that you cross-compile in the container, with the same options behind the `/clang:` prefix.
The gcov-style option `/clang:--coverage` works as well, and writes `.gcno` files, but it has the same limits as for Clang above.

```cmake
target_compile_options(my-tests PRIVATE /Od /clang:-fno-inline /clang:-fprofile-instr-generate /clang:-fcoverage-mapping /clang:-fcoverage-mcdc)
target_link_options(my-tests PRIVATE /clang:-fprofile-instr-generate)
```

The container can build and link such an executable, and the executable carries the coverage mapping that `llvm-cov` needs.
It can not run it, so there is no profile to report: run the tests on a Windows host and copy the profile back to the container to create a report with `llvm-cov`.
The container does not test that step.

## How this is tested

The [integration tests of the C++ flavor](../../test/cpp/integration-tests.bats) build a small project, [test/cpp/workspace/coverage](../../test/cpp/workspace/coverage), with every combination on this page and run it with three sets of input vectors.
They check the line, function, branch, decision, condition and MC/DC numbers of the example, the report formats, and the limits of Clang and clang-cl.
The options on this page are checked against that project by [test/repository/user-manual.bats](../../test/repository/user-manual.bats).
