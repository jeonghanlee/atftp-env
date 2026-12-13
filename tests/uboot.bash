#!/bin/bash -p

# Verifies the download behavior of a U-Boot build against the installed service.
# U-Boot runs under QEMU with user-mode networking, so the server sees this host as the source.
# The role runs from this host over SSH to list or omit this host in TFTPD_CLIENT_NETWORKS.
# The server, the SSH user, and the addresses are arguments and are never stored.
# Requires ssh, ansible-playbook, and qemu-system-i386 on this host, and sudo without a password on the server.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
# shellcheck source=tests/lib.bash
source "${BASH_SOURCE[0]%/*}/lib.bash"

readonly PLAY_TIMEOUT=1800
readonly BOOT_TIMEOUT=60
readonly PUBLISHED=device1/probe.txt
readonly LARGE=device1/large.bin
readonly LARGE_BYTES=3145728
readonly LOAD_ADDRESS=0x1000000
readonly ZONE=public
readonly GUEST_ADDRESS=10.0.2.15
readonly GUEST_NETMASK=255.255.255.0
readonly GUEST_GATEWAY=10.0.2.2
readonly RAISED_BLOCK_SIZE=8192
readonly SMALL_BLOCK_SIZE=512
declare SERVER='' OTHER='' SSH_USER='' SOURCE='' IMAGE='' QEMU_BIN=qemu-system-i386
declare PLAY_STATUS=0 PLAY_OUTPUT='' CONSOLE_OUTPUT='' CONSOLE_MS=0 QEMU_STARTED=0
declare -a SSH_BASE=()

function usage {
    printf 'Usage: %s --server ADDRESS --other ADDRESS --user NAME --source ADDRESS --image FILE [--qemu COMMAND]\n' "$0"
    printf '  server: address of the Rocky Linux 8.10 virtual machine that receives the role\n'
    printf '  other: address of another host that stays in the client list while this host is omitted\n'
    printf '  user: SSH user on the server, with passwordless sudo\n'
    printf '  source: address of this host as the server sees it\n'
    printf '  image: U-Boot image for a QEMU x86 machine (u-boot.rom)\n'
}

function cleanup {
    local status=$?
    if (( QEMU_STARTED == 1 )); then
        kill "$QEMU_PID" 2>/dev/null || true
        wait "$QEMU_PID" 2>/dev/null || true
    fi
    if (( TEST_FAILED != 0 )); then status=1; fi
    finish "$status"
    if (( status == 0 )); then
        printf '%s\n' 'PASS: U-Boot client downloads from the installed service under QEMU'
    fi
    exit "$status"
}

function parse_arguments {
    while (( $# > 0 )); do
        case "$1" in
            -h|--help) trap - EXIT; usage; exit 0 ;;
            --server|--other|--user|--source|--image|--qemu)
                (( $# >= 2 )) || { printf '[FAIL] Missing value for %s\n' "$1" >&2; exit 1; }
                case "$1" in
                    --server) SERVER=$2 ;; --other) OTHER=$2 ;; --user) SSH_USER=$2 ;; --source) SOURCE=$2 ;;
                    --image) IMAGE=$2 ;; --qemu) QEMU_BIN=$2 ;;
                esac
                shift 2
                ;;
            *) printf '[FAIL] Unknown argument: %s\n' "$1" >&2; usage >&2; exit 1 ;;
        esac
    done
    if [[ -z $SERVER || -z $OTHER || -z $SSH_USER || -z $SOURCE || -z $IMAGE ]]; then
        usage >&2
        exit 1
    fi
}

function remote {
    capture "${SSH_BASE[@]}" -n "$SSH_USER@$SERVER" "$1"
}

function remote_ok {
    remote "$1"
    (( RUN_STATUS == 0 )) || { printf '%s\n' "$RUN_OUTPUT" >&2; return 1; }
}

function push {
    local source=$1 command=$2
    RUN_STATUS=0
    RUN_OUTPUT=$(timeout "$COMMAND_TIMEOUT" "${SSH_BASE[@]}" "$SSH_USER@$SERVER" "$command" < "$source" 2>&1) || RUN_STATUS=$?
    (( RUN_STATUS == 0 )) || { printf '%s\n' "$RUN_OUTPUT" >&2; return 1; }
}

# Applies the role with one client network on the default port, starting from a stopped socket.
function apply_role {
    local network=$1 extra
    extra='{"TFTPD_CLIENT_NETWORKS":["'"$network"'"],"TFTPD_FIREWALL_ZONE":"'"$ZONE"'"}'
    remote_ok 'sudo systemctl stop atftpd.socket 2>/dev/null || true'
    PLAY_STATUS=0
    PLAY_OUTPUT=$(cd -- "$TEST_ROOT/tests/role" && ANSIBLE_CONFIG=ansible.cfg \
        ANSIBLE_SSH_COMMON_ARGS="-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=$WORKSPACE/known_hosts" \
        timeout "$PLAY_TIMEOUT" ansible-playbook playbook.yml -i "$SERVER," -u "$SSH_USER" --become -e "$extra" 2>&1) \
        || PLAY_STATUS=$?
    printf '%s\n' "$PLAY_OUTPUT" >> "$WORKSPACE/play.log"
    (( PLAY_STATUS == 0 )) || return 1
    remote_ok 'sudo systemctl start atftpd.socket'
}

# The role adds rules and never removes them, so a run starts from a state without this host.
function forget_source {
    remote_ok "sudo firewall-cmd --permanent --zone=$ZONE --remove-rich-rule='rule family=\"ipv4\" source address=\"$SOURCE\" service name=\"tftp\" accept' >/dev/null 2>&1; sudo firewall-cmd --reload >/dev/null"
}

function console_boot {
    local buffer='' chunk status deadline
    coproc QEMU { exec "$QEMU_BIN" -bios "$IMAGE" -nographic -m 512 -nic user,model=e1000 2>&1; }
    QEMU_STARTED=1
    deadline=$((SECONDS + BOOT_TIMEOUT))
    while (( SECONDS < deadline )); do
        status=0
        IFS= read -r -t 1 -N 4096 -u "${QEMU[0]}" chunk || status=$?
        buffer+=$chunk
        if [[ $buffer == *'eth0: e1000'* && $buffer == *'=> ' ]]; then
            CONSOLE_OUTPUT=${buffer//$'\r'/}
            return 0
        fi
        if (( status == 1 )); then break; fi
    done
    CONSOLE_OUTPUT=${buffer//$'\r'/}
    return 1
}

# Sends one console command and reads until the prompt returns; the time is in CONSOLE_MS.
function console {
    local command=$1 limit=${2:-30} buffer='' chunk status start deadline
    start=$EPOCHREALTIME
    deadline=$((SECONDS + limit))
    printf '%s\r' "$command" >&"${QEMU[1]}"
    while (( SECONDS < deadline )); do
        status=0
        IFS= read -r -t 0.05 -N 4096 -u "${QEMU[0]}" chunk || status=$?
        buffer+=$chunk
        if [[ $buffer == *"$command"* && $buffer == *'=> ' ]]; then
            break
        fi
        if (( status == 1 )); then break; fi
    done
    CONSOLE_MS=$(( (${EPOCHREALTIME/./} - ${start/./}) / 1000 ))
    CONSOLE_OUTPUT=${buffer//$'\r'/}
    printf 'console> %s (%s ms)\n%s\n' "$command" "$CONSOLE_MS" "$CONSOLE_OUTPUT" >> "$WORKSPACE/console.log"
    [[ $buffer == *"$command"* && $buffer == *'=> ' ]]
}

function sha256_of_load {
    console "hash sha256 $LOAD_ADDRESS \$filesize" 30
    sed -n 's/.*==> \([0-9a-f]\{64\}\).*/\1/p' <<< "$CONSOLE_OUTPUT" | head -1
}

function main {
    local expected_small expected_large got
    parse_arguments "$@"
    require 'ssh is available' command -v ssh
    require 'ansible-playbook is available' command -v ansible-playbook
    require 'QEMU is available' command -v "$QEMU_BIN"
    require 'U-Boot image exists' test -f "$IMAGE"
    WORKSPACE=$(mktemp -d "$TEST_ROOT/work/tmp/atftp-uboot.XXXXXX")
    SSH_BASE=(ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o "UserKnownHostsFile=$WORKSPACE/known_hosts"
        -o ConnectTimeout=10 -o LogLevel=ERROR)
    expected_small=$(sha256sum < "$FIXTURE" | cut -d' ' -f1)
    head -c "$LARGE_BYTES" /dev/urandom > "$WORKSPACE/large.bin"
    expected_large=$(sha256sum < "$WORKSPACE/large.bin" | cut -d' ' -f1)

    # Environment: the server is reachable and sees this host at the given source address.
    require 'server is reachable' remote_ok 'true'
    remote_ok 'echo "${SSH_CONNECTION%% *}"'
    require 'the server sees this host at the source address' test "$RUN_OUTPUT" = "$SOURCE"
    require 'the source address differs from the other listed address' test "$SOURCE" != "$OTHER"
    remote_ok 'getenforce; systemctl is-active firewalld'
    require 'server runs SELinux in Enforcing mode' grep -qx Enforcing <<< "$RUN_OUTPUT"
    require 'server firewalld is active' grep -qx active <<< "$RUN_OUTPUT"

    # T1: U-Boot boots under QEMU with a working network and reaches the server.
    require 'U-Boot boots and the network device is up' console_boot
    printf '[INFO] %s\n' "$(grep -m1 '^U-Boot' <<< "$CONSOLE_OUTPUT")"
    console "setenv ipaddr $GUEST_ADDRESS; setenv netmask $GUEST_NETMASK; setenv gatewayip $GUEST_GATEWAY" 15 || true
    console "setenv serverip $SERVER; setenv netretry no" 15
    console 'version' 15
    require 'T1 the console prints the U-Boot version' grep -q '^U-Boot 20' <<< "$CONSOLE_OUTPUT"
    console "ping $SERVER" 30
    require 'T1 the server answers the ping' grep -q 'is alive' <<< "$CONSOLE_OUTPUT"

    # Setup: this host is not listed, the files are published, and the socket is started.
    forget_source
    require 'role run without this host exits zero' apply_role "$OTHER"
    require 'small file is published' push "$FIXTURE" "sudo tee /srv/tftp/$PUBLISHED >/dev/null && sudo chmod 0644 /srv/tftp/$PUBLISHED"
    require 'large file is published' push "$WORKSPACE/large.bin" "sudo tee /srv/tftp/$LARGE >/dev/null && sudo chmod 0644 /srv/tftp/$LARGE"

    # T3, first part: this host is not listed, so the download fails and U-Boot reports the timeout.
    console "tftpboot $LOAD_ADDRESS $PUBLISHED" 180 || true
    printf '[INFO] unlisted download took %s ms\n' "$CONSOLE_MS"
    require 'T3 the unlisted download loads nothing' bash -c '! grep -q "Bytes transferred" <<< "$1"' _ "$CONSOLE_OUTPUT"
    require 'T3 U-Boot reports the exceeded retry count' grep -q 'Retry count exceeded' <<< "$CONSOLE_OUTPUT"

    # T2: with this host listed, the download completes and the loaded bytes equal the published file.
    require 'role run with this host exits zero' apply_role "$SOURCE"
    console "tftpboot $LOAD_ADDRESS $PUBLISHED" 60
    require 'T2 the download completes' grep -q 'Bytes transferred = 53 ' <<< "$CONSOLE_OUTPUT"
    got=$(sha256_of_load)
    printf '[INFO] loaded sha256 %s, expected %s\n' "$got" "$expected_small"
    require 'T2 the loaded bytes equal the published file' test "$got" = "$expected_small"

    # T3, second part: the same download succeeds again while this host stays listed.
    console "tftpboot $LOAD_ADDRESS $PUBLISHED" 60
    require 'T3 the repeated download completes' grep -q 'Bytes transferred = 53 ' <<< "$CONSOLE_OUTPUT"

    # T4: a larger file with the default and a raised block size; the transfer rates printed by U-Boot are recorded.
    console "tftpboot $LOAD_ADDRESS $LARGE" 180
    printf '[INFO] default block size: %s\n' "$(grep -E '[KMG]iB/s' <<< "$CONSOLE_OUTPUT" | tr -d '\t')"
    require 'T4 the large download completes with the default block size' grep -q "Bytes transferred = $LARGE_BYTES " <<< "$CONSOLE_OUTPUT"
    got=$(sha256_of_load)
    require 'T4 the loaded bytes equal the published file with the default block size' test "$got" = "$expected_large"
    console "setenv tftpblocksize $RAISED_BLOCK_SIZE" 15
    console 'printenv tftpblocksize' 15
    printf '[INFO] console: %s\n' "$(grep "^tftpblocksize=" <<< "$CONSOLE_OUTPUT")"
    console "tftpboot $LOAD_ADDRESS $LARGE" 180
    printf '[INFO] block size %s: %s %s\n' "$RAISED_BLOCK_SIZE" "$(grep -E '[KMG]iB/s' <<< "$CONSOLE_OUTPUT" | tr -d '\t')" "$(grep Capping <<< "$CONSOLE_OUTPUT" || true)"
    require 'T4 the large download completes with the raised block size' grep -q "Bytes transferred = $LARGE_BYTES " <<< "$CONSOLE_OUTPUT"
    got=$(sha256_of_load)
    require 'T4 the loaded bytes equal the published file with the raised block size' test "$got" = "$expected_large"
    console "setenv tftpblocksize $SMALL_BLOCK_SIZE" 15
    console "tftpboot $LOAD_ADDRESS $LARGE" 180
    printf '[INFO] block size %s: %s\n' "$SMALL_BLOCK_SIZE" "$(grep -E '[KMG]iB/s' <<< "$CONSOLE_OUTPUT" | tr -d '\t')"
    require 'T4 the large download completes with the smaller block size' grep -q "Bytes transferred = $LARGE_BYTES " <<< "$CONSOLE_OUTPUT"
    got=$(sha256_of_load)
    require 'T4 the loaded bytes equal the published file with the smaller block size' test "$got" = "$expected_large"
}

trap cleanup EXIT
main "$@"
