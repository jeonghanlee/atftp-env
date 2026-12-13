#!/bin/bash -p

# Builds a generic U-Boot image for the QEMU x86 machine inside a Debian container.
# The result is the image that tests/uboot.bash starts under QEMU.
# Requires docker and git on this host; no build package is installed on the host.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV

HERE=$(cd "${BASH_SOURCE[0]%/*}" && pwd)
readonly HERE
readonly BUILD_IMAGE=atftp-uboot-build:1
readonly UBOOT_URL=https://source.denx.de/u-boot/u-boot.git
readonly DEFCONFIG=qemu-x86_defconfig
declare TAG=v2026.10 WORKDIR=''

function usage {
    printf 'Usage: %s --workdir DIRECTORY [--tag TAG]\n' "$0"
    printf '  workdir: directory that receives the U-Boot source and the build output\n'
    printf '  tag: U-Boot release tag (default %s)\n' "$TAG"
    printf 'Result: DIRECTORY/build-x86/u-boot.rom\n'
}

function die {
    printf '[ABORT] %s\n' "$*" >&2
    exit 1
}

while (( $# > 0 )); do
    case $1 in
        --workdir) WORKDIR=${2:?--workdir needs a value}; shift 2 ;;
        --tag) TAG=${2:?--tag needs a value}; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
[[ -n $WORKDIR ]] || { usage >&2; exit 2; }

mkdir -p "$WORKDIR"
WORKDIR=$(cd "$WORKDIR" && pwd)
readonly SRC=$WORKDIR/u-boot OUT=$WORKDIR/build-x86

if [[ ! -d $SRC ]]; then
    git clone --depth 1 --branch "$TAG" "$UBOOT_URL" "$SRC"
fi
[[ $(git -C "$SRC" describe --tags --exact-match) == "$TAG" ]] || die "$SRC is not at tag $TAG; use a new --workdir"
docker build --tag "$BUILD_IMAGE" "$HERE/uboot-build"

function in_container {
    docker run --rm --user "$(id -u):$(id -g)" --volume "$SRC:/src" --volume "$OUT:/out" \
        --volume "$HERE/uboot-build:/fragment:ro" --workdir /src "$BUILD_IMAGE" "$@"
}

mkdir -p "$OUT"
in_container make O=/out "$DEFCONFIG"
in_container ./scripts/kconfig/merge_config.sh -m -O /out /out/.config /fragment/fragment.config
in_container make O=/out olddefconfig
in_container make O=/out --jobs="$(nproc)"
[[ -f $OUT/u-boot.rom ]] || die "u-boot.rom was not produced"
printf 'Built %s from U-Boot %s\n' "$OUT/u-boot.rom" "$TAG"
