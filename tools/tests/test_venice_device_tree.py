"""venice（Xiaomi 18 / M261DB / SM8950）设备树的自检。

替代上游 art 的四个历史基线测试（它们用 `git show 947dfdc5…` 取一加的旧文件，
本仓库没有那段历史）。这里校验的是 venice 自己的不变量：

* vendor_boot 组件来自本机原厂镜像（device=venice，128 MiB，三段片段）
* 重打包只改 recovery 片段，平台片段 / 16K 片段 / dtb / bootconfig / vbmeta 不变
* 超出原厂保留预算的片段必须被拒绝
* 板级配置、fstab、运行时清单里不能残留一加的东西
"""

import hashlib
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import venice_vendor_boot as image  # noqa: E402

COMPONENTS = ROOT / "prebuilt/vendor_boot"
PARTITION_SIZE = 134217728
LZ4_MAGIC = b"\x02\x21\x4c\x18"


class VendorBootTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest = json.loads((COMPONENTS / "manifest.json").read_text(encoding="utf-8"))

    def test_manifest_identifies_the_stock_venice_image(self):
        self.assertEqual(self.manifest["device"], "venice")
        self.assertEqual(self.manifest["partition_size"], PARTITION_SIZE)
        self.assertTrue(self.manifest["source_avb_hash_verified"])
        self.assertEqual(self.manifest["dtb"], "venice.dtb")

    def test_fragment_layout_matches_the_device(self):
        fragments = [(item["name"], item["type"]) for item in self.manifest["fragments"]]
        self.assertEqual(fragments, [("", 1), ("recovery", 2), ("16K", 0)])

    def test_shipped_components_match_their_digests(self):
        for name, info in self.manifest["files"].items():
            data = (COMPONENTS / name).read_bytes()
            self.assertEqual(len(data), info["bytes"], name)
            self.assertEqual(hashlib.sha256(data).hexdigest(), info["sha256"], name)

    def test_repack_only_replaces_the_recovery_fragment(self):
        payload = LZ4_MAGIC + b"\0" * (1024 * 1024)
        packed, report = image.pack(COMPONENTS, payload)
        self.assertEqual(len(packed), PARTITION_SIZE)
        self.assertTrue(all(report["checks"].values()), report["checks"])
        fragments = {item["name"]: item for item in report["fragments"]}
        self.assertEqual(fragments[""]["bytes"], self.manifest["files"]["ramdisk-0.lz4"]["bytes"])
        self.assertEqual(fragments["16K"]["bytes"], self.manifest["files"]["ramdisk-2.lz4"]["bytes"])
        self.assertEqual(fragments["recovery"]["bytes"], len(payload))

    def test_oversized_fragment_is_rejected(self):
        ceiling = 0
        low, high = 1, PARTITION_SIZE
        while low < high - 1:
            middle = (low + high) // 2
            try:
                image.pack(COMPONENTS, LZ4_MAGIC + b"\0" * (middle - 4))
                low = middle
            except ValueError:
                high = middle
        ceiling = low
        with self.assertRaises(ValueError):
            image.pack(COMPONENTS, LZ4_MAGIC + b"\0" * ceiling)

    def test_uncompressed_fragment_is_rejected(self):
        with self.assertRaises(ValueError):
            image.pack(COMPONENTS, b"070701" + b"\0" * 4096)

    def test_tampered_dtb_is_rejected(self):
        import shutil
        import tempfile

        with tempfile.TemporaryDirectory() as work:
            copy = Path(work) / "components"
            shutil.copytree(COMPONENTS, copy)
            dtb = copy / "venice.dtb"
            data = bytearray(dtb.read_bytes())
            data[0] ^= 0xFF
            dtb.write_bytes(bytes(data))
            with self.assertRaises(ValueError):
                image.pack(copy, LZ4_MAGIC + b"\0" * 4096)


class BoardConfigTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.board = (ROOT / "BoardConfig.mk").read_text(encoding="utf-8")
        cls.product = (ROOT / "aera_venice.mk").read_text(encoding="utf-8")
        cls.fstab = (ROOT / "recovery.fstab").read_text(encoding="utf-8")

    def test_partition_sizes_match_the_device(self):
        self.assertIn("BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 134217728", self.board)
        self.assertIn("BOARD_SUPER_PARTITION_SIZE := 18790481920", self.board)

    def test_recovery_lives_in_the_vendor_boot_fragment(self):
        self.assertIn("BOARD_INCLUDE_RECOVERY_RAMDISK_IN_VENDOR_BOOT := true", self.board)
        self.assertIn("BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true", self.board)
        self.assertIn("AERA_VENDOR_BOOT_RECOVERY := 1", self.product)

    def test_hardware_values_come_from_this_device(self):
        self.assertIn("TARGET_BOARD_PLATFORM_GPU := qcom-adreno845", self.board)
        self.assertIn('AERA_CUSTOM_CPU_TEMP_PATH := "/sys/class/thermal/thermal_zone19/temp"', self.board)
        self.assertIn("AERA_MAX_BRIGHTNESS := 16383", self.board)
        self.assertIn("AERA_SCREEN_H := 2436", self.product)
        self.assertIn("goodix_core_9926.ko", self.board)
        self.assertIn("qca_cld3_fig_v2.ko", self.board)

    def test_no_oneplus_leftovers(self):
        for name, text in (("BoardConfig.mk", self.board), ("aera_venice.mk", self.product),
                           ("recovery.fstab", self.fstab)):
            for token in ("oplus_hbp", "my_bigball", "my_heytap", "oneplus/art"):
                self.assertNotIn(token, text, f"{token} 还在 {name} 里")

    def test_fstab_matches_this_device(self):
        self.assertIn("mi_ext", self.fstab)
        self.assertIn("/dev/block/by-name/mipatch", self.fstab)
        self.assertIn("/mnt/vendor/persist", self.fstab)
        self.assertNotIn("my_product", self.fstab)


class RuntimeConfigTests(unittest.TestCase):
    def test_runtime_manifest_is_venice(self):
        data = json.loads((ROOT / "recovery/root/vendor/etc/aera-runtime.json").read_text(encoding="utf-8"))
        self.assertEqual(data["name"], "venice")
        self.assertNotIn("oplus", json.dumps(data))

    def test_charger_uses_the_qti_health_hal(self):
        text = (ROOT / "recovery/root/vendor/etc/aera-runtime.json").read_text(encoding="utf-8")
        self.assertIn("android.hardware.health-service.qti", text)

    def test_touch_uses_the_driver_interface(self):
        rc = (ROOT / "recovery/root/init.recovery.qcom.rc").read_text(encoding="utf-8")
        script = (ROOT / "recovery/root/system/bin/aera-touch-input").read_text(encoding="utf-8")
        self.assertIn("start aera-touch-input", rc)
        self.assertNotIn("start vendor.touch-aidl-2", rc)
        self.assertIn("enable_touch_raw", script)


class HardwareArchiveTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.path = ROOT / "prebuilt/venice-hardware.json"
        cls.manifest = json.loads(cls.path.read_text(encoding="utf-8")) if cls.path.exists() else None

    def test_archive_digest(self):
        if self.manifest is None:
            self.skipTest("没有 prebuilt/venice-hardware.json（未取件）")
        archive = ROOT / "prebuilt" / self.manifest["archive"]
        self.assertEqual(hashlib.sha256(archive.read_bytes()).hexdigest(),
                         self.manifest["archive_sha256"])

    def test_extracted_payload_matches(self):
        if self.manifest is None:
            self.skipTest("没有 prebuilt/venice-hardware.json（未取件）")
        for entry in self.manifest["files"]:
            path = ROOT / "recovery/root" / entry["path"]
            self.assertTrue(path.is_file(), entry["path"])
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(), entry["sha256"], entry["path"])

    def test_hal_binaries_are_executable(self):
        if self.manifest is None:
            self.skipTest("没有 prebuilt/venice-hardware.json（未取件）")
        for entry in self.manifest["files"]:
            if entry["path"].startswith("vendor/art-abi/bin/"):
                path = ROOT / "recovery/root" / entry["path"]
                self.assertTrue(path.stat().st_mode & 0o111, entry["path"])


if __name__ == "__main__":
    unittest.main()
