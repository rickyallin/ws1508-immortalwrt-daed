# SPDX-License-Identifier: GPL-2.0-only

include $(TOPDIR)/rules.mk

BOARD:=amlogic
BOARDNAME:=Amlogic Meson family
FEATURES:=boot-part ext4 usb fpu legacy-sdcard squashfs usbgadget gpio
SUBTARGETS:=meson8b

KERNEL_PATCHVER:=6.6

define Target/Description
	Build firmware image for Amlogic Meson8b (S805) devices including Xunlei WS1508.
endef

include $(INCLUDE_DIR)/target.mk

DEFAULT_PACKAGES += \
	e2fsprogs \
	resize2fs \
	partx-utils \
	parted \
	losetup \
	autocore

KERNELNAME:=Image dtbs

$(eval $(call BuildTarget))
