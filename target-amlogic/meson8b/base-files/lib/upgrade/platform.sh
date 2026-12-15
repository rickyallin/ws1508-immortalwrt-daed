# SPDX-License-Identifier: GPL-2.0-or-later

RAMFS_COPY_BIN='fw_printenv fw_setenv'
RAMFS_COPY_DATA='/etc/fw_env.config /var/lock/fw_printenv.lock'
REQUIRE_IMAGE_METADATA=0

platform_check_image() {
	return 0
}

platform_do_upgrade() {
	default_do_upgrade "$1"
}
