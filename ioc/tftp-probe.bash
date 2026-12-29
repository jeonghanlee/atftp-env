#!/bin/bash -p

# Probe executor of the TFTP monitoring IOC, as specified in docs/IOC_MONITORING.md.
# Downloads the probe file once per interval with the atftp client, classifies the outcome, and
# writes the result to the IOC that started it. Ends within one second after that IOC.
# The settings arrive in the environment, see tftp-monitor.iocsh and st.cmd.example.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
export LC_ALL=C
unset BASH_ENV ENV

readonly RESULT_SUCCESS=0 RESULT_MISMATCH=1 RESULT_SERVER_ERROR=2 RESULT_TIMEOUT=3 RESULT_UNCLASSIFIED=4
readonly CLIENT_ATTEMPTS=6
readonly REASON_LENGTH=39
declare RESULT='' REASON='' ELAPSED='' CAPUT='' IOC_START='' CLIENT_PID='' WORK_FILE='' WATCHER_PID='' PAUSE_PID=''

function log {
    printf 'tftp-probe: %s\n' "$1" >&2
}

function refuse {
    log "setting $1 $2; no probe is started"
    exit 1
}

function require_number {
    local name=$1 value=${!1:-}
    [[ $value =~ ^[1-9][0-9]{0,5}$ ]] || refuse "$name" 'must be a whole number of at least 1'
}

# Checks every setting before the first probe; each message names the setting.
function check_settings {
    [[ ${IOC_PID:-} =~ ^[0-9]+$ ]] || refuse IOC_PID 'must be the process ID of the IOC'
    [[ ${RSRV_SERVER_PORT:-} =~ ^[0-9]+$ ]] || refuse RSRV_SERVER_PORT 'must be the TCP port of the Channel Access server of the IOC'
    [[ -n ${TFTP_MONITOR_PREFIX:-} && ! $TFTP_MONITOR_PREFIX =~ [[:space:]] ]] \
        || refuse TFTP_MONITOR_PREFIX 'must be the PV prefix without white space'
    [[ ${TFTP_PROBE_HOST:-} =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$ ]] \
        || refuse TFTP_PROBE_HOST 'must be a host name or an IPv4 address'
    [[ ${TFTP_PROBE_FILE:-} =~ ^[A-Za-z0-9_][A-Za-z0-9_./-]*$ && ! /$TFTP_PROBE_FILE/ =~ /\.\.?/ ]] \
        || refuse TFTP_PROBE_FILE 'must be a relative path without .. or white space'
    [[ ${TFTP_PROBE_SHA256:-} =~ ^[0-9a-f]{64}$ ]] \
        || refuse TFTP_PROBE_SHA256 'must be 64 lowercase hexadecimal digits'
    require_number TFTP_PROBE_PORT
    (( TFTP_PROBE_PORT <= 65535 )) || refuse TFTP_PROBE_PORT 'must be at most 65535'
    require_number TFTP_PROBE_CLIENT_TIMEOUT
    require_number TFTP_PROBE_BOUND
    require_number TFTP_PROBE_INTERVAL
    require_number TFTP_PROBE_STALE_LIMIT
    (( TFTP_PROBE_BOUND > CLIENT_ATTEMPTS * TFTP_PROBE_CLIENT_TIMEOUT )) \
        || refuse TFTP_PROBE_BOUND "must be longer than $CLIENT_ATTEMPTS times TFTP_PROBE_CLIENT_TIMEOUT"
    (( TFTP_PROBE_INTERVAL > TFTP_PROBE_BOUND )) \
        || refuse TFTP_PROBE_INTERVAL 'must be longer than TFTP_PROBE_BOUND'
    (( TFTP_PROBE_STALE_LIMIT > TFTP_PROBE_INTERVAL + TFTP_PROBE_BOUND )) \
        || refuse TFTP_PROBE_STALE_LIMIT 'must be longer than TFTP_PROBE_INTERVAL plus TFTP_PROBE_BOUND'
    [[ ${TFTP_PROBE_CLIENT:-} == /* && -f $TFTP_PROBE_CLIENT && -x $TFTP_PROBE_CLIENT ]] \
        || refuse TFTP_PROBE_CLIENT 'must be the absolute path of the atftp client'
    [[ ${TFTP_PROBE_WORK_DIR:-} == /* ]] || refuse TFTP_PROBE_WORK_DIR 'must be an absolute path'
}

# The directory holds only files of the executor, so no other account may write there.
function prepare_work_dir {
    [[ -d $TFTP_PROBE_WORK_DIR ]] || mkdir -m 0700 -- "$TFTP_PROBE_WORK_DIR" \
        || refuse TFTP_PROBE_WORK_DIR 'cannot be created'
    [[ ! -L $TFTP_PROBE_WORK_DIR && -O $TFTP_PROBE_WORK_DIR \
        && -z $(find "$TFTP_PROBE_WORK_DIR" -maxdepth 0 -perm /022) ]] \
        || refuse TFTP_PROBE_WORK_DIR 'must be a directory of this account that no other account can write'
}

# caput comes from the EPICS base of the IOC. It connects to the loopback address, which is the only
# source that the IOC accepts a result from, and to the TCP port that the IOC sets in
# RSRV_SERVER_PORT. A search by UDP could reach another IOC on the host, because IOCs share that port.
function find_ioc {
    local ioc
    ioc=$(readlink -f "/proc/$IOC_PID/exe") || refuse IOC_PID 'names no running process'
    CAPUT=${TFTP_PROBE_CAPUT:-${ioc%/*}/caput}
    [[ -f $CAPUT && -x $CAPUT ]] || refuse TFTP_PROBE_CAPUT 'must be the absolute path of caput'
    IOC_START=$(process_start "$IOC_PID") || refuse IOC_PID 'names no running process'
    export EPICS_CA_ADDR_LIST='' EPICS_CA_AUTO_ADDR_LIST=NO
    export EPICS_CA_NAME_SERVERS="127.0.0.1:$RSRV_SERVER_PORT"
}

# Prints the start time of a process, which tells it from a later process with the same ID.
function process_start {
    local stat
    stat=$(cat "/proc/$1/stat" 2>/dev/null) || return 1
    read -r -a stat <<< "${stat##*) }"
    printf '%s' "${stat[19]}"
}

# Ends the executor when the IOC is gone.
function watch_ioc {
    while [[ $(process_start "$IOC_PID") == "$IOC_START" ]]; do sleep 1; done
    kill -TERM "$1" 2>/dev/null || true
}

function cleanup {
    local status=$?
    trap - EXIT TERM INT HUP
    if [[ -n $WATCHER_PID ]]; then kill "$WATCHER_PID" 2>/dev/null || true; fi
    if [[ -n $PAUSE_PID ]]; then kill "$PAUSE_PID" 2>/dev/null || true; fi
    if [[ -n $CLIENT_PID ]]; then
        kill "$CLIENT_PID" 2>/dev/null || true
        wait "$CLIENT_PID" 2>/dev/null || true
    fi
    remove_work_files
    exit "$status"
}

# Removes the files of this probe and every file that a probe left more than the execution bound ago.
function remove_work_files {
    if [[ -n $WORK_FILE ]]; then rm -f -- "$WORK_FILE" "$WORK_FILE.out"; fi
    find "$TFTP_PROBE_WORK_DIR" -maxdepth 1 -type f -name 'probe.*' \
        ! -newermt "@$(( $(date +%s) - TFTP_PROBE_BOUND ))" -delete || log 'old work files could not be removed'
}

# Sleeps for the given microseconds; a signal ends the wait at once.
function pause {
    local microseconds=$1
    (( microseconds > 0 )) || return 0
    sleep "$((microseconds / 1000000)).$(printf '%06d' "$((microseconds % 1000000))")" &
    PAUSE_PID=$!
    wait "$PAUSE_PID" || true
    PAUSE_PID=''
}

# Prints the current time in microseconds since the epoch.
function now {
    date +%s%6N
}

# Classifies one ended client in the order of the design.
function classify {
    local status=$1 output=$2 digest
    RESULT=$RESULT_UNCLASSIFIED
    REASON=''
    if (( status == 0 )); then
        digest=$(sha256sum < "$WORK_FILE") || return 0
        RESULT=$RESULT_MISMATCH
        if [[ ${digest%% *} == "$TFTP_PROBE_SHA256" ]]; then RESULT=$RESULT_SUCCESS; fi
    elif (( status == 255 )); then
        if [[ $output =~ (^|$'\n')'tftp: error received from server <'([^$'\n']*)'>' ]]; then
            RESULT=$RESULT_SERVER_ERROR
            REASON=${BASH_REMATCH[2]:0:REASON_LENGTH}
            REASON=${REASON//[^[:print:]]/?}
        elif [[ $output == *'timeout: retrying'* && $output == *'tftp: aborting'* ]]; then
            RESULT=$RESULT_TIMEOUT
        fi
    fi
}

# Runs one probe. timeout enforces the execution bound, also when this script is gone.
function probe {
    local start=$1 status=0 end
    WORK_FILE="$TFTP_PROBE_WORK_DIR/probe.$IOC_PID.$start"
    timeout --kill-after=1 "$TFTP_PROBE_BOUND" "$TFTP_PROBE_CLIENT" \
        --tftp-timeout "$TFTP_PROBE_CLIENT_TIMEOUT" --get --remote-file "$TFTP_PROBE_FILE" \
        --local-file "$WORK_FILE" "$TFTP_PROBE_HOST" "$TFTP_PROBE_PORT" > "$WORK_FILE.out" 2>&1 < /dev/null &
    CLIENT_PID=$!
    wait "$CLIENT_PID" || status=$?
    CLIENT_PID=''
    end=$(now)
    ELAPSED="$(( (end - start) / 1000000 )).$(printf '%06d' "$(( (end - start) % 1000000 ))")"
    classify "$status" "$(tr -d '\0' < "$WORK_FILE.out")"
    if (( RESULT == RESULT_UNCLASSIFIED )); then
        log "unclassified failure, exit status $status: $(head -c 200 "$WORK_FILE.out" | tr '\n' ' ')"
    fi
}

function put {
    "$CAPUT" -t -w 2 -- "$TFTP_MONITOR_PREFIX$1" "$2" > /dev/null
}

# Writes a complete result; the IOC takes it with the last write. After a failed write the result is
# dropped, and the PVs turn stale when no later one arrives.
function publish {
    put In:Result "$RESULT" && put In:Reason "$REASON" && put In:Elapsed "$ELAPSED" || return 1
    if (( RESULT == RESULT_SUCCESS )); then put In:Success "$(date -u +%Y-%m-%dT%H:%M:%SZ)" || return 1; fi
    put In:Commit.PROC 1
}

function main {
    local start next interval
    check_settings
    find_ioc
    prepare_work_dir
    trap cleanup EXIT
    trap 'exit 0' TERM INT HUP
    watch_ioc "$$" &
    WATCHER_PID=$!
    interval=$(( TFTP_PROBE_INTERVAL * 1000000 ))
    next=$(now)
    while true; do
        start=$(now)
        probe "$start"
        publish || log 'the result could not be written to the IOC'
        remove_work_files
        next=$(( next + interval ))
        # After a pause of the executor the schedule starts again instead of catching up.
        if (( next < $(now) )); then next=$(now); fi
        pause "$(( next - $(now) ))"
    done
}

main
