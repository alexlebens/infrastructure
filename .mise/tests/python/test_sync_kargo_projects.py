"""Tests for .mise/tasks/ci/sync-kargo-projects."""

from __future__ import annotations

from pathlib import Path

from conftest import load_script

skp = load_script("ci/sync-kargo-projects")


def make_chart(clusters_root: Path, cluster: str, chart: str, values: str = "") -> Path:
    chart_dir = clusters_root / cluster / "helm" / chart
    chart_dir.mkdir(parents=True, exist_ok=True)
    (chart_dir / "Chart.yaml").write_text(f"apiVersion: v2\nname: {chart}\n", encoding="utf-8")
    if values:
        (chart_dir / "values.yaml").write_text(values, encoding="utf-8")
    return chart_dir


def make_manifest_dir(manifests_root: Path, cluster: str, name: str) -> Path:
    manifest_dir = manifests_root / cluster / "manifests" / name
    manifest_dir.mkdir(parents=True, exist_ok=True)
    (manifest_dir / "manifests.yaml").write_text("---\n", encoding="utf-8")
    return manifest_dir


def test_prune_orphaned_manifests_removes_deleted_charts(tmp_path: Path):
    clusters_root = tmp_path / "src" / "clusters"
    manifests_root = tmp_path / "out" / "clusters"

    make_chart(clusters_root, "cl01tl", "cilium")
    make_chart(clusters_root, "cl01tl", "manual-app", values="kargo:\n  enabled: false\n")
    make_chart(clusters_root, "cl02tl", "traefik")

    kept_cl01tl = make_manifest_dir(manifests_root, "cl01tl", "cilium")
    kept_disabled = make_manifest_dir(manifests_root, "cl01tl", "manual-app")
    kept_reserved = make_manifest_dir(manifests_root, "cl01tl", "kargo-projects")
    orphan_gitea = make_manifest_dir(manifests_root, "cl01tl", "gitea")
    orphan_kaneo = make_manifest_dir(manifests_root, "cl01tl", "kaneo")
    kept_cl02tl = make_manifest_dir(manifests_root, "cl02tl", "traefik")
    orphan_cl02tl = make_manifest_dir(manifests_root, "cl02tl", "old-app")

    pruned = skp.prune_orphaned_manifests(clusters_root, manifests_root, "all")

    assert pruned == sorted([orphan_gitea, orphan_kaneo, orphan_cl02tl])
    assert kept_cl01tl.exists()
    assert kept_disabled.exists()
    assert kept_reserved.exists()
    assert kept_cl02tl.exists()
    assert not orphan_gitea.exists()
    assert not orphan_kaneo.exists()
    assert not orphan_cl02tl.exists()


def test_prune_orphaned_manifests_dry_run_preserves_dirs(tmp_path: Path):
    clusters_root = tmp_path / "src" / "clusters"
    manifests_root = tmp_path / "out" / "clusters"

    make_chart(clusters_root, "cl01tl", "cilium")
    orphan = make_manifest_dir(manifests_root, "cl01tl", "gitea")

    pruned = skp.prune_orphaned_manifests(clusters_root, manifests_root, "all", dry_run=True)

    assert pruned == [orphan]
    assert orphan.exists()


def test_prune_orphaned_manifests_respects_cluster_filter(tmp_path: Path):
    clusters_root = tmp_path / "src" / "clusters"
    manifests_root = tmp_path / "out" / "clusters"

    make_chart(clusters_root, "cl01tl", "cilium")
    make_chart(clusters_root, "cl02tl", "traefik")
    orphan_cl01tl = make_manifest_dir(manifests_root, "cl01tl", "gitea")
    orphan_cl02tl = make_manifest_dir(manifests_root, "cl02tl", "old-app")

    pruned = skp.prune_orphaned_manifests(clusters_root, manifests_root, "cl01tl")

    assert pruned == [orphan_cl01tl]
    assert not orphan_cl01tl.exists()
    assert orphan_cl02tl.exists()
