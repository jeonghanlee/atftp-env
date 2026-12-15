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
      [--port PORT] [--client PATH] [--blksize N] [--tftp-timeout SEC]
  loadgen.bash launch --host USER@HOST [--host USER@HOST ...] --server HOST --profile NAME \
      --clients N --run RUN --out DIR --expected FILE [--lead-s SEC] [--window-ms MS] \
      [--port PORT] [--client PATH] [--blksize N] [--tftp-timeout SEC]

Profiles: blm, psc-off, psc-on. Times are Unix epoch milliseconds.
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
    local index=$1 offset=$2 recv rel start end status digest match note output
    local -a files
    read -ra files <<< "${PROFILES[$PROFILE]}"
    recv="$WORKDIR/recv-$index"
    sleep_until $(( START_MS + offset ))
    for rel in "${files[@]}"; do
        rm -f -- "$recv"
        status=0
        start=$(now_ms)
        output=$(timeout "$FILE_TIMEOUT" "$CLIENT" --tftp-timeout "$TFTP_TIMEOUT" \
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
    local count base extra i n first=0 target remote start_ms t0 t1 remote_ms offset
    local -a remote_dirs=() offsets=() pids=() counts=()
    check_common
    (( ${#HOSTS[@]} > 0 )) || fail 'At least one --host is required'
    require_number --lead-s "$LEAD_S" 1
    count=${#HOSTS[@]}
    mkdir -p -- "$OUT"
    base=$(( CLIENTS / count ))
    extra=$(( CLIENTS % count ))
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
    done
    start_ms=$(( $(now_ms) + LEAD_S * 1000 ))
    for (( i = 0; i < count; i++ )); do
        n=$base
        (( i < extra )) && n=$(( n + 1 ))
        counts+=("$n")
        target=${HOSTS[i]}
        remote=${remote_dirs[i]}
        remote_run "$target" "cd $remote && bash ./$(basename -- "$0") client --server $SERVER --port $PORT \
--profile $PROFILE --clients $n --run $RUN --out . --expected $(basename -- "$EXPECTED_FILE") \
--start-ms $(( start_ms + offsets[i] )) --total $CLIENTS --first-index $first --window-ms $WINDOW_MS \
--client $CLIENT --blksize $BLKSIZE --tftp-timeout $TFTP_TIMEOUT" &
        pids+=($!)
        first=$(( first + n ))
    done
    for (( i = 0; i < count; i++ )); do
        wait "${pids[i]}" || fail "Client mode failed on ${HOSTS[i]}"
    done
    for (( i = 0; i < count; i++ )); do
        scp -q -o BatchMode=yes -- "${HOSTS[i]}:${remote_dirs[i]}/$RUN.clients.tsv" "$OUT/$RUN.host$i.clients.tsv"
        remote_run "${HOSTS[i]}" "rm -rf -- ${remote_dirs[i]}"
    done
    {
        printf 'run\t%s\nserver\t%s\nport\t%s\nprofile\t%s\nclients\t%s\n' "$RUN" "$SERVER" "$PORT" "$PROFILE" "$CLIENTS"
        printf 'client_hosts\t%s\nclients_per_host\t%s\n' "$count" "${counts[*]}"
        printf 'blksize\t%s\ntftp_timeout_s\t%s\nstart_window_ms\t%s\nstart_ms\t%s\n' \
            "$BLKSIZE" "$TFTP_TIMEOUT" "$WINDOW_MS" "$start_ms"
    } > "$OUT/$RUN.settings.tsv"
    printf '[DONE] run %s: %s clients on %s hosts; records in %s\n' "$RUN" "$CLIENTS" "$count" "$OUT"
}

function main {
    local mode=${1:-}
    case "$mode" in
        -h|--help|'') usage; return ;;
        client|launch) shift ;;
        *) fail "Unknown mode: $mode" ;;
    esac
    parse_options "$@"
    if [[ $mode == client ]]; then
        run_client_mode
    else
        launch_mode
    fi
}

main "$@"
