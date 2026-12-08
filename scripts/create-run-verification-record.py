#!/usr/bin/env python3

import hashlib
import json
import os
import re
from datetime import datetime, timezone
from pathlib import Path


def fail(message):
    raise ValueError(message)


run_id = os.environ["GITHUB_RUN_ID"]
run_attempt = os.environ["GITHUB_RUN_ATTEMPT"]
source_revision = os.environ["SOURCE_REVISION"]
source_ref = os.environ["SOURCE_REF"]
run_url = (
    f'{os.environ["GITHUB_SERVER_URL"]}/{os.environ["GITHUB_REPOSITORY"]}'
    f"/actions/runs/{run_id}"
)
expected_names = json.loads(os.environ["EXPECTED_CONTAINER_RECORDS"])
job_results = json.loads(os.environ["JOB_RESULTS_JSON"])
valid_job_results = {"success", "failure", "cancelled", "skipped"}

if not re.fullmatch(r"[0-9a-f]{40}", source_revision):
    fail("source revision must be a full 40-character commit SHA")
if not isinstance(expected_names, list) or not all(
    isinstance(name, str) for name in expected_names
):
    fail("expected-container-records must be a JSON array of strings")
if len(expected_names) != len(set(expected_names)):
    fail("expected-container-records contains duplicate names")
if not isinstance(job_results, dict) or not all(
    isinstance(name, str) and result in valid_job_results
    for name, result in job_results.items()
):
    fail("job-results-json must map job IDs to valid workflow job results")

model_version = os.environ["MODEL_VERSION"]
records = []
record_dir = Path("verification-records")
for path in sorted(record_dir.glob("verification-record-*.json")):
    payload = path.read_bytes()
    nested_record = json.loads(payload)
    if nested_record.get("schema") != "amp-devcontainer-verification-record/v1":
        fail(f"{path.name} has an unsupported record schema")
    run = nested_record.get("run", {})
    if run.get("run_id") != run_id or run.get("run_attempt") != run_attempt:
        fail(f"{path.name} belongs to a different workflow run or attempt")
    if run.get("source_revision") != source_revision or run.get("source_ref") != source_ref:
        fail(f"{path.name} source identity does not match this workflow run")
    if nested_record.get("document_model_version") != model_version:
        fail(f"{path.name} document/model version does not match this workflow run")
    if nested_record.get("result") not in {"PASS", "FAIL", "CANCELLED", "NOT_RUN"}:
        fail(f"{path.name} contains an unsupported result")
    image = nested_record.get("image")
    if image is not None and not re.fullmatch(r"sha256:[0-9a-f]{64}", image.get("digest", "")):
        fail(f"{path.name} contains an invalid image digest")

    sidecar = path.with_suffix(path.suffix + ".sha256")
    expected_hash = sidecar.read_text(encoding="utf-8").split()[0]
    actual_hash = hashlib.sha256(payload).hexdigest()
    if expected_hash != actual_hash:
        fail(f"{path.name} checksum does not match its SHA-256 sidecar")

    flavor = nested_record.get("container_flavor")
    if flavor not in expected_names:
        fail(f"{path.name} has unexpected container record name {flavor!r}")
    records.append(
        {
            "container_flavor": flavor,
            "file": path.name,
            "sha256": actual_hash,
            "record": nested_record,
        }
    )

observed_names = {item["container_flavor"] for item in records}
if len(observed_names) != len(records):
    fail("more than one per-flavor record was found for the same container")
missing_names = sorted(set(expected_names) - observed_names)
failures = [name for name, result in job_results.items() if result == "failure"]
cancellations = [name for name, result in job_results.items() if result == "cancelled"]
if failures:
    overall_result = "FAIL"
elif cancellations:
    overall_result = "CANCELLED"
elif job_results and all(result == "success" for result in job_results.values()):
    overall_result = "PASS"
else:
    overall_result = "NOT_RUN"

record = {
    "schema": "amp-devcontainer-verification-record/v1",
    "scope": "workflow-run",
    "created_at": datetime.now(timezone.utc).isoformat(),
    "document_model_version": model_version,
    "verification_suite_revision": source_revision,
    "run": {
        "repository": os.environ["GITHUB_REPOSITORY"],
        "workflow": os.environ["WORKFLOW_NAME"],
        "event": os.environ["GITHUB_EVENT_NAME"],
        "run_id": run_id,
        "run_attempt": run_attempt,
        "run_url": run_url,
        "source_revision": source_revision,
        "source_ref": source_ref,
    },
    "result": overall_result,
    "workflow_jobs": job_results,
    "container_records": records,
    "container_record_completeness": {
        "expected": expected_names,
        "observed": sorted(observed_names),
        "missing": missing_names,
        "status": (
            "NOT_APPLICABLE"
            if not expected_names
            else "COMPLETE"
            if not missing_names
            else "INCOMPLETE"
        ),
        "explanation": (
            "No container build records are expected for this run."
            if not expected_names
            else None
            if not missing_names
            else "One or more per-flavor records were not produced; see workflow job results."
        ),
    },
    "evidence": {
        "workflow_run": run_url,
        "artifact_index": f"{run_url}/artifacts",
        "artifact_patterns": [
            "verification-record-*",
            "test-results-*",
            "documents",
            "container-diff-*",
            "tool-inventory-*",
        ],
        "integrity": (
            "SHA-256 checksums are included for this record and each nested per-flavor record; "
            "the checksums are not cryptographic signatures."
        ),
        "retention": {
            "provider": "GitHub Actions artifacts",
            "retention_days": 90,
            "limitation": (
                "Retention-limited and may be deleted under repository policy; "
                "this is not a permanent immutable archive."
            ),
        },
    },
}

record_path = Path("verification-record.json")
record_path.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")
record_hash = hashlib.sha256(record_path.read_bytes()).hexdigest()
record_path.with_suffix(".json.sha256").write_text(
    f"{record_hash}  {record_path.name}\n", encoding="utf-8"
)

summary = [
    "# Verification Record",
    "",
    f"- **Result:** {overall_result}",
    f"- **Source:** `{source_revision}` (`{source_ref}`)",
    f"- **Record completeness:** {record['container_record_completeness']['status']}",
    f"- **Record artifact:** `verification-record-run-{run_id}-{run_attempt}`",
    f"- **Integrity:** SHA-256 `{record_hash}`",
    "",
]
if missing_names:
    summary.extend([f"- **Missing per-flavor records:** {', '.join(missing_names)}", ""])
Path(os.environ["GITHUB_STEP_SUMMARY"]).write_text("\n".join(summary), encoding="utf-8")
