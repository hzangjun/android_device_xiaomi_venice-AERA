#!/usr/bin/env bash
# venice（Xiaomi 18 / M261DB / SM8950）适配数据采集 + vendor_boot 导出
#
# 在 PC 上跑（需要 adb、已授权 root，或 KernelSU 已给 shell 授权）：
#   ./tools/venice-collect.sh            # 只采集参数
#   ./tools/venice-collect.sh --dump     # 额外导出当前槽 vendor_boot 到 ./venice-dump/
#
# 全程只读，不写设备分区。导出的 vendor_boot 绝不会被改写。
set -euo pipefail

OUT=${OUT:-./venice-dump}
mkdir -p "$OUT"
SU="su -c"

say() { printf '\n=== %s ===\n' "$*"; }
sh_() { adb shell "$@" 2>/dev/null || true; }
root_() { adb shell "$SU '$*'" 2>/dev/null || true; }

say "基本信息"
for p in ro.product.device ro.product.model ro.board.platform ro.boot.hardware \
         ro.soc.model ro.vendor.qti.soc_name ro.mi.os.version.incremental \
         ro.build.version.sdk ro.boot.slot_suffix ro.boot.dynamic_partitions; do
  printf '%s=%s\n' "$p" "$(sh_ getprop $p | tr -d '\r')"
done | tee "$OUT/props.txt"

say "屏幕 / 亮度 / 手电筒 / 温度 / 触摸 / GPU"
{
  echo "## wm"; sh_ wm size; sh_ wm density
  echo "## backlight"; sh_ 'ls /sys/class/backlight; for f in /sys/class/backlight/*/max_brightness; do echo $f=$(cat $f); done'
  echo "## leds";      sh_ 'ls /sys/class/leds | grep -i flash'
  echo "## thermal";   sh_ 'for z in /sys/class/thermal/thermal_zone*; do echo $z $(cat $z/type); done | grep -iE "cpu|gpu|batt"'
  echo "## touch";     sh_ 'ls /sys/class/touch; ls /sys/class/touch/touch_dev 2>/dev/null | head -30'
  echo "## input";     sh_ 'dumpsys input | grep -iE "Touch_Input|goodix|xiaomi_touch" | head'
  echo "## gpu";       sh_ 'cat /sys/class/kgsl/kgsl-3d0/gpu_model; cat /sys/class/kgsl/kgsl-3d0/gpuclk 2>/dev/null'
} | tee "$OUT/hardware.txt"

say "分区尺寸（给 BoardConfig 用）"
{
  root_ 'for b in vendor_boot super boot init_boot dtbo vbmeta metadata userdata; do for s in "" _a _b; do d=/dev/block/by-name/$b$s; [ -e $d ] && echo "$b$s $(blockdev --getsize64 $d)"; done; done'
} | tee "$OUT/partitions.txt"

say "分区表（确认没有 recovery 分区）"
root_ 'ls /dev/block/by-name' | tee "$OUT/by-name.txt"

say "内核模块（给 AERA_LOAD_VENDOR_MODULES / AERA_POST_DECRYPT_MODULES 用）"
{
  for d in /vendor_dlkm/lib/modules /vendor/lib/modules /system_dlkm/lib/modules; do
    echo "## $d"; root_ "ls $d 2>/dev/null"
  done
  echo "## lsmod"; root_ 'lsmod'
  echo "## modules.load(vendor_boot)"
  root_ 'ls /vendor/lib/modules/*/modules.load 2>/dev/null; cat /vendor_dlkm/etc/modules.load 2>/dev/null | head -50'
} | tee "$OUT/modules.txt"

if [ "${1:-}" = "--dump" ]; then
  slot=$(sh_ getprop ro.boot.slot_suffix | tr -d '\r')
  [ -n "$slot" ] || { echo "拿不到 ro.boot.slot_suffix"; exit 1; }
  say "导出 vendor_boot$slot"
  root_ "dd if=/dev/block/by-name/vendor_boot$slot of=/data/local/tmp/vendor_boot$slot.img bs=4M"
  adb pull "/data/local/tmp/vendor_boot$slot.img" "$OUT/vendor_boot$slot.img"
  root_ "rm -f /data/local/tmp/vendor_boot$slot.img"
  sha256sum "$OUT/vendor_boot$slot.img" | tee "$OUT/vendor_boot$slot.sha256"

  say "解出 prebuilt/vendor_boot/ 组件"
  python3 tools/venice_vendor_boot.py extract "$OUT/vendor_boot$slot.img" prebuilt/vendor_boot \
    | tee "$OUT/vendor_boot-components.json"
  ls -l prebuilt/vendor_boot
fi

say "完成。产物在 $OUT"
echo "下一步："
echo "  1) 把 partitions.txt 里的 vendor_boot 尺寸填进 BoardConfig.mk 的 BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE"
echo "  2) 用 modules.txt 里的真实文件名替换 BoardConfig.mk 的模块清单"
echo "  3) --dump 生成的 prebuilt/vendor_boot/ 直接可以进构建"
