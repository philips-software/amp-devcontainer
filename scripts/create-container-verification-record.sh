#!/usr/bin/env bash
set -Eeuo pipefail

: "${RECORD_NAME:?RECORD_NAME is required}"
: "${SOURCE_REF:?SOURCE_REF is required}"
: "${SOURCE_REVISION:?SOURCE_REVISION is required}"
: "${WORKFLOW_NAME:?WORKFLOW_NAME is required}"

if [[ ! "${RECORD_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo "error: RECORD_NAME must be a lowercase identifier" >&2
  exit 1
fi

model_version="$(jq -er '.["."]' "${GITHUB_WORKSPACE}/.release-please-manifest.json")"
created_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
record="verification-record-${RECORD_NAME}.json"

jq -n \
  --arg created_at "${created_at}" \
  --arg model_version "${model_version}" \
  --arg source_ref "${SOURCE_REF}" \
  --arg source_revision "${SOURCE_REVISION}" \
  --arg workflow_name "${WORKFLOW_NAME}" \
  --arg run_id "${GITHUB_RUN_ID}" \
  --arg run_attempt "${GITHUB_RUN_ATTEMPT}" \
  --arg run_url "${RUN_URL}" \
  --arg record_name "${RECORD_NAME}" \
  --arg image_name "${IMAGE_NAME}" \
  --arg image_basename "${IMAGE_BASENAME}" \
  --arg image_digest "${IMAGE_DIGEST}" \
  --arg build_result "${BUILD_RESULT}" \
  --arg docker_enabled "${DOCKER_ENABLED}" \
  --arg docker_result "${DOCKER_RESULT}" \
  --arg podman_enabled "${PODMAN_ENABLED}" \
  --arg podman_result "${PODMAN_RESULT}" \
  --arg acceptance_enabled "${ACCEPTANCE_ENABLED}" \
  --arg acceptance_result "${ACCEPTANCE_RESULT}" \
  --arg acceptance_path "${ACCEPTANCE_TEST_PATH}" \
  --arg acceptance_tag "${ACCEPTANCE_TAG}" \
  --arg integration_test_file "${INTEGRATION_TEST_FILE}" \
  --arg manifest_result "${MANIFEST_RESULT}" \
  --arg provenance_result "${PROVENANCE_RESULT}" \
  --arg signature_result "${SIGNATURE_RESULT}" \
  --arg size_result "${SIZE_RESULT}" \
  '
  def result($status):
    if $status == "success" then "PASS"
    elif $status == "failure" then "FAIL"
    elif $status == "cancelled" then "CANCELLED"
    else "NOT_RUN"
    end;
  def enabled_result($enabled; $status):
    if $enabled == "true" then result($status) else "NOT_APPLICABLE" end;
  def pipeline_result:
    if $build_result == "failure"
      or ($docker_enabled == "true" and $docker_result == "failure")
      or ($podman_enabled == "true" and $podman_result == "failure")
      or ($acceptance_enabled == "true" and $acceptance_result == "failure")
    then "FAIL"
    elif $build_result == "cancelled"
      or ($docker_enabled == "true" and $docker_result == "cancelled")
      or ($podman_enabled == "true" and $podman_result == "cancelled")
      or ($acceptance_enabled == "true" and $acceptance_result == "cancelled")
    then "CANCELLED"
    elif $build_result == "success"
      and ($docker_enabled != "true" or $docker_result == "success")
      and ($podman_enabled != "true" or $podman_result == "success")
      and ($acceptance_enabled != "true" or $acceptance_result == "success")
    then "PASS"
    else "NOT_RUN"
    end;
  {
    schema: "amp-devcontainer-verification-record/v1",
    scope: "container-flavor",
    container_flavor: $record_name,
    created_at: $created_at,
    document_model_version: $model_version,
    verification_suite_revision: $source_revision,
    run: {
      repository: env.GITHUB_REPOSITORY,
      workflow: $workflow_name,
      run_id: $run_id,
      run_attempt: $run_attempt,
      run_url: $run_url,
      source_revision: $source_revision,
      source_ref: $source_ref
    },
    result: pipeline_result,
    image: (if $image_digest == "" then null else {name: $image_name, digest: $image_digest} end),
    jobs: {
      build_and_publish: $build_result,
      docker_integration: (if $docker_enabled == "true" then $docker_result else "not_applicable" end),
      podman_integration: (if $podman_enabled == "true" then $podman_result else "not_applicable" end),
      playwright_acceptance: (if $acceptance_enabled == "true" then $acceptance_result else "not_applicable" end)
    },
    verification_activities: [
      {id: "test-compat-0001", method: "Test", result: enabled_result($docker_enabled; $docker_result)},
      {id: "test-compat-0002", method: "Test", result: enabled_result($podman_enabled; $podman_result)},
      {id: "test-compat-0003", method: "CI Verification Gate", result: result($manifest_result)},
      {id: "test-compat-0004", method: "CI Verification Gate", result: pipeline_result},
      {id: "test-maint-0003", method: "CI Verification Gate", result: pipeline_result},
      {id: "test-sec-0001", method: "CI Verification Gate", result: result($signature_result)},
      {id: "test-sec-0002", method: "CI Verification Gate", result: result($provenance_result)},
      {id: "ana-maint-0005", method: "Analysis", result: result($size_result)}
    ],
    suites: [
      (if $docker_enabled == "true" then {name: "BATS integration suite (Docker)", source: $integration_test_file, result: result($docker_result)} else empty end),
      (if $podman_enabled == "true" then {name: "BATS integration suite (Podman)", source: $integration_test_file, result: result($podman_result)} else empty end),
      (if $acceptance_enabled == "true" then {name: "Playwright BDD acceptance suite", source: $acceptance_path, tag: $acceptance_tag, result: result($acceptance_result)} else empty end)
    ],
    evidence: {
      workflow_run: $run_url,
      artifact_index: ($run_url + "/artifacts"),
      test_result_artifact_prefixes: [
        (if $docker_enabled == "true" then "test-results-integration-docker-" + $image_basename + "-" else empty end),
        (if $podman_enabled == "true" then "test-results-integration-podman-" + $image_basename + "-" else empty end),
        (if $acceptance_enabled == "true" then "test-results-acceptance-" + $image_basename else empty end)
      ]
    }
  }
  ' > "${record}"

sha256sum "${record}" > "${record}.sha256"
