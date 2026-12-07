#!/usr/bin/env bats

bats_require_minimum_version 1.6.0

setup_file() {
  install_win_sdk
}

setup() {
  bats_load_library bats-support
  bats_load_library bats-assert
  bats_load_library bats-tool-inventory

  DEVCONTAINER_DIR="${BATS_TEST_DIRNAME}/../../.devcontainer"
  INVENTORY="${DEVCONTAINER_DIR}/cpp/tool-inventory.json"
  APT_REQUIREMENTS=("${DEVCONTAINER_DIR}"/{base,cpp}/apt-requirements*.json)

  pushd ${BATS_TEST_DIRNAME}/workspace
}

teardown() {
  rm -rf build crash-* $(conan config home)/p

  popd
}

## This section contains tests for version correctness and compatibility of the installed tools.
#  Comparing the versions of the installed tools with the expected versions and ensuring
#  that the tools are compatible with each other. E.g. that the host and embedded toolchains
#  are aligned in terms of major and minor versions.

# bats test_tags=Compatibility,Version
@test "apt packages are installed at their pinned versions" {
  assert_apt_packages_at_pinned_versions "${APT_REQUIREMENTS[@]}"
}

# bats test_tags=Sbom
@test "tools listed in the inventory are present in the image" {
  assert_inventory_tools_available "${INVENTORY}"
}

# bats test_tags=Functional
@test "commands listed in the inventory start successfully" {
  assert_inventory_tools_run "${INVENTORY}"
}

# bats test_tags=Compatibility,Version,Clang
@test "clang toolchain versions should be aligned with expected versions" {
  EXPECTED_VERSION=$(get_expected_semver_for clang "${APT_REQUIREMENTS[@]}")

  for TOOL in clang clang++ clang-cl clang-format clang-tidy; do
    INSTALLED_VERSION=$($TOOL --version | to_semver)
    assert_tool_version "${TOOL}" "${INSTALLED_VERSION}" "${EXPECTED_VERSION}"
  done
}

# bats test_tags=Compatibility,Version,GCC
@test "host gcc toolchain versions and alternatives should be aligned with expected versions" {
  EXPECTED_VERSION=$(get_expected_semver_for g++ "${APT_REQUIREMENTS[@]}")

  for TOOL in cc gcc c++ g++ gcov; do
    INSTALLED_VERSION=$($TOOL --version | to_semver)
    assert_tool_version "${TOOL}" "${INSTALLED_VERSION}" "${EXPECTED_VERSION}"
  done
}

# bats test_tags=Version,Tools
@test "pip-installed tool versions should be aligned with expected versions" {
  for TOOL in cmake conan; do
    EXPECTED_VERSION=$(cat ${BATS_TEST_DIRNAME}/../../.devcontainer/cpp/requirements.in | grep ${TOOL} | to_semver)
    INSTALLED_VERSION=$(${TOOL} --version | to_semver)

    assert_tool_version "${TOOL}" "${INSTALLED_VERSION}" "${EXPECTED_VERSION}"
  done
}

@test "C++ configuration and cache directories are writable by the code user" {
  WRITE_TESTS=(
    /home/code/.amp/.write-test
    /home/code/.conan2/.write-test
    /home/code/.cache/.write-test
    /home/code/.cache/ccache/.write-test
    /home/code/.cache/cpm/.write-test
    /home/code/.cache/python/.write-test
    /winsdk/.write-test
  )

  assert_equal "$(id -un)" code
  touch "${WRITE_TESTS[@]}"

  rm -f "${WRITE_TESTS[@]}"
}

@test "valid code input should result in a working executable using the host compiler" {
  # @sbdl test-comp-0001 is test { custom:title is [[[[@-LINE]]]]; requirement is req-comp-0001 }
  cmake --preset gcc
  cmake --build --preset gcc

  run build/gcc/gcc/test-gcc
  assert_success
  assert_output "Hello World!"
}

@test "gdb-multiarch should set a breakpoint and inspect a C++ variable" {
  # @sbdl test-debug-0001 is test { custom:title is [[[[@-LINE]]]]; requirement is req-debug-0001 }
  cmake --preset gcc
  cmake --build --preset gcc-debug

  run gdb-multiarch --batch -ex "break main" -ex run -ex next -ex "print value" -ex continue --args build/gcc/gcc/test-gcc-debug
  assert_success
  assert_output --partial '$1 = 42'
}

@test "valid code input should result in a Windows executable using the clang-cl driver" {
  # @sbdl test-comp-0003 is test { custom:title is [[[[@-LINE]]]]; requirement is req-comp-0003 }
  cmake --preset clang-cl
  cmake --build --preset clang-cl

  assert_windows_executable build/clang-cl/clang-cl/test-clang-cl.exe
}

@test "valid code input should result in a Windows executable using the clang driver" {
  # @sbdl test-comp-0007 is test { custom:title is [[[[@-LINE]]]]; requirement is req-comp-0003 }
  cmake --preset clang-windows
  cmake --build --preset clang-windows

  assert_windows_executable build/clang-windows/clang-windows/test-clang-windows.exe
}

@test "compilation database should be generated on CMake configure" {
  cmake --preset gcc
  assert [ -e build/gcc/compile_commands.json ]
}

@test "invalid code input should result in failing build" {
  # @sbdl test-comp-0004 is test { custom:title is [[[[@-LINE]]]]; requirement is req-comp-0001 }
  cmake --preset gcc
  run ! cmake --build --preset gcc-fail
}

@test "using ccache as a compiler launcher should result in cached build using gcc compiler" {
  # @sbdl test-comp-0005 is test { custom:title is [[[[@-LINE]]]]; requirement is req-comp-0004 }
  configure_and_build_with_ccache gcc
}

@test "using ccache as a compiler launcher should result in cached build using clang-cl compiler" {
  # @sbdl test-comp-0006 is test { custom:title is [[[[@-LINE]]]]; requirement is req-comp-0004 }
  configure_and_build_with_ccache clang-cl
}

@test "running clang-tidy as part of the build should result in warning diagnostics" {
  # @sbdl test-sda-0001 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0002 }
  cmake --preset clang

  run cmake --build --preset clang-tidy
  assert_success
  assert_output --partial "warning: use a trailing return type for this function"
}

@test "running include-what-you-use as part of the build should result in warning diagnostics" {
  # @sbdl test-sda-0002 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0002 }
  cmake --preset clang

  run cmake --build --preset clang-iwyu
  assert_success
  assert_output --partial "Warning: include-what-you-use reported diagnostics:"
}

@test "running clang-format should result in re-formatted code" {
  # @sbdl test-sda-0003 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0001 }
  run clang-format clang-tools/unformatted.cpp
  assert_success
  assert_output "int main() { return 0; }"
}

@test "coverage information should be generated when running a testsuite" {
  # @sbdl test-sda-0004 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  cmake --preset coverage
  cmake --build --preset coverage

  run ctest --preset coverage
  assert_success
  assert_output --partial "100% tests passed out of 1"

  run gcovr --exclude=.*/_deps/.*
  assert_success
  assert_output --partial "GCC Code Coverage Report"
}

@test "line and function coverage should be reported using gcov and gcovr without llvm-cov" {
  # @sbdl test-sda-0012 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  stub_llvm_cov
  build_and_run_coverage_target gcc partial

  summarize_coverage gcc gcov
  assert_equal "$(coverage_metric line_covered)/$(coverage_metric line_total)" "4/6"
  assert_equal "$(coverage_metric function_covered)/$(coverage_metric function_total)" "1/2"
  refute [ -e "${BATS_TEST_TMPDIR}/llvm-cov-called" ]
}

@test "branch coverage should be reported using gcov and gcovr without llvm-cov" {
  # @sbdl test-sda-0013 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  stub_llvm_cov
  build_and_run_coverage_target gcc full

  summarize_coverage gcc gcov
  assert_equal "$(coverage_metric branch_covered)/$(coverage_metric branch_total)" "6/6"
  refute [ -e "${BATS_TEST_TMPDIR}/llvm-cov-called" ]
}

@test "decision coverage should be reported for the outcomes of a decision that were taken" {
  # @sbdl test-sda-0014 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_coverage_target gcc single
  summarize_coverage gcc gcov
  assert_equal "$(coverage_metric decision_covered)/$(coverage_metric decision_total)" "1/2"

  build_and_run_coverage_target gcc partial
  summarize_coverage gcc gcov
  assert_equal "$(coverage_metric decision_covered)/$(coverage_metric decision_total)" "2/2"
}

@test "condition coverage should reveal conditions that do not show their independent effect" {
  # @sbdl test-sda-0015 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_coverage_target gcc partial

  summarize_coverage gcc gcov
  assert_equal "$(coverage_metric condition_covered)/$(coverage_metric condition_total)" "4/6"
  assert_equal "$(coverage_metric branch_covered)/$(coverage_metric branch_total)" "4/6"

  run gcov_conditions_report gcc
  assert_success
  assert_output --partial "Condition outcomes covered:66.67% of 6"

  run gcovr --root . --filter "${COVERAGE_SOURCE_FILTER}" --fail-under-condition 100 build/gcc
  assert_failure 8
}

@test "condition coverage should be complete when every condition shows its independent effect" {
  # @sbdl test-sda-0016 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_coverage_target gcc full

  summarize_coverage gcc gcov
  assert_equal "$(coverage_metric condition_covered)/$(coverage_metric condition_total)" "6/6"
  # Line coverage cannot tell the difference between the input vectors, condition coverage can
  assert_equal "$(coverage_metric line_covered)/$(coverage_metric line_total)" "4/6"

  run gcov_conditions_report gcc
  assert_success
  assert_output --partial "Condition outcomes covered:100.00% of 6"

  run gcovr --root . --filter "${COVERAGE_SOURCE_FILTER}" --fail-under-condition 100 build/gcc
  assert_success
}

@test "coverage reports should be generated in the formats used by CI tooling" {
  # @sbdl test-sda-0017 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_coverage_target gcc partial

  REPORT_DIR="${BATS_TEST_TMPDIR}/report"
  mkdir -p "${REPORT_DIR}"
  run gcovr --root . --filter "${COVERAGE_SOURCE_FILTER}" --merge-lines --decisions \
    --sonarqube "${REPORT_DIR}/sonarqube.xml" --cobertura "${REPORT_DIR}/cobertura.xml" \
    --lcov "${REPORT_DIR}/coverage.info" --html-details "${REPORT_DIR}/index.html" build/gcc
  assert_success

  # The SonarQube generic format carries the line and the branch data
  run cat "${REPORT_DIR}/sonarqube.xml"
  assert_success
  assert_output --partial '<file path="coverage/decision.cpp">'
  assert_output --partial 'covered="false"'
  assert_output --partial 'branchesToCover="6" coveredBranches="4"'

  run cat "${REPORT_DIR}/cobertura.xml"
  assert_success
  assert_output --partial 'lines-covered="4" lines-valid="6"'

  run cat "${REPORT_DIR}/coverage.info"
  assert_success
  assert_output --regexp "SF:.*/coverage/decision.cpp"
  assert_output --partial "end_of_record"

  assert [ -s "${REPORT_DIR}/index.html" ]
}

@test "gcov should not be able to process coverage data that is generated by clang" {
  # @sbdl test-sda-0018 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_coverage_target clang full

  run gcovr --root . --filter "${COVERAGE_SOURCE_FILTER}" --gcov-executable gcov build/clang
  assert_failure
  assert_output --partial "GCOV returncode was"
}

@test "llvm-cov gcov should report line and branch coverage but no condition coverage for clang" {
  # @sbdl test-sda-0019 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_coverage_target clang full

  summarize_coverage clang "llvm-cov gcov"
  assert_equal "$(coverage_metric line_covered)/$(coverage_metric line_total)" "5/7"
  assert_equal "$(coverage_metric branch_covered)/$(coverage_metric branch_total)" "3/4"
  run jq -e 'has("condition_total") | not' "${COVERAGE_SUMMARY}"
  assert_success
}

@test "gcov instrumentation should result in a Windows executable using the clang-cl driver" {
  # @sbdl test-sda-0020 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  cmake --preset clang-cl
  cmake --build --preset clang-cl-coverage-modalities

  # The cross-compiled executable cannot be executed on the container host, so no coverage data is collected
  assert_windows_executable build/clang-cl/coverage/test-coverage-modalities.exe

  OBJECT_DIR=build/clang-cl/coverage/CMakeFiles/test-coverage-modalities.dir
  for SOURCE in decision main; do
    assert [ -s "${OBJECT_DIR}/${SOURCE}.cpp.gcno" ]
    run llvm-nm "${OBJECT_DIR}/${SOURCE}.cpp.obj"
    assert_success
    assert_output --partial "__llvm_gcov_writeout"
  done
}

@test "line, function and region coverage should be reported using llvm-cov" {
  # @sbdl test-sda-0021 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_llvm_cov_target clang partial

  summarize_llvm_cov
  assert_equal "$(llvm_cov_metric functions covered)/$(llvm_cov_metric functions count)" "1/2"
  assert [ "$(llvm_cov_metric lines covered)" -gt 0 ]
  assert [ "$(llvm_cov_metric lines covered)" -lt "$(llvm_cov_metric lines count)" ]
  assert [ "$(llvm_cov_metric regions covered)" -lt "$(llvm_cov_metric regions count)" ]
}

@test "branch coverage should be reported using llvm-cov for the outcomes of a decision that were taken" {
  # @sbdl test-sda-0022 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  for MODE_AND_BRANCHES in single:2 partial:4 full:6; do
    build_and_run_llvm_cov_target clang "${MODE_AND_BRANCHES%%:*}"

    summarize_llvm_cov
    assert_equal "$(llvm_cov_metric branches covered)/$(llvm_cov_metric branches count)" "${MODE_AND_BRANCHES##*:}/6"
  done
}

@test "MC/DC coverage should reveal conditions that do not show their independent effect using llvm-cov" {
  # @sbdl test-sda-0023 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_llvm_cov_target clang partial

  summarize_llvm_cov
  assert_equal "$(llvm_cov_metric mcdc covered)/$(llvm_cov_metric mcdc count)" "1/3"

  run llvm-cov show "${LLVM_COV_BINARY}" -instr-profile="${LLVM_COV_PROFDATA}" -show-mcdc "${COVERAGE_SOURCE_FILTER}"
  assert_success
  assert_output --partial "Number of Conditions: 3"
  assert_output --partial "C2-Pair: not covered"
  assert_output --partial "MC/DC Coverage for Decision: 33.33%"
}

@test "MC/DC coverage should be complete when every condition shows its independent effect using llvm-cov" {
  # @sbdl test-sda-0024 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_llvm_cov_target clang full

  summarize_llvm_cov
  assert_equal "$(llvm_cov_metric mcdc covered)/$(llvm_cov_metric mcdc count)" "3/3"

  run llvm-cov show "${LLVM_COV_BINARY}" -instr-profile="${LLVM_COV_PROFDATA}" -show-mcdc "${COVERAGE_SOURCE_FILTER}"
  assert_success
  assert_output --partial "MC/DC Coverage for Decision: 100.00%"

  run llvm-cov report "${LLVM_COV_BINARY}" -instr-profile="${LLVM_COV_PROFDATA}" -show-mcdc-summary "${COVERAGE_SOURCE_FILTER}"
  assert_success
  assert_output --partial "decision.cpp"
}

@test "llvm-cov reports should be generated in the LCOV, JSON and HTML formats" {
  # @sbdl test-sda-0025 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  build_and_run_llvm_cov_target clang partial

  run llvm-cov export "${LLVM_COV_BINARY}" -instr-profile="${LLVM_COV_PROFDATA}" -format=lcov "${COVERAGE_SOURCE_FILTER}"
  assert_success
  assert_output --regexp "SF:.*/coverage/decision.cpp"
  assert_output --partial "BRDA:"
  assert_output --partial "end_of_record"

  summarize_llvm_cov
  run jq -e '.data[0].totals | [has("lines", "branches", "mcdc")] | all' "${COVERAGE_SUMMARY}"
  assert_success

  run llvm-cov show "${LLVM_COV_BINARY}" -instr-profile="${LLVM_COV_PROFDATA}" -format=html -output-dir="${BATS_TEST_TMPDIR}/html" "${COVERAGE_SOURCE_FILTER}"
  assert_success
  assert [ -s "${BATS_TEST_TMPDIR}/html/index.html" ]
}

@test "source-based coverage instrumentation should result in a Windows executable using the clang-cl driver" {
  # @sbdl test-sda-0026 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0003 }
  cmake --preset clang-cl
  cmake --build --preset clang-cl-llvm-cov-modalities

  # The cross-compiled executable cannot be executed on the container host, so no profile is collected
  assert_windows_executable build/clang-cl/coverage/test-coverage-modalities-llvm.exe

  run llvm-objdump --section-headers build/clang-cl/coverage/test-coverage-modalities-llvm.exe
  assert_success
  assert_output --partial ".lcovmap"
  assert_output --partial ".lcovfun"
  assert_output --partial ".lprfc"
}

@test "a mutation score should be calculated when mutation testing a testsuite" {
  skip "Mull does not yet support Clang 23 on Ubuntu"
  # @sbdl test-sda-0005 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0004 }
  cmake --preset mutation
  cmake --build --preset mutation

  run ctest --preset mutation
  assert_output --partial "[info] Mutation score:"
}

@test "crashes should be detected when fuzzing an executable" {
  # @sbdl test-sda-0006 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0005 }
  cmake --preset clang
  cmake --build --preset clang-fuzzing

  run build/clang/fuzzing/test-fuzzing
  assert_failure
  assert_output --partial "SUMMARY: libFuzzer: deadly signal"
}

@test "clangd should be able to analyze source files" {
  # @sbdl test-sda-0007 is test { custom:title is [[[[@-LINE]]]]; requirement is req-sda-0002 }
  run clangd --check=gcc/main.cpp
  assert_success
  assert_output --partial "All checks completed, 0 errors"
}

@test "clangd should start with a specified compile commands path" {
  run timeout 1s clangd --compile-commands-dir=/home/code/.amp
  refute_output --partial "Path specified by --compile-commands-dir does not exist. The argument will be ignored."
}

@test "using lld as an alternative linker should result in working host executable" {
  EXPECTED_VERSION=$(get_expected_semver_for lld "${APT_REQUIREMENTS[@]}")
  cmake --preset gcc
  cmake --build --preset gcc-lld

  run readelf --string-dump .comment build/gcc/gcc/test-gcc-lld
  assert_output --partial "LLD ${EXPECTED_VERSION}"

  run build/gcc/gcc/test-gcc-lld
  assert_success
  assert_output "Hello World!"
}

@test "sanitizers should detect undefined or suspicious behavior in code compiled with gcc" {
  build_and_run_with_sanitizers gcc
}

@test "sanitizers should detect undefined or suspicious behavior in code compiled with clang" {
  build_and_run_with_sanitizers clang
}

@test "sanitizers should build and link with the clang-cl driver targeting Windows" {
  cmake --preset clang-cl
  cmake --build --preset clang-cl-sanitizers

  assert_windows_sanitizer_executables clang-cl
}

@test "fuzzing should build and link with the clang-cl driver targeting Windows" {
  cmake --preset clang-cl
  cmake --build --preset clang-cl-fuzzing

  assert_windows_fuzzing_executable clang-cl
}

@test "sanitizers should build and link with the clang driver targeting Windows" {
  cmake --preset clang-windows
  cmake --build --preset clang-windows-sanitizers

  assert_windows_sanitizer_executables clang-windows
}

@test "fuzzing should build and link with the clang driver targeting Windows" {
  cmake --preset clang-windows
  cmake --build --preset clang-windows-fuzzing

  assert_windows_fuzzing_executable clang-windows
}

@test "using Conan as package manager should resolve external dependencies" {
  pushd package-managers/conan

  conan install . --output-folder=../../build --build=missing

  cmake --preset conan-release
  cmake --build --preset conan-release

  popd
}

@test "using CPM as package manager should resolve external dependencies" {
  cmake --preset cpm
  cmake --build --preset cpm
}

function configure_and_build_with_ccache() {
  local PRESET=${1:?}

  ccache --clear --zero-stats
  cmake --preset ${PRESET} -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache
  cmake --build --preset ${PRESET}

  run ccache -s
  assert_output --partial "Hits:               0"
  assert_output --partial "Misses:             1"

  rm -rf build
  ccache --zero-stats
  cmake --preset ${PRESET} -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache
  cmake --build --preset ${PRESET}

  run ccache -s
  assert_output --partial "Hits:               1"
  assert_output --partial "Misses:             0"
}

function build_and_run_with_sanitizers() {
  local PRESET=${1:?}

  cmake --preset ${PRESET}
  cmake --build --preset ${PRESET}-sanitizers

  run build/${PRESET}/sanitizers/test-asan
  assert_failure
  assert_output --partial "AddressSanitizer: stack-buffer-overflow"

  run build/${PRESET}/sanitizers/test-ubsan
  assert_failure
  assert_output --partial "runtime error: load of null pointer"

  run build/${PRESET}/sanitizers/test-threadsan
  assert_failure
  assert_output --partial "ThreadSanitizer: data race"
}

# The cross-compiled binaries cannot be executed on the container host, so assert on their contents.
function assert_windows_executable() {
  local BINARY=${1:?}

  assert [ -e ${BINARY} ]

  run llvm-readobj --file-headers ${BINARY}
  assert_success
  assert_output --partial "Format: COFF-x86-64"
  assert_output --partial "Machine: IMAGE_FILE_MACHINE_AMD64"
  assert_output --partial "Subsystem: IMAGE_SUBSYSTEM_WINDOWS_CUI"
}

# The coverage target is built with a gcov-style instrumentation. The coverage data is collected by
# running the executable with a mode that selects the input vectors: single, partial or full.
COVERAGE_SOURCE_FILTER="coverage/decision.cpp"

function build_and_run_coverage_target() {
  local PRESET=${1:?}
  local MODE=${2:?}

  cmake --preset ${PRESET}
  cmake --build --preset ${PRESET}-coverage-modalities

  find build/${PRESET} -name "*.gcda" -delete
  run build/${PRESET}/coverage/test-coverage-modalities ${MODE}
  assert_success
}

function summarize_coverage() {
  local PRESET=${1:?}
  local GCOV_EXECUTABLE=${2:?}

  COVERAGE_SUMMARY="${BATS_TEST_TMPDIR}/summary.json"
  run gcovr --root . --filter "${COVERAGE_SOURCE_FILTER}" --gcov-executable "${GCOV_EXECUTABLE}" --decisions \
    --json-summary "${COVERAGE_SUMMARY}" build/${PRESET}
  assert_success
}

function coverage_metric() {
  jq -er ".${1:?}" "${COVERAGE_SUMMARY}"
}

# gcov writes its report next to the current directory, so run it from a temporary one.
function gcov_conditions_report() {
  local PRESET=${1:?}

  cd "${BATS_TEST_TMPDIR}"
  gcov --conditions "${BATS_TEST_DIRNAME}/workspace/build/${PRESET}/coverage/CMakeFiles/test-coverage-modalities.dir/decision.cpp.gcda"
  cd - > /dev/null
}

# Fails the test when llvm-cov is used, by replacing it with a stub that leaves a marker.
function stub_llvm_cov() {
  local STUB_DIR="${BATS_TEST_TMPDIR}/stubs"

  mkdir -p "${STUB_DIR}"
  printf '#!/bin/sh\ntouch "%s/llvm-cov-called"\nexit 99\n' "${BATS_TEST_TMPDIR}" > "${STUB_DIR}/llvm-cov"
  chmod +x "${STUB_DIR}/llvm-cov"
  export PATH="${STUB_DIR}:${PATH}"
}

# Source-based coverage: the executable writes a raw profile, which llvm-profdata merges for llvm-cov.
function build_and_run_llvm_cov_target() {
  local PRESET=${1:?}
  local MODE=${2:?}

  cmake --preset ${PRESET}
  cmake --build --preset ${PRESET}-llvm-cov-modalities

  LLVM_COV_BINARY=build/${PRESET}/coverage/test-coverage-modalities-llvm
  LLVM_COV_PROFDATA="${BATS_TEST_TMPDIR}/coverage.profdata"

  # A raw profile is merged with an existing one, so start from scratch
  rm -f "${BATS_TEST_TMPDIR}/coverage.profraw"
  run env LLVM_PROFILE_FILE="${BATS_TEST_TMPDIR}/coverage.profraw" ${LLVM_COV_BINARY} ${MODE}
  assert_success

  run llvm-profdata merge -sparse "${BATS_TEST_TMPDIR}/coverage.profraw" -o "${LLVM_COV_PROFDATA}"
  assert_success
}

function summarize_llvm_cov() {
  COVERAGE_SUMMARY="${BATS_TEST_TMPDIR}/llvm-cov-summary.json"
  llvm-cov export "${LLVM_COV_BINARY}" -instr-profile="${LLVM_COV_PROFDATA}" -summary-only "${COVERAGE_SOURCE_FILTER}" > "${COVERAGE_SUMMARY}"
}

function llvm_cov_metric() {
  jq -er ".data[0].totals.${1:?}.${2:?}" "${COVERAGE_SUMMARY}"
}

function assert_imports() {
  local BINARY=${1:?}
  local LIBRARY=${2:?}

  run llvm-readobj --coff-imports ${BINARY}
  assert_success
  assert_output --partial "Name: ${LIBRARY}"
}

function assert_contains() {
  local BINARY=${1:?}
  local TEXT=${2:?}

  run grep --text --count "${TEXT}" ${BINARY}
  assert_success
}

function assert_windows_sanitizer_executables() {
  local PRESET=${1:?}

  assert_windows_executable build/${PRESET}/sanitizers/test-asan.exe
  assert_imports build/${PRESET}/sanitizers/test-asan.exe clang_rt.asan_dynamic-x86_64.dll

  assert_windows_executable build/${PRESET}/sanitizers/test-ubsan.exe
  assert_contains build/${PRESET}/sanitizers/test-ubsan.exe UndefinedBehaviorSanitizer
}

function assert_windows_fuzzing_executable() {
  local PRESET=${1:?}

  assert_windows_executable build/${PRESET}/fuzzing/test-fuzzing.exe
  assert_imports build/${PRESET}/fuzzing/test-fuzzing.exe clang_rt.asan_dynamic-x86_64.dll
  assert_contains build/${PRESET}/fuzzing/test-fuzzing.exe libFuzzer
}

function install_win_sdk() {
  # xwin renames unpacked files into the SDK, so both paths must share a filesystem.
  xwin --http-retry 2 --accept-license --manifest-version 18 --cache-dir /home/code/.xwin-cache splat --output /home/code/.winsdk --include-debug-symbols --preserve-ms-arch-notation
}
