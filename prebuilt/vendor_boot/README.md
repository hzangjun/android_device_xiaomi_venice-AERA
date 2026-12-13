# 这里必须放 venice 自己的原厂镜像组件

一加的 `art.dtb`、`ramdisk-0.lz4`（平台片段）、`ramdisk-2.lz4`（`16K` 片段）、
`bootconfig.bin`、`header.bin`、`vbmeta.bin` 全部已删除——它们只描述一加 16 的
硬件，装到小米 18 上会直接起不来。

用设备自己当前的 `vendor_boot` 重新生成：

```bash
./tools/venice-collect.sh --dump
# 等价于：
python3 tools/venice_vendor_boot.py extract venice-dump/vendor_boot_b.img prebuilt/vendor_boot
```

生成后的文件（名字固定，脚本和 Makefile 都按这些名字取）：

| 文件 | 来源 | 说明 |
| --- | --- | --- |
| `header.bin` | 原厂 2128 字节 header | 只改 `vendor_ramdisk_size` 与片段表长度 |
| `venice.dtb` | 原厂 dtb 段 | 一字节不动 |
| `bootconfig.bin` | 原厂 bootconfig | 一字节不动（含 `androidboot.*`、`qcom*` 参数） |
| `vbmeta.bin` | 原厂 AVB 描述符 | 原样保留，不重签 |
| `ramdisk-0.lz4` | 平台片段（`type=1`, 名字空） | 原样保留 |
| `ramdisk-2.lz4` | `16K` 片段（`type=0`） | **必须保留**，小米多打的一个片段 |
| `manifest.json` | 自动生成 | 记录每个组件的 sha256、分区尺寸（134,217,728）与片段表模板 |

实测：`vendor_boot_b` 为 128 MiB（134,217,728 字节），三段片段
`''`(type1) / `recovery`(type2) / `16K`(type0)，dtb 2,057,284、bootconfig 311、vbmeta 640；
原厂 AVB 描述符哈希校验通过，用原厂 recovery 片段重新打包可逐字节还原原图。

恢复片段可用上限 86,090,942 字节（82.1 MiB），原厂只用了 28,073,971。

`recovery` 片段（`type=2`）不落在磁盘上：构建时由 AERA 的恢复 cpio 现场替换，
打包脚本会把它塞回同一偏移位置，其余片段、dtb、bootconfig、vbmeta 逐字节比对确认未变。

自检（不改分区，只比对）：

```bash
python3 tools/venice_vendor_boot.py check --components prebuilt/vendor_boot \
  venice-dump/AERA-venice-vendor_boot.img
```
