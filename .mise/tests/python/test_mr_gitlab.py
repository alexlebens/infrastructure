"""Unit tests for .mise/tasks/ci/mr (GitLab REST API v4)."""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path
from typing import Any

import pytest
from conftest import load_script

mr = load_script("ci/mr")

GITLAB_URL = "https://gitlab.example.invalid"
PROJECT_ID = "44"
REPO = "homelab/infrastructure"
TOKEN = "glpat-secret"


class FakeGitLab:
    """Minimal in-memory stand-in for gitlab_api_request."""

    def __init__(self) -> None:
        self.mrs: list[dict[str, Any]] = []
        self.notes: list[dict[str, Any]] = []
        self.calls: list[tuple[str, str, Any]] = []

    def __call__(
        self,
        url: str,
        token: str,
        method: str = "GET",
        data: dict | None = None,
    ) -> tuple[int, Any]:
        assert token == TOKEN
        self.calls.append((method, url, data))
        prefix = f"{GITLAB_URL}/api/v4/projects/{PROJECT_ID}"
        assert url.startswith(prefix), f"Unexpected URL: {url}"
        rest = url[len(prefix) :]

        if method == "GET" and rest.startswith("/merge_requests?"):
            return 200, list(self.mrs)
        if method == "POST" and rest == "/merge_requests":
            iid = len(self.mrs) + 1
            created = {
                "iid": iid,
                "source_branch": (data or {}).get("source_branch"),
                "target_branch": (data or {}).get("target_branch"),
                "title": (data or {}).get("title"),
                "description": (data or {}).get("description"),
                "labels": (data or {}).get("labels"),
                "state": "opened",
                "web_url": f"{GITLAB_URL}/{REPO}/-/merge_requests/{iid}",
            }
            self.mrs.append(created)
            return 201, created
        if method == "PUT" and rest.startswith("/merge_requests/") and rest.endswith("/merge"):
            iid = int(rest.split("/")[2])
            for m in self.mrs:
                if m["iid"] == iid:
                    m["state"] = "merged"
                    return 200, m
            return 404, {"message": "not found"}
        if method == "PUT" and rest.startswith("/merge_requests/"):
            iid = int(rest.split("/")[2])
            for m in self.mrs:
                if m["iid"] == iid:
                    m.update(data or {})
                    return 200, m
            return 404, {"message": "not found"}
        if method == "GET" and rest.startswith("/merge_requests/"):
            iid = int(rest.split("/")[2])
            for m in self.mrs:
                if m["iid"] == iid:
                    return 200, m
            return 404, {"message": "not found"}
        if method == "POST" and rest.endswith("/notes"):
            self.notes.append(data or {})
            return 201, {"id": len(self.notes), **(data or {})}

        raise AssertionError(f"Unhandled call: {method} {url}")


@pytest.fixture
def api(monkeypatch: pytest.MonkeyPatch) -> FakeGitLab:
    fake = FakeGitLab()
    monkeypatch.setattr(mr, "gitlab_api_request", fake)
    return fake


def test_build_auth_repo_url() -> None:
    assert (
        mr.build_auth_repo_url(GITLAB_URL, REPO, TOKEN)
        == f"https://oauth2:{TOKEN}@gitlab.example.invalid/{REPO}.git"
    )
    assert (
        mr.build_auth_repo_url(GITLAB_URL, f"/{REPO}.git/", TOKEN)
        == f"https://oauth2:{TOKEN}@gitlab.example.invalid/{REPO}.git"
    )


def test_encode_project_prefers_numeric_id() -> None:
    assert mr.encode_project("44", "homelab/infrastructure") == "44"
    assert mr.encode_project("", "homelab/infrastructure") == "homelab%2Finfrastructure"


def test_find_open_mr_matches_source_branch(api: FakeGitLab) -> None:
    api.mrs.append({"iid": 7, "source_branch": "auto/sync", "state": "opened"})
    found = mr.find_open_mr(GITLAB_URL, PROJECT_ID, TOKEN, "auto/sync")
    assert found is not None and found["iid"] == 7
    assert mr.find_open_mr(GITLAB_URL, PROJECT_ID, TOKEN, "other") is None


def test_redact_masks_secret() -> None:
    assert mr.redact(f"push to oauth2:{TOKEN}@host", TOKEN) == "push to oauth2:***@host"
    assert mr.redact("unchanged", "") == "unchanged"


def test_main_no_changes_writes_empty_outputs(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    repo_dir = tmp_path / "repo"
    repo_dir.mkdir()
    subprocess.run(["git", "init", "-b", "main"], cwd=repo_dir, check=True, capture_output=True)
    subprocess.run(
        ["git", "config", "user.email", "test@example.invalid"], cwd=repo_dir, check=True
    )
    subprocess.run(["git", "config", "user.name", "Tester"], cwd=repo_dir, check=True)
    (repo_dir / "README.md").write_text("hi\n", encoding="utf-8")
    subprocess.run(["git", "add", "."], cwd=repo_dir, check=True)
    subprocess.run(["git", "commit", "-m", "init"], cwd=repo_dir, check=True, capture_output=True)

    gh_out = tmp_path / "output"
    monkeypatch.setenv("GITHUB_OUTPUT", str(gh_out))
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "mr",
            "--work-dir",
            str(repo_dir),
            "--head-branch",
            "auto/update",
            "--token",
            TOKEN,
            "--url",
            GITLAB_URL,
            "--project-id",
            PROJECT_ID,
            "--repo",
            REPO,
        ],
    )
    with pytest.raises(SystemExit) as exc:
        mr.main()
    assert exc.value.code == 0
    content = gh_out.read_text(encoding="utf-8")
    assert "changes-detected=false" in content
    assert "mr-op=none" in content
    assert os.path.exists(gh_out)


def test_main_ignores_changes_outside_add_path(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    repo_dir = tmp_path / "repo"
    (repo_dir / "clusters").mkdir(parents=True)
    subprocess.run(["git", "init", "-b", "main"], cwd=repo_dir, check=True, capture_output=True)
    subprocess.run(
        ["git", "config", "user.email", "test@example.invalid"], cwd=repo_dir, check=True
    )
    subprocess.run(["git", "config", "user.name", "Tester"], cwd=repo_dir, check=True)
    (repo_dir / "clusters" / "README.md").write_text("hi\n", encoding="utf-8")
    subprocess.run(["git", "add", "."], cwd=repo_dir, check=True)
    subprocess.run(["git", "commit", "-m", "init"], cwd=repo_dir, check=True, capture_output=True)

    cache_file = repo_dir / ".cache" / "mise" / "tool"
    cache_file.parent.mkdir(parents=True)
    cache_file.write_text("cached\n", encoding="utf-8")

    gh_out = tmp_path / "output"
    monkeypatch.setenv("GITHUB_OUTPUT", str(gh_out))
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "mr",
            "--work-dir",
            str(repo_dir),
            "--add-path",
            "clusters",
            "--head-branch",
            "auto/update",
            "--token",
            TOKEN,
            "--url",
            GITLAB_URL,
            "--project-id",
            PROJECT_ID,
            "--repo",
            REPO,
        ],
    )
    with pytest.raises(SystemExit) as exc:
        mr.main()
    assert exc.value.code == 0
    content = gh_out.read_text(encoding="utf-8")
    assert "changes-detected=false" in content
    assert "mr-op=none" in content
    assert os.path.exists(gh_out)


def _init_repo_with_remote(tmp_path: Path) -> tuple[Path, Path]:
    remote_dir = tmp_path / "remote.git"
    subprocess.run(["git", "init", "--bare", str(remote_dir)], check=True, capture_output=True)
    repo_dir = tmp_path / "repo"
    repo_dir.mkdir()
    subprocess.run(["git", "init", "-b", "main"], cwd=repo_dir, check=True, capture_output=True)
    subprocess.run(
        ["git", "config", "user.email", "test@example.invalid"], cwd=repo_dir, check=True
    )
    subprocess.run(["git", "config", "user.name", "Tester"], cwd=repo_dir, check=True)
    (repo_dir / "README.md").write_text("hi\n", encoding="utf-8")
    subprocess.run(["git", "add", "."], cwd=repo_dir, check=True)
    subprocess.run(["git", "commit", "-m", "init"], cwd=repo_dir, check=True, capture_output=True)
    subprocess.run(
        ["git", "push", str(remote_dir), "main"], cwd=repo_dir, check=True, capture_output=True
    )
    (repo_dir / "README.md").write_text("updated\n", encoding="utf-8")
    return repo_dir, remote_dir


def test_normalize_labels() -> None:
    assert mr.normalize_labels("Automated") == "Automated"
    assert mr.normalize_labels(" Automated , Deploy , Automated , ") == "Automated,Deploy"
    assert mr.normalize_labels("  ,  ") == ""
    assert mr.normalize_labels("") == ""


def test_main_create_mr_default_label(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, api: FakeGitLab
) -> None:
    repo_dir, remote_dir = _init_repo_with_remote(tmp_path)
    monkeypatch.setattr(mr, "build_auth_repo_url", lambda *_: str(remote_dir))
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "mr",
            "--work-dir",
            str(repo_dir),
            "--head-branch",
            "auto/update",
            "--token",
            TOKEN,
            "--url",
            GITLAB_URL,
            "--project-id",
            PROJECT_ID,
            "--repo",
            REPO,
        ],
    )
    mr.main()
    post_calls = [
        data
        for method, url, data in api.calls
        if method == "POST" and url.endswith("/merge_requests")
    ]
    assert len(post_calls) == 1
    assert post_calls[0]["labels"] == "Automated"


def test_main_create_mr_custom_labels(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, api: FakeGitLab
) -> None:
    repo_dir, remote_dir = _init_repo_with_remote(tmp_path)
    monkeypatch.setattr(mr, "build_auth_repo_url", lambda *_: str(remote_dir))
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "mr",
            "--work-dir",
            str(repo_dir),
            "--head-branch",
            "auto/update",
            "--token",
            TOKEN,
            "--url",
            GITLAB_URL,
            "--project-id",
            PROJECT_ID,
            "--repo",
            REPO,
            "--labels",
            "Automated, Deploy",
        ],
    )
    mr.main()
    post_calls = [
        data
        for method, url, data in api.calls
        if method == "POST" and url.endswith("/merge_requests")
    ]
    assert len(post_calls) == 1
    assert post_calls[0]["labels"] == "Automated,Deploy"


def test_main_create_mr_empty_labels_omits_field(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, api: FakeGitLab
) -> None:
    repo_dir, remote_dir = _init_repo_with_remote(tmp_path)
    monkeypatch.setattr(mr, "build_auth_repo_url", lambda *_: str(remote_dir))
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "mr",
            "--work-dir",
            str(repo_dir),
            "--head-branch",
            "auto/update",
            "--token",
            TOKEN,
            "--url",
            GITLAB_URL,
            "--project-id",
            PROJECT_ID,
            "--repo",
            REPO,
            "--labels",
            "",
        ],
    )
    mr.main()
    post_calls = [
        data
        for method, url, data in api.calls
        if method == "POST" and url.endswith("/merge_requests")
    ]
    assert len(post_calls) == 1
    assert "labels" not in post_calls[0]


def test_main_update_mr_uses_add_labels(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, api: FakeGitLab
) -> None:
    repo_dir, remote_dir = _init_repo_with_remote(tmp_path)
    api.mrs.append(
        {
            "iid": 12,
            "source_branch": "auto/update",
            "state": "opened",
            "labels": ["Priority"],
            "web_url": f"{GITLAB_URL}/{REPO}/-/merge_requests/12",
        }
    )
    monkeypatch.setattr(mr, "build_auth_repo_url", lambda *_: str(remote_dir))
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "mr",
            "--work-dir",
            str(repo_dir),
            "--head-branch",
            "auto/update",
            "--token",
            TOKEN,
            "--url",
            GITLAB_URL,
            "--project-id",
            PROJECT_ID,
            "--repo",
            REPO,
        ],
    )
    mr.main()
    put_calls = [
        data
        for method, url, data in api.calls
        if method == "PUT" and "/merge_requests/12" in url
    ]
    assert len(put_calls) == 1
    assert put_calls[0]["add_labels"] == "Automated"
    assert "labels" not in put_calls[0]
