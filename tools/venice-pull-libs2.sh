#!/system/bin/sh
# venice 二级依赖库取件（显式名单，不依赖 linker64 --list）
#
#   su -c sh /sdcard/Download/DSH-Go/venice-pull-libs2.sh
#
# 只从 /vendor/lib64、/odm/lib64 复制；系统库（/system/lib64）不搬。
set -u
DEST=/sdcard/Download/DSH-Go/venice-hal/vendor/art-abi/lib64
mkdir -p "$DEST" || exit 1

echo "== 探针 =="
ls -l /vendor/lib64/libGPTEE_vendor.so /odm/lib64/libGPTEE_vendor.so 2>&1 | head -4
LD_LIBRARY_PATH=/vendor/lib64:/odm/lib64:/system/lib64 /system/bin/linker64 --list \
    /sdcard/Download/DSH-Go/venice-hal/vendor/art-abi/bin/boot 2>&1 | head -5

echo
echo "== 取件 =="
got=0; miss=""
for lib in android.hardware.common-V2-ndk.so android.hardware.graphics.common-V7-ndk.so android.hardware.graphics.common@1.0.so android.hardware.graphics.common@1.1.so android.hardware.graphics.common@1.2.so android.hardware.graphics.mapper@2.0.so android.hardware.keymaster-V4-ndk.so android.hardware.secure_element@1.0.so android.hardware.security.keymint-V1-ndk.so android.hardware.security.secureclock-V1-ndk.so android.hardware.sensors-V3-ndk.so android.hardware.wifi.common-V2-ndk.so libGPTEE_vendor.so libQSEEComAPI_compat.so libapexsupport.so libcppbor.so libcppcose_rkp.so libfdwrapper_vendor.so libhardware_legacy.so libhwbinder.so libion.so libjc_weaver_transport.so libkeymaster_messages.so libminijail.so libqcbor.so libsoft_attestation_cert.so libunwindstack.so libvmmem.so libz.so vendor.xiaomi.hardware.aidl.mtdservice-V1-ndk.so libEseUtils.so; do
    if [ -f "$DEST/$lib" ]; then continue; fi
    for d in /vendor/lib64 /odm/lib64 /vendor/lib64/hw /odm/lib64/hw; do
        if [ -f "$d/$lib" ]; then
            cp -f "$d/$lib" "$DEST/$lib" && { got=$((got+1)); echo "  + $lib"; }
            break
        fi
    done
    [ -f "$DEST/$lib" ] || miss="$miss $lib"
done

echo
echo "新增 $got 个；未找到（多为系统库）:$miss"
echo "库总数: $(ls "$DEST" | wc -l)"
