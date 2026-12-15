define Device/Default
  FILESYSTEMS := ext4
  IMAGES := emmc.img$(if $(CONFIG_TARGET_IMAGES_GZIP),.gz)
  DEVICE_DTS_DIR := $(DTS_DIR)/amlogic
  KERNEL_DEPENDS = $$(wildcard $(DEVICE_DTS_DIR)/$$(DEVICE_DTS).dts)
  KERNEL_LOADADDR := 0x00208000
  KERNEL_NAME := Image
  KERNEL := kernel-bin | uImage none
  PROFILES = Default $$(DEVICE_NAME)
endef

define Device/thunder-ws1508
  DEVICE_VENDOR := Xunlei
  DEVICE_MODEL := WS1508 (Zhuanqianbao Pro)
  DEVICE_DTS := meson8b-ws1508
  DEVICE_TITLE := Xunlei WS1508 (Amlogic S805)
  KERNEL_LOADADDR := 0x00208000
  IMAGE/emmc.img := boot-script | emmc-common $$(DEVICE_NAME)
  IMAGE/emmc.img.gz := $$(IMAGE/emmc.img) | gzip
endef
TARGET_DEVICES += thunder-ws1508
