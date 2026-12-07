#!/usr/bin/env bats

# Checks that the options in the user manual are the ones that the integration tests use.
# These tests inspect this repository, they do not need a container.

bats_require_minimum_version 1.6.0

setup() {
  bats_load_library bats-support
  bats_load_library bats-assert

  ROOT="$(cd "${BATS_TEST_DIRNAME}/../.." && pwd)"
  PAGE="${ROOT}/docs/user-manual/coverage.md"
  WORKSPACE_CMAKE="${ROOT}/test/cpp/workspace/coverage/CMakeLists.txt"
}

# Fail, naming them, for the compile and link options of the page that the CMake file does not use.
# The page uses the target name my-tests, the test workspace has its own target names.
assert_options_are_used() {
  local page=${1:?}
  local cmake_file=${2:?}
  local options
  local missing=""

  options=$(sed -nE 's/^target_(compile|link)_options\(my-tests PRIVATE (.*)\)$/\2/p' "${page}")
  [[ -n "${options}" ]] || { echo "no options found in ${page}" >&2; return 1; }

  while IFS= read -r line; do
    grep -qF -- "PRIVATE ${line})" "${cmake_file}" || missing+="${line}"$'\n'
  done <<< "${options}"

  if [[ -n "${missing}" ]]; then
    echo "options that ${cmake_file} does not use:" >&2
    echo "${missing}" >&2
    return 1
  fi
}

@test "the compile and link options on the coverage page are the ones of the test workspace" {
  run assert_options_are_used "${PAGE}" "${WORKSPACE_CMAKE}"

  assert_success
}

@test "the coverage page options are rejected when the test workspace uses other ones" {
  printf 'target_compile_options(fake-target PRIVATE --fake-coverage-option)\n' > "${BATS_TEST_TMPDIR}/CMakeLists.txt"

  run assert_options_are_used "${PAGE}" "${BATS_TEST_TMPDIR}/CMakeLists.txt"

  assert_failure
  assert_output --partial "options that ${BATS_TEST_TMPDIR}/CMakeLists.txt does not use:"
}

@test "the coverage page options are rejected when the page has none" {
  printf 'no options on this fake page\n' > "${BATS_TEST_TMPDIR}/page.md"

  run assert_options_are_used "${BATS_TEST_TMPDIR}/page.md" "${WORKSPACE_CMAKE}"

  assert_failure
  assert_output --partial "no options found"
}
