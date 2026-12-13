# venice 适配说明（Xiaomi 18 / M261DB / SM8950）

派生自 [cvhhji/android_device_oneplus_art-AERA](https://github.com/cvhhji/android_device_oneplus_art-AERA)。
本机：`venice`、SM8950（`ro.vendor.qti.soc_name=pebble`）、Android 17 / OS4.0.6.0.XEQCNXM、
A/B、当前槽 `_b`、**没有独立 recovery 分区**，恢复内容是 `vendor_boot` 里 `type=2` 的 `recovery` 片段。

## 实机验证过的部分

| 项 | 结果 |
| --- | --- |
| `vendor_boot_b.img` | 134,217,728 字节（128 MiB），header v4 / page 4096 / header_size 2128 |
| 片段 | `''` type1 22,352,286 ／ `recovery` type2 28,073,971 ／ `16K` type0 23,697,828 |
| dtb / bootconfig / vbmeta | 2,057,284 ／ 311 ／ 640，原厂 AVB 哈希校验通过 |
| 往返测试 | 用原厂 recovery 片段重新打包 → **输出与原厂镜像逐字节一致** |
| 恢复片段容量 | 上限 86,090,942（82.1 MiB）；原厂只用 28 MB |

`prebuilt/vendor_boot/` 全部由本机镜像生成，没有一加的东西。

## 按 venice-hal.txt / venice-probe.txt 回填的值

| 参数 | 值 |
| --- | --- |
| `BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE` | 134217728 |
| `BOARD_SUPER_PARTITION_SIZE` / `_DYNAMIC_PARTITIONS_SIZE` | 18790481920 / 18786287616 |
| 逻辑分区 | `system system_ext product vendor odm vendor_dlkm system_dlkm mi_ext mi_product`（无 `my_*`；另有物理 `cust`） |
| GPU | **Adreno 845**（`kgsl-3d0/gpu_model`） |
| 屏幕 | 1120×2436 / 480dpi，`AERA_SCREEN_H := 2436` |
| 亮度 | 上限 **16383**，默认 8191（原厂 recovery 只写 200，很暗） |
| CPU 温度 | `thermal_zone19`（cpu-0-0） |
| 手电筒 | `/sys/class/leds/white:flash-1` |
| 触控 | `goodix_core_9926` + `xiaomi_touch` + `smp2p`；**驱动直报**：`aera-touch-input` 写 `enable_touch_raw=0`，不启一加 `vendor.touch-aidl-2` |
| WLAN | `qca_cld3_fig_v2`（`wcn_name=fig`）+ `cnss2` / `cnss_prealloc` / `cnss_utils` / `cnss_nl` / `cfg80211` |
| 指纹 | `mi_fp`，HAL 是 `/odm/bin/hw/mfp-daemon` |
| 充电 / 振动 | `qti_battery_charger` / `qcom-hv-haptics`；充电动画用 QTI health HAL 的 `--charger` |
| 音频 | Qualcomm 通用 dlkm + `tfa98xx_dlkm` + `cs35l43_dlkm` + `audpkt_ion_dlkm` |
| recovery.fstab | 按原厂 fstab + 实测 by-name 重写（`mi_ext`、`mipatch`、`rescue`→`/cache`、`fileencryption=ice,wrappedkey`） |

## HAL 这一层怎么解决

art 的做法是把一加 OEM HAL 二进制预先放进 `prebuilt/art-hardware.tar.part*`，
构建时解成 `/vendor/art-abi/bin/<service>`，`aera-art-hal` 再用 `linker64` 起它。
venice 沿用同一条路，但归档要由你自己的机器生成（`tools/venice-pull-hal.sh`）：

| art-abi 名 | venice 上的来源 |
| --- | --- |
| `fingerprint` | `/odm/bin/hw/mfp-daemon` |
| `keymint` | `/vendor/bin/hw/android.hardware.security.onekeymint-service-qti` |
| `gatekeeper` | `/vendor/bin/hw/android.hardware.gatekeeper-rust-service-qti` |
| `strongbox` | `/odm/bin/hw/android.hardware.security.keymint-service.strongbox-thales` |
| `weaver` | `/odm/bin/hw/android.hardware.weaver-service.thales` |
| `secure-element` | `/vendor/bin/hw/android.hardware.secure_element-service.qti` |
| `nfc` | `/odm/bin/hw/android.hardware.nfc2-service-st` |
| `boot` | `/vendor/bin/hw/android.hardware.boot-service.qti` |
| `health` / `charger` | `/vendor/bin/hw/android.hardware.health-service.qti`（`--charger`） |
| `supplicant` | `/vendor/bin/hw/wpa_supplicant` |
| `graphics-allocator` | `/vendor/bin/hw/vendor.qti.hardware.display.allocator-service` |
| `vibrator` | `/odm/bin/hw/vendor.xiaomi.hardware.vibratorfeature.service` |
| `pd-mapper` / `dspservice` / `audioadsprpcd` | `/vendor/bin/{pd-mapper,dspservice,audioadsprpcd}` |

**已生成**：`prebuilt/venice-hardware.tar`（27.3 MiB：16 个 HAL + 116 个厂商库，逐文件 sha256）
和 `prebuilt/venice-hardware.json`；`python3 tools/prepare_venice_hardware.py .` 解到
`recovery/root/vendor/art-abi/{bin,lib64}`（共 97 个文件，bin 补 0755，改一个字节会被摘要拒绝）。

闭包已补齐（三轮显式名单取件）。剩余 9 个未搬的库全部由 AOSP recovery 的 `/system/lib64` 提供：
`libc libm libdl liblog libcap liblzma libbinder_ndk libvndksupport libapexsupport`。

体积影响：`art-abi` 在恢复 ramdisk 里占 28 MiB 未压缩（zlib 估算压后约 10 MiB）。venice 的恢复片段预算是 82.1 MiB
（压缩后），`AERA_USE_EXTREME_COMPRESSION=1` 已开；超了 `venice_vendor_boot.py pack`
会直接报「超出原厂保留预算」，不会出半成品镜像。

`aera-runtime.json` 已改成 venice：`name=venice`，一加的
`vendor.oplus.hardware.charger-V*`、`libGaiaClient_vnd`、`libopluspal.so`、
`uff_*` 指纹固件全部去掉，音频 sku 目录改成 `sku_*` 通配，充电动画指向 QTI health HAL。

## 构建

```bash
rsync -a device-xiaomi-venice-AERA/ $AERA_ROOT/device/xiaomi/venice/
cd $AERA_ROOT && source build/envsetup.sh && lunch twrp_venice-bp2a-eng
mka vendorbootimage
python3 device/xiaomi/venice/tools/venice_vendor_boot.py check \
  --components device/xiaomi/venice/prebuilt/vendor_boot \
  out/target/product/venice/vendor_boot.img
```

`check` 必须全 `true`：`dtb_unchanged`、`bootconfig_unchanged`、`16K` 片段 `unchanged`、
`aera_ramdisk_matches_build`。CI 把 `GITEE_REPOSITORY` 改成自己的仓库，推 `aera-venice-17.0`。

## 刷入与回滚

```bash
slot=$(adb shell getprop ro.boot.slot_suffix | tr -d '\r')   # 本机 _b
adb shell su -c "dd if=/dev/block/by-name/vendor_boot$slot of=/sdcard/venice-stock-vendor_boot.img"
adb pull /sdcard/venice-stock-vendor_boot.img                # 先备份

adb reboot bootloader
fastboot flash vendor_boot${slot} AERA-venice-17.0-vendor_boot.img
fastboot reboot recovery

# 回滚
fastboot flash vendor_boot${slot} venice-stock-vendor_boot.img
```

AVB 保留原厂 vbmeta 不重签（同上游 art）。被引导器拒绝时：
`fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img`，
或用 avbtool 自签（`--partition_size 134217728`）。

## 还没验证的

- 这棵树没实编过（无 AOSP 源码）；vendor_boot 组包链路是拿你机器的镜像逐字节验证的，
  HAL 归档的解包/校验链路在本地用假数据验过（含篡改拒绝）。
- 16 个 HAL 的启动顺序、seccomp、selinux 标签还没实机验证；缺 `libapexsupport.so`
  一类系统库属正常，别去设备上硬找。
- 无 `venice-hardware.tar` 时恢复里没有 OEM HAL：触摸（驱动直报）、显示（AERA 自带）、
  分区挂载、adb/MTP 可用；解密、指纹、NFC、充电动画、振动依赖 HAL 归档。
- 指纹设备节点（art 写 `/dev/fingerprint_dev`）需要按 `mi_fp` 实际节点再核；
  `aera-fingerprint-prepare` 里的一加 HBM 节点已自动跳过（`[ -e ]` 守卫）。
