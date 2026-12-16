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
declare NETNS_BASE='' NETNS_PREFIX=24 NETNS_MODE=each PARENT=eth0 USER_NAME='' SERVER_SSH=''
declare -a HOSTS=()

function fail {
    printf '[FAIL] %s\n' "$*" >&2
    exit 1
}

function usage {
    cat <<'EOF'
Usage:
  loadgen.bash client --server HOST --profile NAME --clients N --run RUN --out DIR \
      --expected FILE --start-ms EPOCH_MS [--total N] [--first-index N] [--window-ms MS] \
      [--port PORT] [--client PATH] [--blksize N] [--tftp-timeout SEC] [--netns-base ADDRESS]
  loadgen.bash launch --host USER@HOST [--host USER@HOST ...] --server HOST --profile NAME \
      --clients N --run RUN --out DIR --expected FILE [--lead-s SEC] [--window-ms MS] \
      [--port PORT] [--client PATH] [--blksize N] [--tftp-timeout SEC] \
      [--netns-base ADDRESS] [--netns-prefix LEN] [--netns-mode each|shared] [--parent INTERFACE] \
      [--server-ssh USER@HOST]
  loadgen.bash ns-up --clients N --first-index N --netns-base ADDRESS [--netns-prefix LEN] \
      [--netns-mode each|shared] [--parent INTERFACE]
  loadgen.bash ns-down --clients N --first-index N [--netns-mode each|shared]

Profiles: blm, psc-off, psc-on. Times are Unix epoch milliseconds.
With --netns-base and the mode each, client number I runs in its own network namespace lgI with the
address ADDRESS + I, so the server sees one source address per client. With the mode shared, every
client of a host runs in one namespace with one address. The ns modes need sudo.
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
            --server-ssh) SERVER_SSH=$2 ;;
            --parent) PARENT=$2 ;;
            --host) HOSTS+=("$2") ;;
            *) fail "Unknown argument: $option" ;;
        esac
        shift 2
    done
}

function check_common {
    [[ -n $SERVER && -n $PROFILE && -n $CLIENTS && -n $RUN && -n $OUT && -n $EXPECTED_FILE ]] ||
        { usage >&2; fail 'Required arguments are missing'; }
    [[ -n ${PROFILES[$PROFILE]:-} ]] || fail "Unknown profile: $PROFILE"
    [[ $RUN =~ ^[A-Za-z0-9._-]+$ ]] || fail 'The run name may hold only letters, digits, dot, underscore, hyphen'
    [[ $SERVER =~ ^[A-Za-z0-9._@:-]+$ ]] || fail 'The server name holds an unexpected character'
    require_number --clients "$CLIENTS" 1
    require_number --port "$PORT" 1
    require_number --blksize "$BLKSIZE" 8
    require_number --tftp-timeout "$TFTP_TIMEOUT" 1
    require_number --window-ms "$WINDOW_MS" 0
    [[ -f $EXPECTED_FILE && -r $EXPECTED_FILE ]] || fail "Cannot read expected file: $EXPECTED_FILE"
    if [[ -n $NETNS_BASE ]]; then
        check_netns
    fi
}

function ip_to_int {
    local octet value=0
    local -a octets
    IFS=. read -ra octets <<< "$1"
    (( ${#octets[@]} == 4 )) || fail "Not an IPv4 address: $1"
    for octet in "${octets[@]}"; do
        [[ $octet =~ ^[0-9]{1,3}$ ]] || fail "Not an IPv4 address: $1"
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
    [[ $PARENT =~ ^[A-Za-z0-9._-]{1,15}$ ]] || fail '--parent holds an unexpected character'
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
    for (( i = 0; i < total; i++ )); do
        index=$(( FIRST_INDEX + i ))
        address=$(int_to_ip $(( base + index )))
        sudo -n ip netns add "lg$index"
        sudo -n ip link add "lgv$index" link "$PARENT" type ipvlan mode l2
        sudo -n ip link set "lgv$index" netns "lg$index"
        sudo -n ip netns exec "lg$index" ip addr add "$address/$NETNS_PREFIX" dev "lgv$index"
        sudo -n ip netns exec "lg$index" ip link set "lgv$index" up
        sudo -n ip netns exec "lg$index" ip link set lo up
    done
    printf '[DONE] %s namespaces from lg%s with the addresses from %s (%s)\n' "$total" "$FIRST_INDEX" \
        "$(int_to_ip $(( base + FIRST_INDEX )))" "$NETNS_MODE"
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

function fetch_profile {
    local index=$1 offset=$2 recv rel start end status digest match note output space=$1
    local -a files wrap=()
    read -ra files <<< "${PROFILES[$PROFILE]}"
    recv="$WORKDIR/recv-$index"
    if [[ -n $NETNS_BASE ]]; then
        if [[ $NETNS_MODE == shared ]]; then
            space=$FIRST_INDEX
        fi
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
}

function run_client_mode {
    local i index offset
    check_common
    [[ -n $START_MS ]] || fail '--start-ms is required'
    require_number --start-ms "$START_MS" 0
    [[ -n $TOTAL ]] || TOTAL=$CLIENTS
    require_number --total "$TOTAL" 1
    require_number --first-index "$FIRST_INDEX" 0
    [[ -x $CLIENT ]] || fail "Cannot execute client: $CLIENT"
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
    done
    wait
    rmdir -- "$WORKDIR"
}

function remote_run {
    local target=$1
    shift
    ssh -o BatchMode=yes -o ConnectTimeout=10 -- "$target" "$@"
}

function launch_mode {
    local count base extra i n first=0 target remote start_ms t0 t1 remote_ms offset failed=0
    local -a remote_dirs=() offsets=() pids=() counts=() firsts=()
    check_common
    (( ${#HOSTS[@]} > 0 )) || fail 'At least one --host is required'
    require_number --lead-s "$LEAD_S" 1
    count=${#HOSTS[@]}
    mkdir -p -- "$OUT"
    base=$(( CLIENTS / count ))
    extra=$(( CLIENTS % count ))
    for (( i = 0; i < count; i++ )); do
        n=$base
        (( i < extra )) && n=$(( n + 1 ))
        counts+=("$n")
        firsts+=("$first")
        first=$(( first + n ))
    done
    printf 'host\toffset_ms\n' > "$OUT/$RUN.clock.tsv"
    for (( i = 0; i < count; i++ )); do
        target=${HOSTS[i]}
        remote=$(remote_run "$target" mktemp -d /var/tmp/loadgen.XXXXXX)
        remote_dirs+=("$remote")
        scp -q -o BatchMode=yes -- "$0" "$EXPECTED_FILE" "$target:$remote/"
        t0=$(now_ms)
        remote_ms=$(remote_run "$target" date +%s%3N)
        t1=$(now_ms)
        offset=$(( remote_ms - (t0 + t1) / 2 ))
        offsets+=("$offset")
        printf '%s\t%s\n' "$target" "$offset" >> "$OUT/$RUN.clock.tsv"
        if [[ -n $NETNS_BASE ]]; then
            remote_run "$target" "cd $remote && bash ./$(basename -- "$0") ns-up --clients ${counts[i]} \
--first-index ${firsts[i]} --netns-base $NETNS_BASE --netns-prefix $NETNS_PREFIX --netns-mode $NETNS_MODE \
--parent $PARENT" > /dev/null \
                || fail "Namespace setup failed on $target"
        fi
    done
    start_ms=$(( $(now_ms) + LEAD_S * 1000 ))
    for (( i = 0; i < count; i++ )); do
        target=${HOSTS[i]}
        remote=${remote_dirs[i]}
        remote_run "$target" "cd $remote && bash ./$(basename -- "$0") client --server $SERVER --port $PORT \
--profile $PROFILE --clients ${counts[i]} --run $RUN --out . --expected $(basename -- "$EXPECTED_FILE") \
--start-ms $(( start_ms + offsets[i] )) --total $CLIENTS --first-index ${firsts[i]} --window-ms $WINDOW_MS \
--client $CLIENT --blksize $BLKSIZE --tftp-timeout $TFTP_TIMEOUT \
${NETNS_BASE:+--netns-base $NETNS_BASE --netns-mode $NETNS_MODE}" &
        pids+=($!)
    done
    for (( i = 0; i < count; i++ )); do
        wait "${pids[i]}" || { printf '[FAIL] Client mode failed on %s\n' "${HOSTS[i]}" >&2; failed=1; }
    done
    for (( i = 0; i < count; i++ )); do
        if [[ -n $NETNS_BASE ]]; then
            remote_run "${HOSTS[i]}" "cd ${remote_dirs[i]} && bash ./$(basename -- "$0") ns-down --clients ${counts[i]} \
--first-index ${firsts[i]} --netns-mode $NETNS_MODE" > /dev/null || failed=1
        fi
        (( failed == 0 )) || continue
        scp -q -o BatchMode=yes -- "${HOSTS[i]}:${remote_dirs[i]}/$RUN.clients.tsv" "$OUT/$RUN.host$i.clients.tsv"
        remote_run "${HOSTS[i]}" "rm -rf -- ${remote_dirs[i]}"
    done
    if [[ -n $SERVER_SSH ]]; then
        remote_run "$SERVER_SSH" "sudo journalctl -u atftpd.service --since @$(( start_ms / 1000 - 5 )) \
--until @$(( $(now_ms) / 1000 + 2 )) --no-pager" > "$OUT/$RUN.server.log" || failed=1
    fi
    (( failed == 0 )) || fail 'The run failed; the remote work directories are kept for inspection'
    {
        printf 'run\t%s\nserver\t%s\nport\t%s\nprofile\t%s\nclients\t%s\n' "$RUN" "$SERVER" "$PORT" "$PROFILE" "$CLIENTS"
        printf 'client_hosts\t%s\nclients_per_host\t%s\n' "$count" "${counts[*]}"
        printf 'blksize\t%s\ntftp_timeout_s\t%s\nstart_window_ms\t%s\nstart_ms\t%s\n' \
            "$BLKSIZE" "$TFTP_TIMEOUT" "$WINDOW_MS" "$start_ms"
        printf 'netns_base\t%s\nnetns_prefix\t%s\nnetns_mode\t%s\n' "${NETNS_BASE:-none}" "$NETNS_PREFIX" "$NETNS_MODE"
    } > "$OUT/$RUN.settings.tsv"
    printf '[DONE] run %s: %s clients on %s hosts; records in %s\n' "$RUN" "$CLIENTS" "$count" "$OUT"
}

function main {
    local mode=${1:-}
    case "$mode" in
        -h|--help|'') usage; return ;;
        client|launch|ns-up|ns-down) shift ;;
        *) fail "Unknown mode: $mode" ;;
    esac
    parse_options "$@"
    case "$mode" in
        client) run_client_mode ;;
        launch) launch_mode ;;
        ns-up) ns_up_mode ;;
        ns-down) ns_down_mode ;;
    esac
}

main "$@"
