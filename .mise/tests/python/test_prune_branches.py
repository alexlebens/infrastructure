"""Unit tests for .mise/tasks/ci/prune-branches (GitLab API v4)."""

from __future__ import annotations

import datetime
from typing import Any

from conftest import load_script

prune_mod = load_script("ci/prune-branches")

NOW = datetime.datetime(2026, 12, 8, 0, 0, 0, tzinfo=datetime.timezone.utc)
OLD_TS = "2026-11-20T00:00:00.000+00:00"
RECENT_TS = "2026-12-05T00:00:00.000+00:00"


def _make_fake_api(
    open_mrs: list[dict[str, Any]],
    branches: list[dict[str, Any]],
    delete_status: int = 204,
) -> tuple[Any, list[tuple[str, str]]]:
    calls: list[tuple[str, str]] = []

    def fake_request(
        base_url: str, token: str, method: str, path: str, timeout: int = 30
    ) -> tuple[int, Any]:
        calls.append((method, path))
        if method == "GET" and path.startswith("/projects/44/merge_requests"):
            return 200, open_mrs
        if method == "GET" and path.startswith("/projects/44/repository/branches"):
            return 200, branches
        if method == "DELETE" and path.startswith("/projects/44/repository/branches/"):
            return delete_status, None if delete_status in (200, 204) else "error"
        raise AssertionError(f"Unexpected API call: {method} {path}")

    return fake_request, calls


def test_prune_branches_deletes_only_stale_unopened_matching_prefixes() -> None:
    open_mrs = [{"source_branch": "tmp/active-mr"}]
    branches = [
        {"name": "main", "protected": True, "commit": {"committed_date": OLD_TS}},
        {"name": "manifests", "protected": False, "commit": {"committed_date": OLD_TS}},
        {"name": "auto/protected", "protected": True, "commit": {"committed_date": OLD_TS}},
        {"name": "feat/other", "protected": False, "commit": {"committed_date": OLD_TS}},
        {"name": "tmp/active-mr", "protected": False, "commit": {"committed_date": OLD_TS}},
        {
            "name": "auto/recent",
            "protected": False,
            "commit": {"committed_date": RECENT_TS},
        },
        {
            "name": "auto/update-manifests-1",
            "protected": False,
            "commit": {"committed_date": OLD_TS},
        },
        {
            "name": "tmp/changes-99",
            "protected": False,
            "commit": {"committed_date": OLD_TS},
        },
    ]
    fake_api, calls = _make_fake_api(open_mrs, branches)

    summary = prune_mod.prune_branches(
        base_url="https://gitlab.example.com",
        token="tok",
        project="44",
        stale_days=7,
        dry_run=False,
        now=NOW,
        request_fn=fake_api,
    )

    assert summary == {
        "total": 8,
        "skipped_open_mr": 1,
        "deleted": 2,
        "would_delete": 0,
        "failed": 0,
    }
    delete_paths = [path for method, path in calls if method == "DELETE"]
    assert delete_paths == [
        "/projects/44/repository/branches/auto%2Fupdate-manifests-1",
        "/projects/44/repository/branches/tmp%2Fchanges-99",
    ]


def test_prune_branches_dry_run_makes_no_delete_calls() -> None:
    branches = [
        {
            "name": "tmp/stale-1",
            "protected": False,
            "commit": {"committed_date": OLD_TS},
        },
    ]
    fake_api, calls = _make_fake_api([], branches)

    summary = prune_mod.prune_branches(
        base_url="https://gitlab.example.com",
        token="tok",
        project="44",
        stale_days=7,
        dry_run=True,
        now=NOW,
        request_fn=fake_api,
    )

    assert summary["deleted"] == 0
    assert summary["would_delete"] == 1
    assert not any(method == "DELETE" for method, _ in calls)


def test_prune_branches_counts_delete_failures() -> None:
    branches = [
        {
            "name": "auto/broken",
            "protected": False,
            "commit": {"committed_date": OLD_TS},
        },
    ]
    fake_api, _ = _make_fake_api([], branches, delete_status=500)

    summary = prune_mod.prune_branches(
        base_url="https://gitlab.example.com",
        token="tok",
        project="44",
        stale_days=7,
        dry_run=False,
        now=NOW,
        request_fn=fake_api,
    )

    assert summary["deleted"] == 0
    assert summary["failed"] == 1
