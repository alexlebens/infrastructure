#!/usr/bin/env python3
"""Prune stale Gitea Actions S3 cache entries based on metadata usedAt."""

from __future__ import annotations

import base64
import datetime
import hashlib
import hmac
import json
import os
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor


def fmt_bytes(num: int) -> str:
    value = float(num)
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if value < 1024:
            return f"{value:.2f} {unit}"
        value /= 1024
    return f"{value:.2f} PiB"


def _hmac_sha256(key: bytes, msg: str) -> bytes:
    return hmac.new(key, msg.encode("utf-8"), hashlib.sha256).digest()


class S3Client:
    """Minimal path-style S3 client using only the Python standard library."""

    def __init__(self, endpoint: str, region: str, access_key: str, secret_key: str):
        parsed = urllib.parse.urlparse(endpoint.rstrip("/"))
        self.scheme = parsed.scheme
        self.host = parsed.netloc
        self.base_path = parsed.path.rstrip("/")
        self.region = region
        self.access_key = access_key
        self.secret_key = secret_key

    def _request(
        self,
        method: str,
        bucket: str,
        key: str = "",
        query: dict[str, str] | None = None,
        body: bytes = b"",
        extra_headers: dict[str, str] | None = None,
    ) -> bytes:
        path = f"{self.base_path}/{bucket}"
        if key:
            path = f"{path}/{urllib.parse.quote(key, safe='/')}"

        query_items = sorted((query or {}).items())
        canonical_query = "&".join(
            f"{urllib.parse.quote(k, safe='~')}={urllib.parse.quote(v, safe='~')}"
            for k, v in query_items
        )

        now = datetime.datetime.now(datetime.timezone.utc)
        amz_date = now.strftime("%Y%m%dT%H%M%SZ")
        date_stamp = now.strftime("%Y%m%d")
        payload_hash = hashlib.sha256(body).hexdigest()

        headers = {
            "host": self.host,
            "x-amz-content-sha256": payload_hash,
            "x-amz-date": amz_date,
        }
        if extra_headers:
            for k, v in extra_headers.items():
                headers[k.lower()] = v

        sorted_headers = sorted(headers.items())
        canonical_headers = "".join(f"{k}:{v.strip()}\n" for k, v in sorted_headers)
        signed_headers = ";".join(k for k, _ in sorted_headers)

        canonical_request = "\n".join(
            [method, path, canonical_query, canonical_headers, signed_headers, payload_hash]
        )
        scope = f"{date_stamp}/{self.region}/s3/aws4_request"
        string_to_sign = "\n".join(
            [
                "AWS4-HMAC-SHA256",
                amz_date,
                scope,
                hashlib.sha256(canonical_request.encode("utf-8")).hexdigest(),
            ]
        )

        k_date = _hmac_sha256(("AWS4" + self.secret_key).encode("utf-8"), date_stamp)
        k_region = _hmac_sha256(k_date, self.region)
        k_service = _hmac_sha256(k_region, "s3")
        k_signing = _hmac_sha256(k_service, "aws4_request")
        signature = hmac.new(k_signing, string_to_sign.encode("utf-8"), hashlib.sha256).hexdigest()

        auth = (
            f"AWS4-HMAC-SHA256 Credential={self.access_key}/{scope}, "
            f"SignedHeaders={signed_headers}, Signature={signature}"
        )

        url = f"{self.scheme}://{self.host}{path}"
        if canonical_query:
            url = f"{url}?{canonical_query}"

        req_headers = {k: v for k, v in headers.items() if k != "host"}
        req_headers["Authorization"] = auth

        req = urllib.request.Request(
            url,
            data=body if method in ("POST", "PUT") else None,
            headers=req_headers,
            method=method,
        )
        with urllib.request.urlopen(req, timeout=60) as resp:
            return resp.read()

    def list_objects(self, bucket: str, prefix: str) -> list[dict]:
        objects: list[dict] = []
        token: str | None = None
        while True:
            query = {"list-type": "2", "prefix": prefix}
            if token:
                query["continuation-token"] = token
            raw = self._request("GET", bucket, query=query)
            root = ET.fromstring(raw)
            ns = {"s3": root.tag.split("}")[0].strip("{")} if "}" in root.tag else {}
            p = "s3:" if ns else ""

            for item in root.findall(f"{p}Contents", ns):
                key_el = item.find(f"{p}Key", ns)
                size_el = item.find(f"{p}Size", ns)
                lm_el = item.find(f"{p}LastModified", ns)
                if key_el is None or size_el is None or lm_el is None:
                    continue
                lm_str = (lm_el.text or "").replace("Z", "+00:00")
                objects.append(
                    {
                        "Key": key_el.text or "",
                        "Size": int(size_el.text or "0"),
                        "LastModified": datetime.datetime.fromisoformat(lm_str).timestamp(),
                    }
                )

            trunc = root.find(f"{p}IsTruncated", ns)
            if trunc is not None and (trunc.text or "").lower() == "true":
                next_el = root.find(f"{p}NextContinuationToken", ns)
                token = next_el.text if next_el is not None else None
                if not token:
                    break
            else:
                break
        return objects

    def get_object(self, bucket: str, key: str) -> bytes:
        return self._request("GET", bucket, key=key)

    def delete_objects(self, bucket: str, keys: list[str]) -> list[tuple[str, str]]:
        root = ET.Element("Delete")
        ET.SubElement(root, "Quiet").text = "true"
        for k in keys:
            obj = ET.SubElement(root, "Object")
            ET.SubElement(obj, "Key").text = k
        body = ET.tostring(root, encoding="utf-8", xml_declaration=True)
        content_md5 = base64.b64encode(hashlib.md5(body).digest()).decode("ascii")
        raw = self._request(
            "POST",
            bucket,
            query={"delete": ""},
            body=body,
            extra_headers={"Content-Type": "application/xml", "Content-MD5": content_md5},
        )
        errors: list[tuple[str, str]] = []
        if raw:
            resp_root = ET.fromstring(raw)
            ns = {"s3": resp_root.tag.split("}")[0].strip("{")} if "}" in resp_root.tag else {}
            p = "s3:" if ns else ""
            for err in resp_root.findall(f"{p}Error", ns):
                k = err.findtext(f"{p}Key", default="", namespaces=ns) or ""
                msg = err.findtext(f"{p}Message", default="", namespaces=ns) or ""
                errors.append((k, msg))
        return errors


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

    s3 = S3Client(
        endpoint=endpoint,
        region=region,
        access_key=os.environ["AWS_ACCESS_KEY_ID"],
        secret_key=os.environ["AWS_SECRET_ACCESS_KEY"],
    )

    meta_objects: dict[str, dict] = {}
    for obj in s3.list_objects(bucket, meta_prefix):
        key = obj["Key"]
        if key.endswith(".json"):
            entry_id = key[len(meta_prefix) : -5]
            meta_objects[entry_id] = obj

    blob_objects: dict[str, dict] = {}
    for obj in s3.list_objects(bucket, blob_prefix):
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
        body = s3.get_object(bucket, obj["Key"])
        try:
            data = json.loads(body)
            used_at = data.get("usedAt") or data.get("createdAt")
            ts = float(used_at) if used_at is not None else obj["LastModified"]
        except (ValueError, TypeError, json.JSONDecodeError):
            ts = obj["LastModified"]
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
        if entry_id not in meta_objects and obj["LastModified"] < orphan_cutoff:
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
        batch = keys_to_delete[i : i + 1000]
        batch_errors = s3.delete_objects(bucket, batch)
        errors += len(batch_errors)
        deleted += len(batch) - len(batch_errors)
        for key, msg in batch_errors:
            print(f"Error deleting {key}: {msg}", file=sys.stderr)

    print(f"Deleted {deleted} objects ({fmt_bytes(total_bytes)} reclaimed), {errors} errors.")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
