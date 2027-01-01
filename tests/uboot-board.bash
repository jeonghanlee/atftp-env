#!/bin/bash -p

# Boots virtual Zynq boards with U-Boot under QEMU against the service that the Ansible role installs
# with firewalld and an upload directory. U-Boot is the public source at a fixed commit, and the boot
# script and the flash layout are those of this directory's test board: tests/uboot-board/.
# Requires docker with /dev/net/tun, git, ansible-playbook, and the community.docker collection on this
# host. Without --uboot-source the U-Boot source is fetched once into work/tmp/uboot-upstream.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
# shellcheck source=tests/lib.bash
source "${BASH_SOURCE[0]%/*}/lib.bash"

readonly BENCH_IMAGE=atftp-uboot-board
readonly NETWORK=atftp-board-net SUBNET=192.0.2.0/24 ADDRESS_PREFIX=192.0.2.
readonly SERVER_ADDRESS=192.0.2.10 BENCH_ADDRESS=192.0.2.20
readonly SERVER=atftp-board-server BENCH=atftp-board-bench
readonly BOARD="$TEST_ROOT/tests/uboot-board"
readonly UBOOT_URL=https://github.com/u-boot/u-boot.git UBOOT_TAG=v2026.10
readonly UBOOT_COMMIT=5508406582f6f7120dce0c4b3059819a41788db2
readonly DEFCONFIG=xilinx_zynq_virt_defconfig DEVICE_TREE=zynq-zc702
readonly ROOT=/srv/tftp DEVICE_DIR=device1 UPLOAD_DIR=device1/upload
# The unit that is not in the client list.
readonly UNLISTED=20
# Load addresses and places in the flash of the test board, as in flash.env and boot.cmd.
readonly SCRIPT_AT=0x08000000 IMAGE_AT=0x10000000 PROGRAM_AT=0x11000000
readonly FLASH_IMAGE=$((0x400000)) FLASH_PROGRAM=$((0xA00000)) FLASH_ENVS=($((0xE00000)) $((0xE40000))) ENV_SIZE=$((0x20000))
readonly IMAGE_SIZE=$((0x600000)) PROGRAM_SIZE=$((0x200000))
readonly LONG_TIMEOUT=1800 BOOT_TIMEOUT=120 FALLBACK_LIMIT=60
readonly STARTED='TEST PROGRAM STARTED'
declare SOURCE=${UBOOT_BOARD_SOURCE:-} UNITS=8

function usage {
    printf '%s\n' 'Usage: tests/uboot-board.bash [--uboot-source DIRECTORY] [--units N]' \
        '  uboot-source: U-Boot Git checkout that holds the commit of the test (default: fetched once)' \
        '  units: number of boards that boot together, from 1 to 19 (default 8)' \
        'UBOOT_BOARD_SOURCE stands in for --uboot-source.'
}

function parse_arguments {
    while (( $# > 0 )); do
        case $1 in
            --uboot-source) SOURCE=${2:-}; shift 2 || { usage >&2; exit 2; } ;;
            --units) UNITS=${2:-}; shift 2 || { usage >&2; exit 2; } ;;
            -h|--help) trap - EXIT; usage; exit 0 ;;
            *) usage >&2; exit 2 ;;
        esac
    done
    [[ $UNITS =~ ^[1-9][0-9]?$ ]] && (( UNITS < UNLISTED )) || { usage >&2; exit 2; }
}

function cleanup {
    local status=$?
    if [[ -n $WORKSPACE ]]; then
        docker exec "$SERVER" journalctl -u atftpd.service --no-pager > "$WORKSPACE/server.log" 2>&1 || true
        docker exec "$BENCH" chown -R "$(id -u):$(id -g)" /w >/dev/null 2>&1 || true
    fi
    docker rm --force "$SERVER" "$BENCH" >/dev/null 2>&1 || true
    docker network rm "$NETWORK" >/dev/null 2>&1 || true
    if (( TEST_FAILED != 0 )); then status=1; fi
    finish "$status"
    if (( status == 0 )); then printf 'PASS: U-Boot test boards under QEMU against the service on a %s container\n' "$PLATFORM"; fi
    exit "$status"
}

function in_server { docker exec "$SERVER" "$@"; }
function bench { docker exec "$BENCH" /bench.bash "$@"; }

# Runs a long command with its output in a file of the workspace.
function long {
    local log="$WORKSPACE/$1"
    shift
    timeout "$LONG_TIMEOUT" "$@" > "$log" 2>&1 || { tail -n 20 "$log" >&2; printf '[ABORT] Command failed, see %s\n' "$log" >&2; exit 1; }
}

# Takes the source at the commit of the test, without changes of a working tree.
function take_source {
    git -C "$1" cat-file -e "$UBOOT_COMMIT^{commit}" 2>/dev/null \
        || { printf 'The source does not hold U-Boot commit %s\n' "$UBOOT_COMMIT" >&2; return 1; }
    mkdir -p "$2"
    git -C "$1" archive "$UBOOT_COMMIT" | tar -C "$2" -xf -
}

function build {
    if [[ -z $SOURCE ]]; then
        SOURCE="$TEST_ROOT/work/tmp/uboot-upstream"
        if [[ ! -d $SOURCE ]]; then long clone.log git clone --depth 1 --branch "$UBOOT_TAG" "$UBOOT_URL" "$SOURCE"; fi
    fi
    mkdir -p "$WORKSPACE/empty"
    run git -C "$WORKSPACE/empty" init --quiet
    export -f take_source
    export UBOOT_COMMIT
    rejected 'a source without the commit of the test is refused' 'does not hold U-Boot commit' \
        bash -c 'take_source "$1" "$2"' _ "$WORKSPACE/empty" "$WORKSPACE/no-source"
    require 'the U-Boot source holds the commit of the test' take_source "$SOURCE" "$WORKSPACE/source"
    cp -- "$BOARD/fragment.config" "$WORKSPACE/fragment.config"
    long build.log docker run --rm --user "$(id -u):$(id -g)" --env HOME=/tmp --env DEFCONFIG="$DEFCONFIG" --env DEVICE_TREE="$DEVICE_TREE" \
        --volume "$WORKSPACE:/w" --workdir /w/source "$BENCH_IMAGE" \
        bash -c 'set -e; make_uboot() { make -s ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- "$@"; }
            make_uboot "$DEFCONFIG"; cat /w/fragment.config >> .config; make_uboot olddefconfig
            make_uboot -j"$(nproc)" DEVICE_TREE="$DEVICE_TREE" all'
    require 'U-Boot is built with the upload command' grep -qx 'CONFIG_CMD_TFTPPUT=y' "$WORKSPACE/source/.config"
    require 'the U-Boot image exists' test -s "$WORKSPACE/source/u-boot.elf"
}

# Runs a tool of the built U-Boot source on files of the workspace.
function uboot_tool {
    run docker run --rm --user "$(id -u):$(id -g)" --volume "$WORKSPACE:/w" "$BENCH_IMAGE" "/w/source/tools/$1" "${@:2}"
}

# Makes a boot script from the one of the test board: name, update flag, path of the upload.
function make_script {
    local text="$WORKSPACE/files/$1.cmd"
    sed -e "s|@UPDATE@|$2|" -e "s|@DUMP@|$3|" "$BOARD/boot.cmd" > "$text"
    require "the script $1 has no placeholder left" bash -c '! grep -v "^#" "$1" | grep -q "@[A-Z]*@"' _ "$text"
    uboot_tool mkimage -A arm -T script -C none -n "$1" -d "/w/files/$1.cmd" "/w/files/$1.scr"
}

# The files that the boards receive: the boot scripts, a large image, a program, and an environment.
function make_files {
    mkdir -p "$WORKSPACE/files"
    head -c "$IMAGE_SIZE" /dev/urandom > "$WORKSPACE/files/image.bin"
    printf 'echo "%s"\n' "$STARTED" > "$WORKSPACE/files/program.cmd"
    uboot_tool mkimage -A arm -T script -C none -n program -d /w/files/program.cmd /w/files/program.img
    head -c $((PROGRAM_SIZE - $(stat -c %s "$WORKSPACE/files/program.img"))) /dev/urandom >> "$WORKSPACE/files/program.img"
    printf 'unit_release=2\n' > "$WORKSPACE/files/update.txt"
    uboot_tool mkenvimage -r -s 0x20000 -o /w/files/update.env /w/files/update.txt
    cp -- "$BOARD/flash.env" "$WORKSPACE/flash.env"
    make_script read n "$UPLOAD_DIR/dump"
    make_script outside n "$DEVICE_DIR/dump"
    make_script update y "$UPLOAD_DIR/dump"
}

function publish {
    run docker cp --follow-link "$1" "$SERVER:$ROOT/$2"
    run docker exec "$SERVER" chown root:root "$ROOT/$2"
    run docker exec "$SERVER" chmod 0644 "$ROOT/$2"
}

function use_script { run docker exec "$SERVER" ln -sfn "$DEVICE_DIR/$1.scr" "$ROOT/boot.scr"; }

function setup {
    local deadline unit clients='' name
    run docker network create --subnet "$SUBNET" "$NETWORK"
    run docker run --detach --privileged --cgroupns=private --tmpfs /run --tmpfs /run/lock \
        --network "$NETWORK" --ip "$SERVER_ADDRESS" --name "$SERVER" "$ROLE_IMAGE"
    deadline=$((SECONDS + 60))
    until [[ $(in_server systemctl is-system-running 2>/dev/null || true) == running ]]; do
        (( SECONDS < deadline )) || { printf '[ABORT] server container is not ready\n' >&2; exit 1; }
        sleep 1
    done
    for ((unit = 1; unit <= UNITS; unit++)); do clients+="${clients:+,}\"$ADDRESS_PREFIX$((100 + unit))\""; done
    long play.log bash -c 'cd -- "$1/tests/role" && ANSIBLE_CONFIG=ansible.cfg ansible-playbook playbook.yml -i "$2," -c community.docker.docker -e "$4" -e "$3"' \
        _ "$TEST_ROOT" "$SERVER" \
        '{"TFTPD_CLIENT_NETWORKS":['"$clients"'],"TFTPD_FIREWALL_ZONE":"public","TFTPD_UPLOAD":1,"TFTPD_UPLOAD_DIR":"'"$UPLOAD_DIR"'"}' "$ROLE_VARS"
    for name in read.scr outside.scr update.scr image.bin program.img update.env; do
        publish "$WORKSPACE/files/$name" "$DEVICE_DIR/$name"
    done
    run docker exec "$SERVER" systemctl start atftpd.socket

    mkdir -p "$WORKSPACE/flash" "$WORKSPACE/console" "$WORKSPACE/memory"
    run docker run --detach --init --cap-add NET_ADMIN --device /dev/net/tun --network "$NETWORK" --ip "$BENCH_ADDRESS" \
        --volume "$WORKSPACE:/w" --volume "$BOARD/bench.bash:/bench.bash:ro" --name "$BENCH" "$BENCH_IMAGE" sleep infinity
    run docker exec "$BENCH" /bench.bash bridge "$SERVER_ADDRESS"
}

function console { tr -d '\r\0' < "$WORKSPACE/console/$1.log"; }

# Counts the lines of a console that hold the text.
function said { console "$1" | grep -cF -- "$2" || true; }

# Waits until a console holds the text the given number of times.
function wait_console {
    local name=$1 text=$2 count=$3 deadline=$((SECONDS + $4))
    until (( $(said "$name" "$text") >= count )); do
        (( SECONDS < deadline )) || { console "$name" | tail -n 15 >&2; return 1; }
        sleep 0.2
    done
}

function start_unit {
    run docker exec "$BENCH" /bench.bash flash "$1" "$2"
    run docker exec "$BENCH" /bench.bash start "$1" "$3"
}

function stop_unit { run docker exec "$BENCH" /bench.bash stop "$1"; }

function same_in_memory {
    run docker exec "$BENCH" /bench.bash memory "$1" "$2" "$(stat -L -c %s "$3")" "/w/memory/$1-${3##*/}"
    cmp -- "$WORKSPACE/memory/$1-${3##*/}" "$3"
}

# Compares a file with the flash of a unit from the given offset.
function same_in_flash {
    cmp --bytes="$(stat -L -c %s "$3")" --ignore-initial="$2:0" -- "$WORKSPACE/flash/$1.bin" "$3"
}

function has_mac {
    dd if="$WORKSPACE/flash/$1.bin" bs="$ENV_SIZE" skip=$(($2 / ENV_SIZE)) count=1 status=none | tr '\0' '\n' \
        | grep -acix "ethaddr=02:00:00:00:00:$(printf %02x "$1")" > /dev/null
}

function test_read {
    local unit before
    use_script read
    for ((unit = 1; unit <= UNITS; unit++)); do run docker exec "$BENCH" /bench.bash flash "$unit" blank; done
    before=$(cd -- "$WORKSPACE/flash" && sha256sum -- *.bin)
    for ((unit = 1; unit <= UNITS; unit++)); do run docker exec "$BENCH" /bench.bash start "$unit" "read-$unit"; done
    for ((unit = 1; unit <= UNITS; unit++)); do
        require "unit $unit starts the program" wait_console "read-$unit" "$STARTED" 1 "$BOOT_TIMEOUT"
        require "unit $unit received the published script" same_in_memory "$unit" "$SCRIPT_AT" "$WORKSPACE/files/read.scr"
        require "unit $unit received the published image" same_in_memory "$unit" "$IMAGE_AT" "$WORKSPACE/files/image.bin"
        require "unit $unit received the published program" same_in_memory "$unit" "$PROGRAM_AT" "$WORKSPACE/files/program.img"
        stop_unit "$unit"
    done
    require 'no flash is changed by the script that only reads' test "$(cd -- "$WORKSPACE/flash" && sha256sum -- *.bin)" = "$before"
}

function test_dump {
    local unit
    for ((unit = 1; unit <= UNITS; unit++)); do
        require "the dump of unit $unit is stored in the upload directory" \
            in_server grep -aq "^ipaddr=$ADDRESS_PREFIX$((100 + unit))\$" "$ROOT/$UPLOAD_DIR/dump_$ADDRESS_PREFIX$((100 + unit)).txt"
    done
    require 'the upload directory holds one dump for each unit' test "$(in_server ls "$ROOT/$UPLOAD_DIR" | wc -l)" -eq "$UNITS"
    use_script outside
    start_unit 1 blank outside
    require 'the unit starts the program after a refused dump' wait_console outside "$STARTED" 1 "$BOOT_TIMEOUT"
    require 'U-Boot reports the refused dump' test "$(said outside 'WARNING: dump upload failed')" -eq 1
    require 'the server stores no dump outside the upload directory' test -z "$(in_server find "$ROOT" -path "$ROOT/$UPLOAD_DIR" -prune -o -name 'dump_*' -print)"
    stop_unit 1
}

# Succeeds when the environment at the given place of the flash of a unit holds the line.
function environment_holds {
    dd if="$WORKSPACE/flash/$1.bin" bs="$ENV_SIZE" skip=$(($2 / ENV_SIZE)) count=1 status=none | tr '\0' '\n' \
        | grep -acix -- "$3" > /dev/null
}

function test_update {
    local offset second mac
    mac="ethaddr=02:00:00:00:00:01"
    use_script update
    start_unit 1 blank update
    require 'the unit resets after the update' wait_console update 'Flash updated, resetting' 1 "$BOOT_TIMEOUT"
    for offset in "${FLASH_ENVS[@]}"; do
        require "the environment at $(printf '0x%x' "$offset") keeps the MAC address of the unit" environment_holds 1 "$offset" "$mac"
        require "the environment at $(printf '0x%x' "$offset") holds the published variable" environment_holds 1 "$offset" 'unit_release=2'
    done
    require 'the flash holds the published image' same_in_flash 1 "$FLASH_IMAGE" "$WORKSPACE/files/image.bin"
    require 'the flash holds the published program' same_in_flash 1 "$FLASH_PROGRAM" "$WORKSPACE/files/program.img"
    require 'the unit starts the program in the second boot' wait_console update "$STARTED" 1 "$BOOT_TIMEOUT"
    second=$(console update | awk '/^U-Boot 20/{n++} n == 2')
    require 'the second boot skips both updates' test "$(grep -c 'is current, skipping' <<< "$second")" -eq 2
    require 'the second boot writes nothing' bash -c '! grep -qE "Erased|Written|Saving Environment" <<< "$1"' _ "$second"
    stop_unit 1
    cp -- "$WORKSPACE/flash/1.bin" "$WORKSPACE/updated.bin"
}

# Boots a unit that gets no file and requires that it starts the program from its flash in time.
function boots_from_flash {
    local unit=$1 name=$2 begin
    start_unit "$unit" /w/updated.bin "$name"
    require "$name: the unit has its address" wait_console "$name" "DHCP client bound to address $ADDRESS_PREFIX$((100 + unit)) " 1 "$BOOT_TIMEOUT"
    begin=$SECONDS
    require "$name: the unit starts the program within $FALLBACK_LIMIT s" wait_console "$name" "$STARTED" 1 "$FALLBACK_LIMIT"
    printf '[INFO] %s: %s s from the address to the program\n' "$name" "$((SECONDS - begin))"
    require "$name: the unit boots from its flash" test "$(said "$name" 'Booting from flash')" -ge 1
    require "$name: the unit received no file" test "$(said "$name" 'Bytes transferred')" -eq 0
    stop_unit "$unit"
}

function test_no_service {
    local rule="rule priority=\"-1\" family=\"ipv4\" source address=\"${ADDRESS_PREFIX}101\" service name=\"tftp\" drop"
    use_script read
    run docker exec "$SERVER" systemctl stop atftpd.socket atftpd.service
    boots_from_flash 1 stopped
    run docker exec "$SERVER" systemctl start atftpd.socket
    run docker exec "$SERVER" firewall-cmd --zone=public --add-rich-rule="$rule"
    boots_from_flash 1 dropped
    run docker exec "$SERVER" firewall-cmd --zone=public --remove-rich-rule="$rule"
}

function main {
    parse_arguments "$@"
    plan_checks 'build' 'boot of all units' 'upload' 'flash update' 'boot without the service' 'unlisted unit'
    require 'docker is available' command -v docker
    require 'git is available' command -v git
    require 'ansible-playbook is available' command -v ansible-playbook
    if [[ -n $SOURCE ]]; then SOURCE=$(cd -- "$SOURCE" && pwd -P); fi
    WORKSPACE=$(mktemp -d "$TEST_ROOT/work/tmp/atftp-board.XXXXXX")
    long image-server.log docker build "${ROLE_BUILD_ARGS[@]}" --tag "$ROLE_IMAGE" "$TEST_ROOT/tests/role"
    long image-bench.log docker build --tag "$BENCH_IMAGE" "$BOARD"
    build
    make_files
    complete_check 'build'
    setup
    test_read
    complete_check 'boot of all units'
    test_dump
    complete_check 'upload'
    test_update
    complete_check 'flash update'
    test_no_service
    complete_check 'boot without the service'
    use_script read
    boots_from_flash "$UNLISTED" unlisted
    complete_check 'unlisted unit'
    require 'every planned check is completed' all_checks_completed
}

trap cleanup EXIT
main "$@"
