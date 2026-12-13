#!/system/bin/sh
# venice HAL 的一级依赖库取件（在 venice-pull-hal-device.sh 之后运行）
#
#   su -c sh /sdcard/Download/DSH-Go/venice-pull-libs.sh
#
# 只从 /vendor/lib64、/odm/lib64 取（系统库由 AOSP 提供，不搬）。
set -u
DEST=/sdcard/Download/DSH-Go/venice-hal/vendor/art-abi/lib64
mkdir -p "$DEST" || exit 1
got=0; miss=0
for lib in \
    android.frameworks.sensorservice-V1-ndk.so android.hardware.biometrics.common-V4-ndk.so android.hardware.biometrics.common.thread.so android.hardware.biometrics.common.util.so android.hardware.biometrics.fingerprint-V4-ndk.so android.hardware.boot-V1-ndk.so android.hardware.graphics.allocator-V2-ndk.so android.hardware.graphics.mapper@2.1.so android.hardware.graphics.mapper@3.0.so android.hardware.graphics.mapper@4.0.so android.hardware.health-V5-ndk.so android.hardware.secure_element-V1-ndk.so android.hardware.security.keymint-V4-ndk.so android.hardware.security.rkp-V3-ndk.so android.hardware.security.sharedsecret-V1-ndk.so android.hardware.vibrator-V2-ndk.so android.hardware.weaver-V2-ndk.so android.hardware.wifi.supplicant-V5-ndk.so android.se.omapi-V1-ndk.so android.system.keystore2-V1-ndk.so com.fingerprints.fpc.extension-V1-ndk.so ese_weaver_thales.so libEseUtils.so libGPQeSE.so libQSEEComAPI.so lib_android_keymaster_keymint_utils_V4.so libavservices_minijail.so libbase.so libbinder.so libbinder_ndk.so libboot_control_qti.so libc++.so libc.so libcert_parse.wpa_s.so libcppbor_external.so libcrypto.so libcutils.so libdl.so libdmabufheap.so libgpt_utils.so libgralloc.qti.so libgralloccore.so libgralloctypes.so libgrallocutils.so \
    libhardware.so libhidlbase.so libjc_keymint-thales.so libjc_keymint_transport-thales.so libjson.so libjsoncpp.so libkeymaster_portable.so libkeystore-engine-wifi-hidl.so liblog.so libm.so libmapperutils.so libminkdescriptor.so libmisight.so libnl.so libpng.so libqmi_cci.so libqmi_common_so.so libqmi_csi.so libqmi_encdec.so libssl.so libstagefright_foundation.so libteecli.so libtinyalsa.so libutils.so libutilscallstack.so libvndksupport.so libxml2.so nfc_nci.st21nfc.st.so vendor.hardware.vibratorCL.impl.so vendor.hardware.vibratorfeature.IVibratorExt-V1-ndk.so vendor.qti.hardware.display.mapper@3.0.so vendor.qti.hardware.display.mapper@4.0.so vendor.qti.hardware.display.mapperextensions@1.0.so vendor.qti.hardware.display.mapperextensions@1.1.so vendor.qti.hardware.display.mapperextensions@1.2.so vendor.qti.hardware.display.mapperextensions@1.3.so vendor.qti.hardware.dsp-V1-ndk.so vendor.qti.hardware.fingerprint-V1-ndk.so vendor.qti.hardware.wifi.supplicant-V1-ndk.so vendor.xiaomi.hardware.fingerprintextension-V1-ndk.so vendor.xiaomi.hardware.fx.tunnel-V1-ndk.so vendor.xiaomi.hardware.miauthsecretd-V1-ndk.so vendor.xiaomi.hardware.wifi.supplicant-V1-ndk.so vendor.xiaomi.hw.touchfeature-V1-ndk.so

do
    for d in /vendor/lib64 /odm/lib64; do
        if [ -f "$d/$lib" ]; then
            cp -f "$d/$lib" "$DEST/$lib" && got=$((got+1))
            break
        fi
    done
    [ -f "$DEST/$lib" ] || miss=$((miss+1))
done
echo "取到 $got 个，未找到 $miss 个（系统库缺属正常）"
ls "$DEST" | wc -l
