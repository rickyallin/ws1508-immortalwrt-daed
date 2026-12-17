#!/bin/sh
# Smart first-boot rootfs expander for WS1508
# Automatically expands both partition table (USB drives) and ext4 filesystem (eMMC & USB)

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

DISK_NAME="$(basename "$DISK_DEV")"
PART_NAME="$(basename "$ROOT_DEV")"
DISK_SECTORS="$(cat "/sys/block/$DISK_NAME/size" 2>/dev/null || echo 0)"
PART_START="$(cat "/sys/block/$DISK_NAME/$PART_NAME/start" 2>/dev/null || echo 0)"
PART_SIZE="$(cat "/sys/block/$DISK_NAME/$PART_NAME/size" 2>/dev/null || echo 0)"
FREE_SECTORS=$((DISK_SECTORS - PART_START - PART_SIZE))

echo "DISK_SECTORS=$DISK_SECTORS PART_START=$PART_START PART_SIZE=$PART_SIZE FREE_SECTORS=$FREE_SECTORS"

NEED_REBOOT=0

# 1. If disk has > 64MB unallocated space after root partition (typical for USB drives), expand partition table
if [ "$FREE_SECTORS" -gt 131072 ]; then
	echo "Expanding $DISK_DEV partition $PART_NUM to 100%..."
	parted -s -f "$DISK_DEV" resizepart "$PART_NUM" 100%
	if ! partx -u "$DISK_DEV" 2>/dev/null; then
		NEED_REBOOT=1
	fi
	PART_SIZE="$(cat "/sys/block/$DISK_NAME/$PART_NAME/size" 2>/dev/null || echo "$PART_SIZE")"
fi

# 2. Check whether ext4 filesystem is smaller than partition size by > 64MB (applies to BOTH eMMC and USB!)
PART_KB=$((PART_SIZE / 2))
FS_KB="$(df -k / | awk 'NR==2 {print $2}')"
echo "PART_KB=$PART_KB FS_KB=$FS_KB"

if [ -n "$FS_KB" ] && [ "$PART_KB" -gt $((FS_KB + 65536)) ]; then
	echo "Growing ext4 filesystem on $ROOT_DEV online..."
	if resize2fs -f "$ROOT_DEV"; then
		echo "Online ext4 resize succeeded!"
		df -h /
		sync
		rm -f /root/resize.sh
		sync
	else
		echo "Online resize2fs returned error; keeping resize.sh for next boot if partition table changed."
		if [ "$NEED_REBOOT" -eq 0 ]; then
			rm -f /root/resize.sh
		fi
	fi
else
	echo "Root filesystem already matches partition size."
	rm -f /root/resize.sh
fi

if [ "$NEED_REBOOT" -eq 1 ]; then
	echo "Rebooting to apply updated partition table..."
	sync
	reboot
fi
