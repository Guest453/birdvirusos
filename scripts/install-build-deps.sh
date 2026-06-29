#!/usr/bin/env bash
set -euo pipefail
sudo apt-get update
sudo apt-get install -y wget rsync squashfs-tools xorriso isolinux syslinux-utils grub-pc-bin grub-efi-amd64-bin mtools dosfstools ca-certificates
