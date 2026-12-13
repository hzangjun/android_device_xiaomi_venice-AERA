#!/system/bin/sh
# venice 最后一轮厂商库补齐（剩下 14 个里只有这几个可能存在于厂商分区）
#   su -c sh /sdcard/Download/DSH-Go/venice-pull-libs3.sh
set -u
DEST=/sdcard/Download/DSH-Go/venice-hal/vendor/art-abi/lib64
mkdir -p "$DEST" || exit 1
got=0; miss=""
for lib in libGPMTEEC_vendor.so libapexsupport.so android.hardware.common.fmq-V1-ndk.so android.system.suspend-V1-ndk.so server_configurable_flags.so libaconfig_storage_read_api_cc.so; do
    [ -f "$DEST/$lib" ] && continue
    for d in /vendor/lib64 /odm/lib64; do
        if [ -f "$d/$lib" ]; then cp -f "$d/$lib" "$DEST/$lib" && { got=$((got+1)); echo "  + $lib"; }; break; fi
    done
    [ -f "$DEST/$lib" ] || miss="$miss $lib"
done
echo "新增 $got；未找到（系统库，正常）:$miss"
echo "库总数: $(ls "$DEST" | wc -l)"
