#!/bin/sh
# Smart first-boot rootfs expander for WS1508
# Automatically expands either internal eMMC (/dev/mmcblk1p2) or USB boot drive (/dev/sda2)

LOG="/tmp/ws1508-resize.log"
exec >"$LOG" 2>&1

ROOT_DEV=""
for arg in $(cat /proc/cmdline); do
	case "$arg" in
		root=/dev/*)
			ROOT_DEV="${arg#root=}"
			;;
	esac
done

if [ -z "$ROOT_DEV" ] || [ ! -b "$ROOT_DEV" ]; then
	echo "Root block device not found ($ROOT_DEV), skipping resize."
	rm -f /root/resize.sh
	exit 0
fi

case "$ROOT_DEV" in
	/dev/mmcblk*p*)
		DISK_DEV="${ROOT_DEV%p*}"
		PART_NUM="${ROOT_DEV##*p}"
		;;
	/dev/sd[a-z][0-9]*)
		DISK_DEV="$(echo "$ROOT_DEV" | sed 's/[0-9]*$//')"
		PART_NUM="$(echo "$ROOT_DEV" | sed 's/^[^0-9]*//')"
		;;
	*)
		echo "Unsupported root device layout: $ROOT_DEV"
		rm -f /root/resize.sh
		exit 0
		;;
esac

echo "Detected ROOT_DEV=$ROOT_DEV DISK_DEV=$DISK_DEV PART_NUM=$PART_NUM"

# Check whether disk has > 64MB unallocated space after partition 2
DISK_NAME="$(basename "$DISK_DEV")"
PART_NAME="$(basename "$ROOT_DEV")"
DISK_SECTORS="$(cat "/sys/block/$DISK_NAME/size" 2>/dev/null || echo 0)"
PART_START="$(cat "/sys/block/$DISK_NAME/$PART_NAME/start" 2>/dev/null || echo 0)"
PART_SIZE="$(cat "/sys/block/$DISK_NAME/$PART_NAME/size" 2>/dev/null || echo 0)"
FREE_SECTORS=$((DISK_SECTORS - PART_START - PART_SIZE))

echo "DISK_SECTORS=$DISK_SECTORS PART_START=$PART_START PART_SIZE=$PART_SIZE FREE_SECTORS=$FREE_SECTORS"

if [ "$FREE_SECTORS" -gt 131072 ]; then
	echo "Expanding $DISK_DEV partition $PART_NUM to 100%..."
	parted -s -f "$DISK_DEV" resizepart "$PART_NUM" 100%
	partx -u "$DISK_DEV" 2>/dev/null || true
	LOOP_DEV="$(losetup -f --show "$ROOT_DEV" 2>/dev/null || true)"
	if [ -n "$LOOP_DEV" ]; then
		resize2fs -f "$LOOP_DEV"
		losetup -d "$LOOP_DEV"
	else
		resize2fs -f "$ROOT_DEV"
	fi
	sync
	rm -f /root/resize.sh
	sync
	reboot
else
	echo "Root partition already uses full disk, removing resize script."
	rm -f /root/resize.sh
fi
