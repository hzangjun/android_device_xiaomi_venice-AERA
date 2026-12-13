#!/usr/bin/env bash
# venice 的 OEM HAL 取件（在 PC 上跑，需要 adb + 已 root 的 shell）
#
#   ./tools/venice-pull-hal.sh
#
# 产物：
#   prebuilt/venice-hal/vendor/art-abi/bin/<服务名>    AERA 运行时 exec 的二进制
#   prebuilt/venice-hal/vendor/art-abi/lib64/*.so      DT_NEEDED 里落在 vendor/odm 的库
#   prebuilt/venice-hardware.tar                       打好的归档（构建时解到 recovery/root）
#   prebuilt/venice-hardware.json                      带 sha256 的清单
#
# 只读设备，不写任何分区。缺哪个二进制就跳过并提示，不中断。
set -euo pipefail

OUT=prebuilt/venice-hal
TAR=prebuilt/venice-hardware.tar
JSON=prebuilt/venice-hardware.json
SU="su -c"

# 服务名（aera-art-hal 的入参） = 设备上的绝对路径
MAP=(
  "fingerprint=/odm/bin/hw/mfp-daemon"
  "keymint=/vendor/bin/hw/android.hardware.security.onekeymint-service-qti"
  "gatekeeper=/vendor/bin/hw/android.hardware.gatekeeper-rust-service-qti"
  "strongbox=/odm/bin/hw/android.hardware.security.keymint-service.strongbox-thales"
  "weaver=/odm/bin/hw/android.hardware.weaver-service.thales"
  "secure-element=/vendor/bin/hw/android.hardware.secure_element-service.qti"
  "nfc=/odm/bin/hw/android.hardware.nfc2-service-st"
  "boot=/vendor/bin/hw/android.hardware.boot-service.qti"
  "health=/vendor/bin/hw/android.hardware.health-service.qti"
  "charger=/vendor/bin/hw/android.hardware.health-service.qti"
  "supplicant=/vendor/bin/hw/wpa_supplicant"
  "graphics-allocator=/vendor/bin/hw/vendor.qti.hardware.display.allocator-service"
  "vibrator=/odm/bin/hw/vendor.xiaomi.hardware.vibratorfeature.service"
  "pd-mapper=/vendor/bin/pd-mapper"
  "dspservice=/vendor/bin/dspservice"
  "audioadsprpcd=/vendor/bin/audioadsprpcd"
)

rm -rf "$OUT"; mkdir -p "$OUT/vendor/art-abi/bin" "$OUT/vendor/art-abi/lib64"
declare -A NEEDED=()

for entry in "${MAP[@]}"; do
  name=${entry%%=*}; src=${entry#*=}
  tmp=$(mktemp)
  if adb shell "$SU 'test -f $src'" >/dev/null 2>&1; then
    adb pull "$src" "$tmp" >/dev/null 2>&1 || { echo "跳过（pull 失败）: $src"; rm -f "$tmp"; continue; }
    install -m 0755 "$tmp" "$OUT/vendor/art-abi/bin/$name"
    echo "取到 $name <- $src"
    if command -v readelf >/dev/null 2>&1; then
      while read -r lib; do NEEDED["$lib"]=1; done < <(readelf -d "$tmp" 2>/dev/null | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p')
    fi
  else
    echo "跳过（设备上没有）: $src"
  fi
  rm -f "$tmp"
done

# 在 vendor/odm 的 lib64 里找 DT_NEEDED 的库（system 的库由系统提供，不搬）
for lib in "${!NEEDED[@]}"; do
  hit=$(adb shell "$SU 'ls /vendor/lib64/$lib /odm/lib64/$lib 2>/dev/null | head -1'" | tr -d '\r')
  [ -n "$hit" ] || continue
  adb pull "$hit" "$OUT/vendor/art-abi/lib64/$lib" >/dev/null 2>&1 && echo "  库 $lib"
done

tar --owner=0 --group=0 --numeric-owner -cf "$TAR" -C "$OUT" vendor
python3 - "$OUT" "$TAR" "$JSON" <<'PY'
import hashlib, json, os, sys, tarfile
out, tar, js = sys.argv[1], sys.argv[2], sys.argv[3]
files = []
for root, _, names in os.walk(out):
    for n in sorted(names):
        p = os.path.join(root, n)
        rel = os.path.relpath(p, out).replace(os.sep, '/')
        data = open(p, 'rb').read()
        files.append({"path": rel, "origin": "device:venice", "bytes": len(data),
                      "sha256": hashlib.sha256(data).hexdigest()})
manifest = {
    "device": "venice",
    "model": "M261DB",
    "source": "从本机 /odm/bin/hw、/vendor/bin/hw 取件（tools/venice-pull-hal.sh）",
    "archive": os.path.basename(tar),
    "archive_sha256": hashlib.sha256(open(tar, 'rb').read()).hexdigest(),
    "files": sorted(files, key=lambda x: x["path"]),
    "dt_needed_closure_complete": False,
    "runtime_verified": False,
}
open(js, 'w').write(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
print(f"{len(files)} 个文件 -> {tar} / {js}")
PY
