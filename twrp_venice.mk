$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)


$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)


$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/compression.mk)


$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)


$(call inherit-product, vendor/twrp/config/common.mk)


$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)



$(call inherit-product, device/xiaomi/venice/device.mk)

PRODUCT_DEVICE := venice
PRODUCT_NAME := twrp_venice
PRODUCT_BRAND := xiaomi
PRODUCT_MODEL := Xiaomi 18
PRODUCT_MANUFACTURER := xiaomi

PRODUCT_GMS_CLIENTID_BASE := android-xiaomi

PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="venice-user 17 OS4.0.6.0.XEQCNXM 1795692043056 release-keys"

BUILD_FINGERPRINT := Xiaomi/venice/venice:17/OS4.0.6.0.XEQCNXM/OS4.0.6.0:user/release-keys

PRODUCT_BUILD_BOOT_IMAGE := false
PRODUCT_BUILD_INIT_BOOT_IMAGE := false


AERA_STATUS_ICONS_ALIGN := center
