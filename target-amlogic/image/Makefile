# SPDX-License-Identifier: GPL-2.0-only

include $(TOPDIR)/rules.mk
include $(INCLUDE_DIR)/image.mk

FAT_BLOCK_SIZE=1024
FAT_BLOCKS=$(shell echo $$(($(CONFIG_TARGET_KERNEL_PARTSIZE)*1024*1024/$(FAT_BLOCK_SIZE))))

define Build/boot-script
	mkimage -A arm -O linux -T script -C none -a 0 -e 0 -n "boot.scr" -d ws1508.bootscript $(KDIR)/boot.scr
endef

define Build/emmc-common
	$(RM) -f $@.boot
	mkfs.fat -F 16 -n BOOT -C $@.boot $(FAT_BLOCKS)

	mkdir -p $(KDIR)/boot.fat

	$(CP) $(KDIR)/boot.scr $(KDIR)/boot.fat/boot.scr
	mcopy -i $@.boot $(KDIR)/boot.scr ::boot.scr

	$(CP) $(IMAGE_KERNEL) $(KDIR)/boot.fat/uImage
	mcopy -i $@.boot $(KDIR)/boot.fat/uImage ::uImage

	$(CP) $(DEVICE_DTS_DIR)/$(firstword $(DEVICE_DTS)).dtb $(KDIR)/boot.fat/ws1508.dtb
	mcopy -i $@.boot $(KDIR)/boot.fat/ws1508.dtb ::ws1508.dtb

	$(RM) -rf $(KDIR)/boot.fat

	./gen_aml_emmc_img.sh $@ $@.boot $(IMAGE_ROOTFS) \
		$(CONFIG_TARGET_KERNEL_PARTSIZE) $(CONFIG_TARGET_ROOTFS_PARTSIZE)
endef

include $(SUBTARGET).mk

$(eval $(call BuildImage))
