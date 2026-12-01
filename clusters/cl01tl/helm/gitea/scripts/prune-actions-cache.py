#!/usr/bin/env python3
"""Prune stale Gitea Actions S3 cache entries based on metadata usedAt."""

import json
import os
import sys
import time
from concurrent.futures import ThreadPoolExecutor

from botocore.config import Config
from botocore.session import get_session


def fmt_bytes(num: int) -> str:
    value = float(num)
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if value < 1024:
            return f"{value:.2f} {unit}"
        value /= 1024
    return f"{value:.2f} PiB"


def main() -> int:
    endpoint = os.environ["S3_ENDPOINT"]
    region = os.environ.get("AWS_REGION", "garage")
    bucket = os.environ.get("S3_BUCKET", "gitea-assets")
    prefix = os.environ.get("CACHE_PREFIX", "actions-cache").strip("/")
    retention_days = float(os.environ.get("RETENTION_DAYS", "7"))
    orphan_grace_hours = float(os.environ.get("ORPHAN_GRACE_HOURS", "24"))
    max_workers = int(os.environ.get("MAX_WORKERS", "16"))
    dry_run = os.environ.get("DRY_RUN", "false").lower() in ("1", "true", "yes")

    now = time.time()
    cutoff = now - retention_days * 86400
    orphan_cutoff = now - orphan_grace_hours * 3600

    meta_prefix = f"{prefix}/metadata/"
    blob_prefix = f"{prefix}/blobs/"

    session = get_session()
    s3 = session.create_client(
        "s3",
        endpoint_url=endpoint,
        region_name=region,
        aws_access_key_id=os.environ["AWS_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["AWS_SECRET_ACCESS_KEY"],
        config=Config(
            s3={"addressing_style": "path"},
            max_pool_connections=max_workers + 4,
            retries={"max_attempts": 5, "mode": "standard"},
        ),
    )

    paginator = s3.get_paginator("list_objects_v2")

    meta_objects: dict[str, dict] = {}
    for page in paginator.paginate(Bucket=bucket, Prefix=meta_prefix):
        for obj in page.get("Contents", []):
            key = obj["Key"]
            if key.endswith(".json"):
                entry_id = key[len(meta_prefix) : -5]
                meta_objects[entry_id] = obj

    blob_objects: dict[str, dict] = {}
    for page in paginator.paginate(Bucket=bucket, Prefix=blob_prefix):
        for obj in page.get("Contents", []):
            key = obj["Key"]
            entry_id = key[len(blob_prefix) :]
            if entry_id:
                blob_objects[entry_id] = obj

    print(
        f"Scanning s3://{bucket}/{prefix} "
        f"({len(meta_objects)} metadata, {len(blob_objects)} blobs, "
        f"retention={retention_days:g}d, dry_run={dry_run})"
    )

    def inspect_entry(item: tuple[str, dict]) -> tuple[str, bool, int]:
        entry_id, obj = item
        body = s3.get_object(Bucket=bucket, Key=obj["Key"])["Body"].read()
        try:
            data = json.loads(body)
            used_at = data.get("usedAt") or data.get("createdAt")
            ts = float(used_at) if used_at is not None else obj["LastModified"].timestamp()
        except (ValueError, TypeError, json.JSONDecodeError):
            ts = obj["LastModified"].timestamp()
        expired = ts < cutoff
        blob_size = blob_objects[entry_id]["Size"] if entry_id in blob_objects else 0
        return entry_id, expired, blob_size

    keys_to_delete: list[str] = []
    expired_entries = 0
    expired_bytes = 0

    with ThreadPoolExecutor(max_workers=max_workers) as pool:
        for entry_id, expired, blob_size in pool.map(inspect_entry, meta_objects.items()):
            if expired:
                expired_entries += 1
                expired_bytes += blob_size
                keys_to_delete.append(meta_objects[entry_id]["Key"])
                if entry_id in blob_objects:
                    keys_to_delete.append(blob_objects[entry_id]["Key"])

    orphan_blobs = 0
    orphan_bytes = 0
    for entry_id, obj in blob_objects.items():
        if entry_id not in meta_objects and obj["LastModified"].timestamp() < orphan_cutoff:
            orphan_blobs += 1
            orphan_bytes += obj["Size"]
            keys_to_delete.append(obj["Key"])

    total_bytes = expired_bytes + orphan_bytes
    print(
        f"Found {expired_entries} expired entries ({fmt_bytes(expired_bytes)}) "
        f"and {orphan_blobs} orphaned blobs ({fmt_bytes(orphan_bytes)}); "
        f"total {len(keys_to_delete)} objects ({fmt_bytes(total_bytes)}) to delete."
    )

    if not keys_to_delete or dry_run:
        return 0

    deleted = 0
    errors = 0
    for i in range(0, len(keys_to_delete), 1000):
        batch = [{"Key": k} for k in keys_to_delete[i : i + 1000]]
        resp = s3.delete_objects(Bucket=bucket, Delete={"Objects": batch, "Quiet": True})
        batch_errors = resp.get("Errors", [])
        errors += len(batch_errors)
        deleted += len(batch) - len(batch_errors)
        for err in batch_errors:
            print(f"Error deleting {err.get('Key')}: {err.get('Message')}", file=sys.stderr)

    print(f"Deleted {deleted} objects ({fmt_bytes(total_bytes)} reclaimed), {errors} errors.")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
