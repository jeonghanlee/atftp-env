#!/bin/bash -p

# Runs virtual boards in the container of tests/uboot-board.bash, on a bridge that also holds the network
# interface of the container. Each unit has a MAC address, an address, and a flash of its own.
# The work directory /w holds the built U-Boot in source/, the initial environment in flash.env, and
# flash/ and console/ for the units.
# Usage: bench.bash bridge SERVER | flash UNIT BASE | start UNIT CONSOLE | stop UNIT | memory UNIT ADDRESS SIZE FILE
# BASE is "blank" or a flash image, whose environment is replaced by the initial one of the unit.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV

readonly WORK=/w
readonly FLASH_SIZE=$((16 * 1024 * 1024)) BLOCK=$((64 * 1024))
readonly ENV_SIZE=0x20000 ENV_OFFSETS=(0xE00000 0xE40000)
# The units are numbered from 1; the address of a unit is 100 plus its number.
readonly SUBNET=192.0.2 LAST_UNIT=20

function mac_of { printf '02:00:00:00:00:%02x' "$1"; }

function bridge {
    local server=$1 address unit
    local -a hosts=()
    address=$(ip -o -4 address show dev eth0 | awk '{print $4}')
    ip link add br0 type bridge
    ip address flush dev eth0
    ip link set eth0 master br0
    ip address add "$address" dev br0
    ip link set br0 up
    for ((unit = 1; unit <= LAST_UNIT; unit++)); do
        hosts+=("--dhcp-host=$(mac_of "$unit"),$SUBNET.$((100 + unit))")
    done
    dnsmasq --port=0 --interface=br0 --bind-interfaces --leasefile-ro --log-facility="$WORK/dhcp.log" \
        --dhcp-range="$SUBNET.0,static" --dhcp-boot="boot.scr,,$server" "${hosts[@]}"
}

function flash {
    local unit=$1 base=$2 image="$WORK/flash/$1.bin" offset
    { cat "$WORK/flash.env"; printf '\nethaddr=%s\n' "$(mac_of "$unit")"; } > "/run/env$unit.txt"
    "$WORK/source/tools/mkenvimage" -r -s "$ENV_SIZE" -o "/run/env$unit.bin" "/run/env$unit.txt"
    if [[ $base == blank ]]; then
        head -c "$FLASH_SIZE" /dev/zero | tr '\0' '\377' > "$image"
    elif [[ $base != "$image" ]]; then
        cp -- "$base" "$image"
    fi
    for offset in "${ENV_OFFSETS[@]}"; do
        dd if="/run/env$unit.bin" of="$image" bs="$BLOCK" seek=$((offset / BLOCK)) conv=notrunc status=none
    done
}

# U-Boot starts from its file; the first stage loader of a real board is not emulated.
function start {
    local unit=$1 console=$2
    if ! ip link show "tap$unit" >/dev/null 2>&1; then
        ip tuntap add dev "tap$unit" mode tap
        ip link set "tap$unit" master br0
        ip link set "tap$unit" up
    fi
    : > "$WORK/console/$console.log"
    qemu-system-arm -M xilinx-zynq-a9,boot-mode=qspi -m 1G -display none -daemonize -pidfile "/run/unit$unit.pid" \
        -monitor "unix:/run/unit$unit.sock,server,nowait" -kernel "$WORK/source/u-boot.elf" \
        -drive "if=mtd,format=raw,index=8,file=$WORK/flash/$unit.bin" \
        -nic "tap,model=cadence_gem,mac=$(mac_of "$unit"),ifname=tap$unit,script=no,downscript=no" \
        -serial null -serial "file:$WORK/console/$console.log"
}

function stop {
    local pid
    pid=$(cat "/run/unit$1.pid")
    kill "$pid"
    while kill -0 "$pid" 2>/dev/null; do sleep 0.1; done
}

# Writes a part of the memory of a running unit to a file.
function memory {
    local unit=$1 address=$2 size=$3 file=$4 deadline=$((SECONDS + 10))
    { printf 'pmemsave %s %s "%s"\n' "$address" "$size" "$file"; sleep 1; } | socat - "unix:/run/unit$unit.sock" > /dev/null
    until [[ -f $file && $(stat -c %s "$file") -eq $size ]]; do
        (( SECONDS < deadline )) || { printf 'no memory image of unit %s\n' "$unit" >&2; exit 1; }
        sleep 0.2
    done
    chmod 0644 "$file"
}

case ${1:-} in
    bridge|flash|start|stop|memory) "$@" ;;
    *) printf 'Unknown action: %s\n' "${1:-}" >&2; exit 2 ;;
esac
