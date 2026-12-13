"""venice：vendor ramdisk 压缩配方与恢复片段打包路径的静态校验。

上游 art 用 make 模拟验证；这里不需要 GNU Make，直接校验关键片段是否在位。
"""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class VendorRamdiskCompressionTests(unittest.TestCase):
    def test_patch_keeps_the_target_specific_packer(self):
        source = (ROOT / "tools/patch_art_core.py").read_text(encoding="utf-8")
        self.assertIn("$$(MKBOOTFS) -d $(TARGET_OUT) $(2)", source)

    def test_extreme_compression_uses_our_packer(self):
        recipe = (ROOT / "vendor_boot.mk").read_text(encoding="utf-8")
        self.assertIn("AERA_USE_EXTREME_COMPRESSION", recipe)
        self.assertIn("pack_ramdisk.py", recipe)
        self.assertIn("recovery.cpio", recipe)

    def test_board_points_at_the_custom_bootimg_recipe(self):
        board = (ROOT / "BoardConfig.mk").read_text(encoding="utf-8")
        self.assertIn("BOARD_CUSTOM_BOOTIMG_MK := $(DEVICE_PATH)/vendor_boot.mk", board)
        self.assertIn("BOARD_RAMDISK_USE_LZ4 := true", board)


if __name__ == "__main__":
    unittest.main()
