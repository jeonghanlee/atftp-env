#!/bin/bash -p

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
umask 077

readonly DEFAULT_CLIENT=/opt/atftp/bin/atftp
readonly PUBLISHED_DIR=loadtest FILE_TIMEOUT=300 NOTE_LIMIT=160
declare -A PROFILES=(
    [blm]='blm/boot-script blm/kernel-image blm/device-tree blm/ramdisk'
    [psc-off]='psc/boot-script psc/bitstream psc/firmware-program'
    [psc-on]='psc/boot-script psc/bitstream psc/firmware-program psc/boot-image psc/environment'
)
declare -A EXPECTED=()
declare SERVER='' PORT=69 PROFILE='' CLIENTS='' RUN='' OUT='' EXPECTED_FILE=''
declare CLIENT=$DEFAULT_CLIENT BLKSIZE=1468 TFTP_TIMEOUT=5 WINDOW_MS=0 LEAD_S=20
declare HOST_NAME='' START_MS='' FIRST_INDEX=0 TOTAL='' RECORDS='' WORKDIR=''
declare NETNS_BASE='' NETNS_PREFIX=24 NETNS_MODE=each NETNS_SLOT=0 PARENT=eth0 USER_NAME='' SERVER_SSH=''
declare SERVER_DIR='' SERVER_PID='' CAPTURE='' CAPTURE_PID='' UPLOAD='' UPLOAD_DIR='' SERVER_ROOT=/srv/tftp UPLOADS_DIR=''
declare -a HOSTS=() ARGS=() REMOTE_DIRS=() COUNTS=() FIRSTS=() SAMPLE_PIDS=() NS_DOWN_DONE=()

function fail {
    printf '[FAIL] %s\n' "$*" >&2
    exit 1
}

function usage {
    cat <<'EOF'
Usage:
  loadgen.bash client --server HOST --profile NAME --clients N --run RUN --out DIR \
      --expected FILE --start-ms EPOCH_MS [--total N] [--first-index N] [--window-ms MS] \
      [--port PORT] [--client PATH] [--blksize N] [--tftp-timeout SEC] [--netns-base ADDRESS] \
      [--upload yes [--upload-dir NAME]]
  loadgen.bash launch --host USER@HOST [--host USER@HOST ...] --server HOST --profile NAME \
      --clients N --run RUN --out DIR --expected FILE [--lead-s SEC] [--window-ms MS] \
      [--port PORT] [--client PATH] [--blksize N] [--tftp-timeout SEC] \
      [--netns-base ADDRESS] [--netns-prefix LEN] [--netns-mode each|shared] [--parent INTERFACE] \
      [--server-ssh USER@HOST] [--capture yes] [--upload yes [--upload-dir NAME] [--server-root DIR]]
  loadgen.bash uploads --dir DIR
  loadgen.bash ns-up --clients N --first-index N --netns-base ADDRESS [--netns-prefix LEN] \
      [--netns-mode each|shared] [--parent INTERFACE]
  loadgen.bash ns-down --clients N --first-index N [--netns-mode each|shared]
  loadgen.bash sample --out FILE [--parent INTERFACE]

Profiles: blm, psc-off, psc-on, and mixed (every 20th client is a BLM, the others are psc-on).
Launch also records one sample file per client host and, with --server-ssh, for the server.
Times are Unix epoch milliseconds.
With --upload yes a PSC sends a register file after its downloads. The remote name is
NAME/register-dump-INDEX.txt with --upload-dir, and loadtest/register-dump-INDEX.txt without it. The first
line of the file names the run, so the files of two runs differ. The mode uploads prints one line, the
SHA-256 and the name, for every register-dump-*.txt in DIR. With --server-ssh and --upload-dir, launch runs
it on the server in SERVER_ROOT/NAME (--server-root, default /srv/tftp) after the clients end and stores the
output as RUN.server.uploads.tsv.
With --netns-base and the mode each, client number I runs in its own network namespace lgI with the
address ADDRESS + I, so the server sees one source address per client; the subnet must hold that many
addresses. With the mode shared, every client of a host runs in one namespace with the address
ADDRESS + the host slot (--netns-slot, set by launch to the position of the host). The ns modes need sudo.
EOF
}

function now_ms {
    date +%s%3N
}

function require_number {
    local name=$1 value=$2 minimum=$3
    [[ $value =~ ^[0-9]{1,15}$ ]] || fail "$name must be a number"
    (( 10#$value >= minimum )) || fail "$name must be at least $minimum"
}

function parse_options {
    local option
    while (( $# > 0 )); do
        option=$1
        (( $# >= 2 )) || fail "Missing value for $option"
        case "$option" in
            --server) SERVER=$2 ;;
            --port) PORT=$2 ;;
            --profile) PROFILE=$2 ;;
            --clients) CLIENTS=$2 ;;
            --run) RUN=$2 ;;
            --out) OUT=$2 ;;
            --expected) EXPECTED_FILE=$2 ;;
            --client) CLIENT=$2 ;;
            --blksize) BLKSIZE=$2 ;;
            --tftp-timeout) TFTP_TIMEOUT=$2 ;;
            --window-ms) WINDOW_MS=$2 ;;
            --start-ms) START_MS=$2 ;;
            --first-index) FIRST_INDEX=$2 ;;
            --total) TOTAL=$2 ;;
            --lead-s) LEAD_S=$2 ;;
            --netns-base) NETNS_BASE=$2 ;;
            --netns-prefix) NETNS_PREFIX=$2 ;;
            --netns-mode) NETNS_MODE=$2 ;;
            --netns-slot) NETNS_SLOT=$2 ;;
            --server-ssh) SERVER_SSH=$2 ;;
            --capture) CAPTURE=$2 ;;
            --upload) UPLOAD=$2 ;;
            --upload-dir) UPLOAD_DIR=$2 ;;
            --server-root) SERVER_ROOT=$2 ;;
            --dir) UPLOADS_DIR=$2 ;;
            --parent) PARENT=$2 ;;
            --host) HOSTS+=("$2") ;;
            *) fail "Unknown argument: $option" ;;
        esac
        shift 2
    done
}

# A number typed with leading zeros, such as 010, is read as decimal everywhere: the checks use the
# base 10 prefix, but plain arithmetic and names built from the value would read it as octal or keep
# the zeros.
function normalize_numbers {
    local name
    for name in PORT CLIENTS BLKSIZE TFTP_TIMEOUT WINDOW_MS LEAD_S FIRST_INDEX NETNS_PREFIX NETNS_SLOT TOTAL START_MS; do
        if [[ ${!name} =~ ^[0-9]{1,15}$ ]]; then
            printf -v "$name" '%d' "$(( 10#${!name} ))"
        fi
    done
}

function check_common {
    [[ -n $SERVER && -n $PROFILE && -n $CLIENTS && -n $RUN && -n $OUT && -n $EXPECTED_FILE ]] ||
        { usage >&2; fail 'Required arguments are missing'; }
    [[ $PROFILE == mixed || -n ${PROFILES[$PROFILE]:-} ]] || fail "Unknown profile: $PROFILE"
    [[ $RUN =~ ^[A-Za-z0-9._-]+$ ]] || fail 'The run name may hold only letters, digits, dot, underscore, hyphen'
    [[ $SERVER =~ ^[A-Za-z0-9._@:-]+$ ]] || fail 'The server name holds an unexpected character'
    require_number --clients "$CLIENTS" 1
    require_number --port "$PORT" 1
    require_number --blksize "$BLKSIZE" 8
    require_number --tftp-timeout "$TFTP_TIMEOUT" 1
    require_number --window-ms "$WINDOW_MS" 0
    if [[ -n $UPLOAD && $UPLOAD != yes ]]; then
        fail '--upload takes the value yes'
    fi
    if [[ -n $UPLOAD_DIR ]]; then
        [[ $UPLOAD == yes ]] || fail '--upload-dir needs --upload yes'
        [[ $UPLOAD_DIR =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ ]] || fail '--upload-dir must be one plain directory name'
    fi
    check_safe --server-root "$SERVER_ROOT"
    [[ -f $EXPECTED_FILE && -r $EXPECTED_FILE ]] || fail "Cannot read expected file: $EXPECTED_FILE"
    check_safe --client "$CLIENT"
    check_safe --expected "$(basename -- "$EXPECTED_FILE")"
    check_safe --parent "$PARENT"
    [[ $PARENT =~ ^.{1,15}$ ]] || fail '--parent is longer than an interface name'
    if [[ -n $NETNS_BASE ]]; then
        check_netns
    fi
}

function ip_to_int {
    local octet value=0
    local -a octets
    [[ $1 =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || fail "Not an IPv4 address: $1"
    IFS=. read -ra octets <<< "$1"
    for octet in "${octets[@]}"; do
        (( 10#$octet <= 255 )) || fail "Not an IPv4 address: $1"
        value=$(( value * 256 + 10#$octet ))
    done
    printf '%d' "$value"
}

function int_to_ip {
    local value=$1
    printf '%d.%d.%d.%d' $(( (value >> 24) & 255 )) $(( (value >> 16) & 255 )) $(( (value >> 8) & 255 )) $(( value & 255 ))
}

function check_netns {
    ip_to_int "$NETNS_BASE" > /dev/null
    require_number --netns-prefix "$NETNS_PREFIX" 8
    (( 10#$NETNS_PREFIX <= 30 )) || fail '--netns-prefix must be at most 30'
    [[ $NETNS_MODE == each || $NETNS_MODE == shared ]] || fail '--netns-mode must be each or shared'
}

# Stops when an address leaves the subnet of the base address or is the broadcast address.
function check_in_subnet {
    local base=$1 address=$2 host_bits=$(( 32 - 10#$NETNS_PREFIX ))
    if (( (address >> host_bits) != (base >> host_bits) )); then
        fail "The address $(int_to_ip "$address") is outside the subnet of $NETNS_BASE/$NETNS_PREFIX"
    fi
    if (( (address & ((1 << host_bits) - 1)) == (1 << host_bits) - 1 )); then
        fail "The address $(int_to_ip "$address") is the broadcast address of $NETNS_BASE/$NETNS_PREFIX"
    fi
}

# Values that go into remote command lines may hold only these characters.
function check_safe {
    local name=$1 value=$2
    [[ $value =~ ^[A-Za-z0-9._+/-]+$ ]] || fail "$name holds a character that is not allowed: $value"
}

# One namespace per client, with one ipvlan interface of the parent holding the client address.
function ns_up_mode {
    local i index address base total
    [[ -n $CLIENTS && -n $NETNS_BASE ]] || { usage >&2; fail '--clients and --netns-base are required'; }
    require_number --clients "$CLIENTS" 1
    require_number --first-index "$FIRST_INDEX" 0
    check_netns
    base=$(ip_to_int "$NETNS_BASE")
    total=$CLIENTS
    if [[ $NETNS_MODE == shared ]]; then
        total=1
    fi
    require_number --netns-slot "$NETNS_SLOT" 0
    # Every address is checked before anything is created.
    for (( i = 0; i < total; i++ )); do
        index=$(( FIRST_INDEX + i ))
        if [[ $NETNS_MODE == shared ]]; then
            check_in_subnet "$base" $(( base + NETNS_SLOT ))
        else
            check_in_subnet "$base" $(( base + index ))
        fi
    done
    for (( i = 0; i < total; i++ )); do
        index=$(( FIRST_INDEX + i ))
        if [[ $NETNS_MODE == shared ]]; then
            address=$(int_to_ip $(( base + NETNS_SLOT )))
        else
            address=$(int_to_ip $(( base + index )))
        fi
        sudo -n ip netns add "lg$index"
        sudo -n ip link add "lgv$index" link "$PARENT" type ipvlan mode l2
        sudo -n ip link set "lgv$index" netns "lg$index"
        sudo -n ip netns exec "lg$index" ip addr add "$address/$NETNS_PREFIX" dev "lgv$index"
        sudo -n ip netns exec "lg$index" ip link set "lgv$index" up
        sudo -n ip netns exec "lg$index" ip link set lo up
    done
    printf '[DONE] %s namespaces from lg%s, last address %s (%s)\n' "$total" "$FIRST_INDEX" "$address" "$NETNS_MODE"
}

function ns_down_mode {
    local i index total
    [[ -n $CLIENTS ]] || { usage >&2; fail '--clients is required'; }
    require_number --clients "$CLIENTS" 1
    require_number --first-index "$FIRST_INDEX" 0
    [[ $NETNS_MODE == each || $NETNS_MODE == shared ]] || fail '--netns-mode must be each or shared'
    total=$CLIENTS
    if [[ $NETNS_MODE == shared ]]; then
        total=1
    fi
    for (( i = 0; i < total; i++ )); do
        index=$(( FIRST_INDEX + i ))
        sudo -n ip netns del "lg$index" 2> /dev/null || true
    done
    printf '[DONE] %s namespaces from lg%s removed (%s)\n' "$total" "$FIRST_INDEX" "$NETNS_MODE"
}

function load_expected {
    local digest name
    while read -r digest name; do
        [[ -n $digest ]] || continue
        EXPECTED[$name]=$digest
    done < "$EXPECTED_FILE"
}

function sleep_until {
    local target=$1 remaining
    remaining=$(( target - $(now_ms) ))
    if (( remaining > 0 )); then
        printf -v remaining '%d.%03d' $(( remaining / 1000 )) $(( remaining % 1000 ))
        sleep "$remaining"
    fi
}

# The mixed profile makes every 20th client a BLM and the others PSC with the firmware update on,
# which is about 5 percent BLM and at least one BLM among the first 20 clients.
function profile_of {
    local index=$1
    if [[ $PROFILE != mixed ]]; then
        printf '%s' "$PROFILE"
    elif (( index % 20 == 0 )); then
        printf 'blm'
    else
        printf 'psc-on'
    fi
}

function fetch_profile {
    local index=$1 offset=$2 recv rel start end status digest match note output space=$1 profile dump line target
    local -a files wrap=()
    profile=$(profile_of "$index")
    read -ra files <<< "${PROFILES[$profile]}"
    recv="$WORKDIR/recv-$index"
    if [[ -n $NETNS_BASE && $NETNS_MODE == each ]]; then
        wrap=(sudo -n ip netns exec "lg$space" sudo -n -u "$USER_NAME")
    fi
    sleep_until $(( START_MS + offset ))
    for rel in "${files[@]}"; do
        rm -f -- "$recv"
        status=0
        start=$(now_ms)
        output=$(timeout "$FILE_TIMEOUT" "${wrap[@]}" "$CLIENT" --tftp-timeout "$TFTP_TIMEOUT" \
            --option "blksize $BLKSIZE" --get --remote-file "$PUBLISHED_DIR/$rel" \
            --local-file "$recv" "$SERVER" "$PORT" 2>&1) || status=$?
        end=$(now_ms)
        digest=''
        if [[ -f $recv ]]; then
            read -r digest _ < <(sha256sum -- "$recv")
        fi
        rm -f -- "$recv"
        match=no
        if (( status == 0 )) && [[ -n $digest && $digest == "${EXPECTED[$rel]:-}" ]]; then
            match=yes
        fi
        note=${output//[$'\t\r\n']/ }
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$RUN" "$HOST_NAME" "$index" "$rel" \
            "$start" "$end" "$status" "${digest:--}" "$match" "${note:0:$NOTE_LIMIT}" >> "$RECORDS"
    done
    # At the end of its boot a PSC sends a small file of register values to the upload directory when
    # one is given and to the published directory otherwise. The row records the answer of the server:
    # refused (an error message came back), accepted, or error (no answer). The client time of the
    # downloads does not include this row.
    if [[ $UPLOAD == yes && $profile != blm ]]; then
        dump="$WORKDIR/dump-$index.txt"
        {
            printf 'register dump of run %s client %s\n' "$RUN" "$index"
            for line in {0..31}; do
                printf 'R%s=0x%08x\n' "$line" $(( (index + 1) * 65537 + line ))
            done
        } > "$dump"
        read -r digest _ < <(sha256sum -- "$dump")
        target="${UPLOAD_DIR:-$PUBLISHED_DIR}/register-dump-$index.txt"
        status=0
        start=$(now_ms)
        output=$(timeout "$FILE_TIMEOUT" "${wrap[@]}" "$CLIENT" --tftp-timeout "$TFTP_TIMEOUT" \
            --option "blksize $BLKSIZE" --put --local-file "$dump" \
            --remote-file "$target" "$SERVER" "$PORT" 2>&1) || status=$?
        end=$(now_ms)
        rm -f -- "$dump"
        if (( status == 0 )); then
            match=accepted
        elif [[ $output == *'error received from server'* ]]; then
            match=refused
        else
            match=error
        fi
        note=${output//[$'\t\r\n']/ }
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$RUN" "$HOST_NAME" "$index" "upload:register-dump-$index.txt" \
            "$start" "$end" "$status" "$digest" "$match" "${note:0:$NOTE_LIMIT}" >> "$RECORDS"
    fi
}

function run_client_mode {
    local i index offset pid rows expected_rows=0 failed=0
    local -a client_pids=() planned
    check_common
    [[ -n $START_MS ]] || fail '--start-ms is required'
    require_number --start-ms "$START_MS" 0
    [[ -n $TOTAL ]] || TOTAL=$CLIENTS
    require_number --total "$TOTAL" 1
    require_number --first-index "$FIRST_INDEX" 0
    [[ -x $CLIENT ]] || fail "Cannot execute client: $CLIENT"
    # In the shared mode every client of the host uses one namespace, so this script enters it once
    # and runs again from there, as the user, instead of entering it for every transfer.
    if [[ -n $NETNS_BASE && $NETNS_MODE == shared && -z ${LOADGEN_IN_NS:-} ]]; then
        exec sudo -n ip netns exec "lg$FIRST_INDEX" sudo -n -u "$(id -un)" env LOADGEN_IN_NS=1 \
            bash "$0" client "${ARGS[@]}"
    fi
    mkdir -p -- "$OUT"
    WORKDIR=$(mktemp -d "$OUT/work.XXXXXX")
    RECORDS="$OUT/$RUN.clients.tsv"
    HOST_NAME=$(hostname -s)
    USER_NAME=$(id -un)
    load_expected
    printf '%s\n' $'run\thost\tclient\tfile\tstart_ms\tend_ms\texit\tsha256\tmatch\tnote' > "$RECORDS"
    for (( i = 0; i < CLIENTS; i++ )); do
        index=$(( FIRST_INDEX + i ))
        offset=$(( index * WINDOW_MS / TOTAL ))
        fetch_profile "$index" "$offset" &
        client_pids+=("$!")
        read -ra planned <<< "${PROFILES[$(profile_of "$index")]}"
        expected_rows=$(( expected_rows + ${#planned[@]} ))
        if [[ $UPLOAD == yes && $(profile_of "$index") != blm ]]; then
            expected_rows=$(( expected_rows + 1 ))
        fi
    done
    for pid in "${client_pids[@]}"; do
        wait "$pid" || failed=1
    done
    rows=$(( $(wc -l < "$RECORDS") - 1 ))
    if (( failed != 0 || rows != expected_rows )); then
        printf '[FAIL] A client process ended abnormally or the records hold %s rows instead of %s\n' \
            "$rows" "$expected_rows" >&2
        exit 1
    fi
    rmdir -- "$WORKDIR"
}

# Prints the SHA-256 and the name, separated by a tab, of every register-dump-*.txt in the directory
# named by --dir, in the order of the names, and nothing when there is none.
function uploads_mode {
    local file digest
    [[ -n $UPLOADS_DIR ]] || { usage >&2; fail '--dir is required'; }
    [[ -d $UPLOADS_DIR && -r $UPLOADS_DIR ]] || fail "Cannot read directory: $UPLOADS_DIR"
    for file in "$UPLOADS_DIR"/register-dump-*.txt; do
        [[ -f $file ]] || continue
        read -r digest _ < <(sha256sum -- "$file")
        printf '%s\t%s\n' "$digest" "${file##*/}"
    done
}

# Writes one line per second to the file named by --out until it is killed: the time, the CPU
# jiffies in total and idle, the available memory, the threads of atftpd, and the bytes of the
# interface named by --parent.
function sample_mode {
    local user nice system idle iowait irq softirq steal available pid threads name rx tx rest rx_bytes tx_bytes
    local rcvbuf k
    local -a tasks fields header
    [[ -n $OUT ]] || { usage >&2; fail '--out is required'; }
    printf 'epoch_ms\tcpu_total\tcpu_idle\tmem_available_kb\tatftpd_threads\trx_bytes\ttx_bytes\tudp_rcvbuf_errors\n' > "$OUT"
    while true; do
        read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
        available=0
        while read -r name rest; do
            if [[ $name == MemAvailable: ]]; then
                available=${rest%% *}
            fi
        done < /proc/meminfo
        threads=0
        pid=$(pgrep -o -x atftpd || true)
        if [[ -n $pid && -d /proc/$pid/task ]]; then
            tasks=("/proc/$pid/task"/*)
            threads=${#tasks[@]}
        fi
        rx=0
        tx=0
        while read -r name rx_bytes _ _ _ _ _ _ _ tx_bytes _; do
            if [[ $name == "$PARENT:" ]]; then
                rx=$rx_bytes
                tx=$tx_bytes
            fi
        done < /proc/net/dev
        rcvbuf=0
        header=()
        while read -r -a fields; do
            if [[ ${fields[0]:-} != Udp: ]]; then
                continue
            fi
            if (( ${#header[@]} == 0 )); then
                header=("${fields[@]}")
                continue
            fi
            for k in "${!header[@]}"; do
                if [[ ${header[k]} == RcvbufErrors ]]; then
                    rcvbuf=${fields[k]}
                fi
            done
            header=()
        done < /proc/net/snmp
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(now_ms)" \
            $(( user + nice + system + idle + iowait + irq + softirq + steal )) "$idle" "$available" "$threads" "$rx" "$tx" \
            "$rcvbuf" >> "$OUT"
        sleep 1
    done
}

function remote_run {
    local target=$1
    shift
    ssh -o BatchMode=yes -o ConnectTimeout=10 -- "$target" "$@"
}

# Starts the sampler in a remote directory that already holds this script and prints its process id.
function sampler_start {
    local target=$1 dir=$2
    remote_run "$target" "cd $dir; nohup bash ./$(basename -- "$0") sample --out samples.tsv --parent $PARENT \
> /dev/null 2>&1 < /dev/null & echo \$!"
}

# Starts a packet capture of the UDP traffic (the first 96 bytes of each packet) in a remote directory
# and prints its process id. The statistics of tcpdump, which tell how many packets it missed, go to
# capture.txt when the process is stopped.
function capture_wait {
    local target=$1 pid=$2
    [[ $pid =~ ^[0-9]+$ ]] || return 0
    remote_run "$target" "for i in \$(seq 1 60); do kill -0 $pid 2> /dev/null || exit 0; sleep 0.5; done; exit 1"
}

function capture_start {
    local target=$1 dir=$2
    remote_run "$target" "cd $dir; nohup sudo -n tcpdump -i $PARENT -s 96 -B 65536 --immediate-mode -nn -w capture.pcap udp \
> /dev/null 2> capture.txt < /dev/null & echo \$!"
}

# Returns success when there was nothing to stop or the sampler was stopped, so the caller clears the
# process id only then and a failed stop is tried again by the cleanup.
function sampler_stop {
    local target=$1 pid=$2
    [[ $pid =~ ^[0-9]+$ ]] || return 0
    remote_run "$target" "kill $pid" > /dev/null 2>&1
}

# Runs when launch ends for any reason. It removes the namespaces and stops the samplers that this
# launch started on the client hosts and the server, and does nothing after the normal teardown.
function launch_cleanup {
    local i
    for (( i = 0; i < ${#HOSTS[@]}; i++ )); do
        if [[ -n $NETNS_BASE && -n ${REMOTE_DIRS[i]:-} && ${NS_DOWN_DONE[i]:-0} != 1 ]]; then
            if remote_run "${HOSTS[i]}" "cd ${REMOTE_DIRS[i]} && bash ./$(basename -- "$0") ns-down \
--clients ${COUNTS[i]} --first-index ${FIRSTS[i]} --netns-mode $NETNS_MODE" > /dev/null 2>&1; then
                NS_DOWN_DONE[i]=1
            fi
        fi
        if sampler_stop "${HOSTS[i]}" "${SAMPLE_PIDS[i]:-}"; then
            SAMPLE_PIDS[i]=''
        fi
    done
    if [[ -n $SERVER_SSH ]] && sampler_stop "$SERVER_SSH" "$SERVER_PID"; then
        SERVER_PID=''
    fi
    if [[ -n $SERVER_SSH ]] && sampler_stop "$SERVER_SSH" "$CAPTURE_PID"; then
        CAPTURE_PID=''
    fi
}

function launch_mode {
    local count base extra i n first=0 target remote start_ms t0 t1 remote_ms offset failed=0
    local -a offsets=() pids=()
    check_common
    check_safe 'the script name' "$(basename -- "$0")"
    if [[ -n $CAPTURE && $CAPTURE != yes ]]; then
        fail '--capture takes the value yes'
    fi
    if [[ $CAPTURE == yes && -z $SERVER_SSH ]]; then
        fail '--capture needs --server-ssh'
    fi
    (( ${#HOSTS[@]} > 0 )) || fail 'At least one --host is required'
    require_number --lead-s "$LEAD_S" 1
    trap launch_cleanup EXIT
    count=${#HOSTS[@]}
    mkdir -p -- "$OUT"
    base=$(( CLIENTS / count ))
    extra=$(( CLIENTS % count ))
    for (( i = 0; i < count; i++ )); do
        n=$base
        (( i < extra )) && n=$(( n + 1 ))
        COUNTS+=("$n")
        FIRSTS+=("$first")
        first=$(( first + n ))
    done
    printf 'host\toffset_ms\n' > "$OUT/$RUN.clock.tsv"
    for (( i = 0; i < count; i++ )); do
        target=${HOSTS[i]}
        remote=$(remote_run "$target" mktemp -d /var/tmp/loadgen.XXXXXX)
        REMOTE_DIRS+=("$remote")
        scp -q -o BatchMode=yes -- "$0" "$EXPECTED_FILE" "$target:$remote/"
        t0=$(now_ms)
        remote_ms=$(remote_run "$target" date +%s%3N)
        t1=$(now_ms)
        offset=$(( remote_ms - (t0 + t1) / 2 ))
        offsets+=("$offset")
        printf '%s\t%s\n' "$target" "$offset" >> "$OUT/$RUN.clock.tsv"
        if [[ -n $NETNS_BASE ]]; then
            remote_run "$target" "cd $remote && bash ./$(basename -- "$0") ns-up --clients ${COUNTS[i]} \
--first-index ${FIRSTS[i]} --netns-base $NETNS_BASE --netns-prefix $NETNS_PREFIX --netns-mode $NETNS_MODE \
--netns-slot $i --parent $PARENT" > /dev/null \
                || fail "Namespace setup failed on $target"
        fi
    done
    start_ms=$(( $(now_ms) + LEAD_S * 1000 ))
    for (( i = 0; i < count; i++ )); do
        SAMPLE_PIDS+=("$(sampler_start "${HOSTS[i]}" "${REMOTE_DIRS[i]}")")
    done
    if [[ -n $SERVER_SSH ]]; then
        SERVER_DIR=$(remote_run "$SERVER_SSH" mktemp -d /var/tmp/loadgen-sample.XXXXXX)
        scp -q -o BatchMode=yes -- "$0" "$SERVER_SSH:$SERVER_DIR/"
        SERVER_PID=$(sampler_start "$SERVER_SSH" "$SERVER_DIR")
        if [[ $CAPTURE == yes ]]; then
            CAPTURE_PID=$(capture_start "$SERVER_SSH" "$SERVER_DIR")
            sleep 1
        fi
    fi
    (( $(now_ms) + 2000 < start_ms )) || fail 'The setup took longer than the lead time; use a larger --lead-s'
    for (( i = 0; i < count; i++ )); do
        target=${HOSTS[i]}
        remote=${REMOTE_DIRS[i]}
        remote_run "$target" "cd $remote && bash ./$(basename -- "$0") client --server $SERVER --port $PORT \
--profile $PROFILE --clients ${COUNTS[i]} --run $RUN --out . --expected $(basename -- "$EXPECTED_FILE") \
--start-ms $(( start_ms + offsets[i] )) --total $CLIENTS --first-index ${FIRSTS[i]} --window-ms $WINDOW_MS \
--client $CLIENT --blksize $BLKSIZE --tftp-timeout $TFTP_TIMEOUT \
${NETNS_BASE:+--netns-base $NETNS_BASE --netns-mode $NETNS_MODE} ${UPLOAD:+--upload $UPLOAD} \
${UPLOAD_DIR:+--upload-dir $UPLOAD_DIR}" &
        pids+=($!)
    done
    for (( i = 0; i < count; i++ )); do
        wait "${pids[i]}" || { printf '[FAIL] Client mode failed on %s\n' "${HOSTS[i]}" >&2; failed=1; }
    done
    for (( i = 0; i < count; i++ )); do
        if sampler_stop "${HOSTS[i]}" "${SAMPLE_PIDS[i]}"; then
            SAMPLE_PIDS[i]=''
        else
            failed=1
        fi
    done
    if sampler_stop "${SERVER_SSH:-none}" "$SERVER_PID"; then
        SERVER_PID=''
    else
        failed=1
    fi
    # tcpdump still holds packets the kernel received at the end of the load, so it gets time to read
    # them before it is stopped, and the capture is complete only when the process has ended. The
    # process id is kept when the stop or the wait fails, so the cleanup tries to stop it again.
    if [[ -n $CAPTURE_PID ]]; then
        sleep 3
        if sampler_stop "$SERVER_SSH" "$CAPTURE_PID" && capture_wait "$SERVER_SSH" "$CAPTURE_PID"; then
            CAPTURE_PID=''
        else
            failed=1
        fi
    fi
    for (( i = 0; i < count; i++ )); do
        if [[ -n $NETNS_BASE ]]; then
            if remote_run "${HOSTS[i]}" "cd ${REMOTE_DIRS[i]} && bash ./$(basename -- "$0") ns-down --clients ${COUNTS[i]} \
--first-index ${FIRSTS[i]} --netns-mode $NETNS_MODE" > /dev/null; then
                NS_DOWN_DONE[i]=1
            else
                failed=1
            fi
        fi
        (( failed == 0 )) || continue
        scp -q -o BatchMode=yes -- "${HOSTS[i]}:${REMOTE_DIRS[i]}/$RUN.clients.tsv" "$OUT/$RUN.host$i.clients.tsv"
        scp -q -o BatchMode=yes -- "${HOSTS[i]}:${REMOTE_DIRS[i]}/samples.tsv" "$OUT/$RUN.host$i.samples.tsv" || failed=1
        remote_run "${HOSTS[i]}" "rm -rf -- ${REMOTE_DIRS[i]}"
    done
    if [[ -n $SERVER_SSH ]]; then
        # The files the server holds are read when the clients have ended and before the work directory
        # that holds this script is removed.
        if [[ -n $UPLOAD_DIR ]]; then
            remote_run "$SERVER_SSH" "cd $SERVER_DIR && bash ./$(basename -- "$0") uploads --dir $SERVER_ROOT/$UPLOAD_DIR" \
                > "$OUT/$RUN.server.uploads.tsv" || failed=1
        fi
        remote_run "$SERVER_SSH" "sudo journalctl -u atftpd.service --since @$(( start_ms / 1000 - 5 )) \
--until @$(( $(now_ms) / 1000 + 2 )) --no-pager" > "$OUT/$RUN.server.log" || failed=1
        scp -q -o BatchMode=yes -- "$SERVER_SSH:$SERVER_DIR/samples.tsv" "$OUT/$RUN.server.samples.tsv" || failed=1
        if [[ $CAPTURE == yes ]]; then
            scp -q -o BatchMode=yes -- "$SERVER_SSH:$SERVER_DIR/capture.pcap" "$OUT/$RUN.server.pcap" || failed=1
            scp -q -o BatchMode=yes -- "$SERVER_SSH:$SERVER_DIR/capture.txt" "$OUT/$RUN.server.capture.txt" || failed=1
        fi
        remote_run "$SERVER_SSH" "rm -rf -- $SERVER_DIR"
    fi
    (( failed == 0 )) || fail 'The run failed; the remote work directories are kept for inspection'
    {
        printf 'run\t%s\nserver\t%s\nport\t%s\nprofile\t%s\nclients\t%s\n' "$RUN" "$SERVER" "$PORT" "$PROFILE" "$CLIENTS"
        printf 'client_hosts\t%s\nclients_per_host\t%s\n' "$count" "${COUNTS[*]}"
        printf 'blksize\t%s\ntftp_timeout_s\t%s\nstart_window_ms\t%s\nstart_ms\t%s\n' \
            "$BLKSIZE" "$TFTP_TIMEOUT" "$WINDOW_MS" "$start_ms"
        printf 'netns_base\t%s\nnetns_prefix\t%s\nnetns_mode\t%s\n' "${NETNS_BASE:-none}" "$NETNS_PREFIX" "$NETNS_MODE"
        printf 'upload\t%s\n' "${UPLOAD:-no}"
        printf 'upload_dir\t%s\n' "${UPLOAD_DIR:-none}"
    } > "$OUT/$RUN.settings.tsv"
    printf '[DONE] run %s: %s clients on %s hosts; records in %s\n' "$RUN" "$CLIENTS" "$count" "$OUT"
}

function main {
    local mode=${1:-}
    case "$mode" in
        -h|--help|'') usage; return ;;
        client|launch|ns-up|ns-down|sample|uploads) shift ;;
        *) fail "Unknown mode: $mode" ;;
    esac
    ARGS=("$@")
    parse_options "$@"
    normalize_numbers
    case "$mode" in
        client) run_client_mode ;;
        launch) launch_mode ;;
        ns-up) ns_up_mode ;;
        ns-down) ns_down_mode ;;
        sample) sample_mode ;;
        uploads) uploads_mode ;;
    esac
}

main "$@"
