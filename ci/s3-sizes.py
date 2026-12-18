#!/usr/bin/env python3
"""List current and noncurrent S3 object sizes by top-level prefix."""

import json
import os
import shutil
import subprocess
import sys
from collections import defaultdict
from urllib.parse import urlsplit


def main():
    endpoint = os.environ["S3_ENDPOINT"].rstrip("/")
    if "://" not in endpoint:
        endpoint = "https://" + endpoint
    url = urlsplit(endpoint)
    bucket, separator, prefix = url.path.lstrip("/").partition("/")
    if not url.netloc or not bucket:
        sys.exit("S3_ENDPOINT must contain an endpoint and bucket")

    if shutil.which("aws"):
        aws = ["aws"]
    elif shutil.which("uvx"):
        aws = ["uvx", "--from", "awscli", "aws"]
    else:
        sys.exit("Install the AWS CLI or uvx to list S3 objects")

    base = f"{prefix.rstrip('/')}/" if separator and prefix else ""
    command = aws + [
        "--endpoint-url", f"{url.scheme}://{url.netloc}",
        "s3api", "list-object-versions", "--bucket", bucket,
        "--prefix", base, "--output", "json",
    ]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode:
        sys.stderr.write(result.stderr)
        sys.exit("S3 object version listing failed")
    sizes = defaultdict(lambda: [0, 0])
    for version in json.loads(result.stdout).get("Versions", []):
        relative = version["Key"].removeprefix(base)
        folder = relative.split("/", 1)[0] if "/" in relative else "(bucket root)"
        sizes[folder][0 if version["IsLatest"] else 1] += version["Size"]

    print(f"{'Repository':<30} {'Current GiB':>12} {'Old GiB':>12} {'Total GiB':>12}")
    for folder, (current, old) in sorted(sizes.items(), key=lambda item: (-sum(item[1]), item[0])):
        print(f"{folder:<30} {current / 1024**3:>12.2f} {old / 1024**3:>12.2f} {(current + old) / 1024**3:>12.2f}")
    current = sum(size[0] for size in sizes.values())
    old = sum(size[1] for size in sizes.values())
    print(f"{'Total':<30} {current / 1024**3:>12.2f} {old / 1024**3:>12.2f} {(current + old) / 1024**3:>12.2f}")


if __name__ == "__main__":
    main()
