#!/system/bin/sh
# venice OEM HAL 取件（手机端版，用 su 直接拷，不需要 PC/adb）
#
#   su -c sh /sdcard/Download/DSH-Go/venice-pull-hal-device.sh
#
# 只读设备：把 AERA 运行时需要的 HAL 二进制复制到
#   /sdcard/Download/DSH-Go/venice-hal/vendor/art-abi/bin/<服务名>
# 之后在源码树里打包：
#   tar --owner=0 --group=0 -cf prebuilt/venice-hardware.tar -C venice-hal vendor
#   （或把目录交给 DSH 助手，让它生成 tar + json）
set -u
DEST=/sdcard/Download/DSH-Go/venice-hal/vendor/art-abi/bin
mkdir -p "$DEST" || exit 1

copy() {
    name=$1; src=$2
    if [ -f "$src" ]; then
        if cp -f "$src" "$DEST/$name"; then
            chmod 0755 "$DEST/$name"
            echo "OK   $name <- $src"
        else
            echo "FAIL $name <- $src"
        fi
    else
        echo "SKIP $name ($src 不存在)"
    fi
}

copy fingerprint       /odm/bin/hw/mfp-daemon
copy keymint           /vendor/bin/hw/android.hardware.security.onekeymint-service-qti
copy gatekeeper        /vendor/bin/hw/android.hardware.gatekeeper-rust-service-qti
copy strongbox         /odm/bin/hw/android.hardware.security.keymint-service.strongbox-thales
copy weaver            /odm/bin/hw/android.hardware.weaver-service.thales
copy secure-element    /vendor/bin/hw/android.hardware.secure_element-service.qti
copy nfc               /odm/bin/hw/android.hardware.nfc2-service-st
copy boot              /vendor/bin/hw/android.hardware.boot-service.qti
copy health            /vendor/bin/hw/android.hardware.health-service.qti
copy charger           /vendor/bin/hw/android.hardware.health-service.qti
copy supplicant        /vendor/bin/hw/wpa_supplicant
copy graphics-allocator /vendor/bin/hw/vendor.qti.hardware.display.allocator-service
copy vibrator          /odm/bin/hw/vendor.xiaomi.hardware.vibratorfeature.service
copy pd-mapper         /vendor/bin/pd-mapper
copy dspservice        /vendor/bin/dspservice
copy audioadsprpcd     /vendor/bin/audioadsprpcd

echo
echo "结果在 $DEST"
ls -l "$DEST"
echo "说明：库（lib64）没有一起拷；AERA 运行时会从设备真实的 /vendor/lib64、/odm/lib64 绑定解析。"
