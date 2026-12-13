#!/usr/bin/env python3
"""把 prebuilt/venice-hardware.tar 解进 recovery/root（venice 版 prepare 步骤）。

一加的 prepare_art_hardware.py 读的是被拆成三段的 art-hardware.tar.part*；
venice 只要一段归档，其余逻辑一致：校验每个成员的路径与 sha256，
把 vendor/art-abi/bin 与 vendor/bin 下的文件补成 0755。
"""
import argparse
import hashlib
import io
import json
import tarfile
from pathlib import Path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("device_tree", type=Path)
    args = parser.parse_args()
    tree = args.device_tree.resolve()
    manifest = json.loads((tree / "prebuilt/venice-hardware.json").read_text(encoding="utf-8"))
    if manifest.get("device") != "venice":
        raise SystemExit("硬件归档不是 venice 的")
    archive = tree / "prebuilt" / manifest["archive"]
    payload = archive.read_bytes()
    if hashlib.sha256(payload).hexdigest() != manifest["archive_sha256"]:
        raise SystemExit("硬件归档摘要不匹配")
    destination = tree / "recovery/root"
    destination.mkdir(parents=True, exist_ok=True)
    with tarfile.open(fileobj=io.BytesIO(payload)) as source:
        for entry in source.getmembers():
            target = destination / entry.name
            if not (entry.isfile() or entry.isdir()) or not (entry.name == "vendor" or entry.name.startswith("vendor/")) \
                    or destination.resolve() not in target.resolve().parents:
                raise SystemExit("归档里有不安全的成员: " + entry.name)
        source.extractall(destination, filter="data")
    for entry in manifest["files"]:
        payload = destination / entry["path"]
        if hashlib.sha256(payload.read_bytes()).hexdigest() != entry["sha256"]:
            raise SystemExit("硬件文件摘要不匹配: " + entry["path"])
        if entry["path"].startswith(("vendor/art-abi/bin/", "vendor/bin/")):
            payload.chmod(0o755)
    print(f"venice 硬件归档已解出 {len(manifest['files'])} 个文件")


if __name__ == "__main__":
    main()
