#!/bin/sh
# Build the bootloader for the Microsoft Lumia 550 (RM-1127, saimaa,
# MSM8909, armv7). The Windows Phone UEFI starts BootShim.efi, which loads
# the lk1st ELF.
#
# Inputs:
#   CHEIP_OUT          directory to write artifacts into. Defaults to
#                      <repo root>/boot-msm8909-saimaa/ when unset.
#   TOOLCHAIN_PREFIX   ARM toolchain prefix. Defaults to arm-none-eabi-.
#   MEMBASE, BASE_ADDR, SCRATCH_ADDR
#                      Memory layout of lk1st. Default to the values in
#                      target/msm8909/rules.mk of lk2nd. The real values
#                      come from the phone's UEFI memory map, not known yet.
#
# Expects gcc-arm-none-eabi, device-tree-compiler, git and curl on PATH.
#
# Output:
#   $CHEIP_OUT/emmc_appsboot.mbn — lk1st ELF, the name BootShim is given.
#   $CHEIP_OUT/BootShim.efi      — ELF loader started by the UEFI.
#
# Notes:
#   - Same tree and patch as the Lumia 735 job of the release workflow:
#     Mainline4Lumia/lk2nd master plus lk/cheip-sd.patch.
#   - 0001-lk2nd-msm8909-add-Microsoft-Lumia-550.patch adds the saimaa DTS,
#     which master does not have. It is only used if LK2ND_BUNDLE_DTB is
#     set; lk1st leaves the device module off without it.
#   - SCRATCH_SIZE is not passed: the msm8909 target of lk2nd does not
#     define or use it (msm8226 does).
set -eu

DEVICE_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$DEVICE_DIR/../.." && pwd)"
CHEIP_OUT="${CHEIP_OUT:-$REPO_ROOT/boot-msm8909-saimaa}"
TOOLCHAIN_PREFIX="${TOOLCHAIN_PREFIX:-arm-none-eabi-}"
MEMBASE="${MEMBASE:-0x8F600000}"
BASE_ADDR="${BASE_ADDR:-0x80000000}"
SCRATCH_ADDR="${SCRATCH_ADDR:-0x90100000}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

git clone --depth 1 https://github.com/Mainline4Lumia/lk2nd "$WORK/lk2nd"
cd "$WORK/lk2nd"
git apply "$REPO_ROOT/lk/cheip-sd.patch"
git apply "$DEVICE_DIR/boot/0001-lk2nd-msm8909-add-Microsoft-Lumia-550.patch"

make TOOLCHAIN_PREFIX="$TOOLCHAIN_PREFIX" lk1st-msm8909 \
    LK2ND_COMPATIBLE="microsoft,saimaa" \
    LK2ND_DTB_HINT="msm8909-microsoft-saimaa" \
    LK2ND_DISPLAY=cont-splash \
    LK2ND_SIMPLEFB_DEFAULT="keep" \
    LK2ND_RAMOOPS_DEFAULT="1" \
    CHEIP_FASTBOOT_WINDOW=6000 \
    MEMBASE="$MEMBASE" \
    BASE_ADDR="$BASE_ADDR" \
    SCRATCH_ADDR="$SCRATCH_ADDR" \
    -j"$(nproc)"

mkdir -p "$CHEIP_OUT"
cp build-lk1st-msm8909/lk_s.elf "$CHEIP_OUT/emmc_appsboot.mbn"
curl -fsSL -o "$CHEIP_OUT/BootShim.efi" \
    https://github.com/imbushuo/boot-shim/releases/download/elf-loader-pre3/BootShim.efi
