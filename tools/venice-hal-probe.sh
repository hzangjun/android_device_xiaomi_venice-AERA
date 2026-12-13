#!/system/bin/sh
# venice HAL / ODM 采集（给 aera-runtime.json 用）
# 用法：su -c sh /sdcard/Download/DSH-Go/venice-hal-probe.sh
# 只读，不写任何分区。结果写到 /sdcard/Download/DSH-Go/venice-hal.txt
OUT=/sdcard/Download/DSH-Go/venice-hal.txt
exec 3>&1 1>>"$OUT" 2>&1
echo "# 采集时间: $(date)"

echo "===== 1. HAL 服务二进制 ====="
for d in /odm/bin/hw /vendor/bin/hw; do
    echo "-- $d"
    ls -l "$d" 2>/dev/null | sed 's/  */ /g'
done

echo
echo "===== 2. VINTF 清单里的 HAL 名称 ====="
for f in /odm/etc/vintf/manifest.xml /vendor/etc/vintf/manifest.xml; do
    echo "-- $f"
    [ -f "$f" ] && grep -oE "<(name|fqname|version)>[^<]+" "$f" | sort -u | head -120
done

echo
echo "===== 3. init 服务定义（充电/指纹/触控/振动/健康） ====="
grep -lE "charger|fingerprint|touch|vibrat|health" /vendor/etc/init/*.rc /odm/etc/init/*.rc 2>/dev/null | while read -r f; do
    echo "-- $f"
    grep -E "^service |^    interface " "$f" | head -12
done

echo
echo "===== 4. GPU ====="
cat /sys/class/kgsl/kgsl-3d0/gpu_model 2>/dev/null
cat /sys/class/kgsl/kgsl-3d0/gpu_available_frequencies 2>/dev/null | head -1

echo
echo "===== 5. 热区（找 CPU/GPU/BATT） ====="
for z in /sys/class/thermal/thermal_zone*; do
    [ -r "$z/type" ] && echo "$z $(cat $z/type)"
done | grep -iE "cpu|gpu|batt|skin" 

echo
echo "===== 6. LED / 手电筒 ====="
ls /sys/class/leds 2>/dev/null

echo
echo "===== 7. 逻辑分区（super 里的） ====="
ls -l /dev/block/mapper 2>/dev/null | sed 's/  */ /g'

echo
echo "===== 8. 分区字节数 ====="
for b in super metadata persist rescue mipatch userdata vendor_boot_b boot_b dtbo_b; do
    d=/dev/block/by-name/$b
    [ -e "$d" ] && echo "$b = $(blockdev --getsize64 $d 2>/dev/null)"
done

echo
echo "===== 9. 关键的 ko 文件名（含路径） ====="
for d in /vendor_dlkm/lib/modules /vendor/lib/modules /system_dlkm/lib/modules; do
    ls "$d" 2>/dev/null | grep -iE "fp|finger|touch|chg|charger|haptic|nfc|kgsl|panel" | sed "s|^|$d/|"
done

echo
echo "===== 10. 指纹/触控/充电 sysfs ====="
ls /sys/class/touch/touch_dev 2>/dev/null | head -40
ls -d /sys/class/qcom-haptics 2>/dev/null
ls /sys/class/power_supply 2>/dev/null
echo "# 完成: $OUT"
