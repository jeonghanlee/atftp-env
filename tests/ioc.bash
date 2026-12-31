#!/bin/bash -p

# Runs the acceptance tests of docs/IOC_MONITORING.md: a real IOC with the shipped monitor in one
# container probes the service that the role installed in another one, across a Docker network with
# firewalld rules for the address of the IOC. The intervals are shorter than the defaults.
# Requires docker, ansible-playbook, and the community.docker collection on this host.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
# shellcheck source=tests/lib.bash
source "${BASH_SOURCE[0]%/*}/lib.bash"

readonly SERVER_IMAGE=atftp-role-base:8.10
readonly IOC_IMAGE=jeonghanlee/rocky8-epics:1.5.0
readonly BASE=/opt/epics/1.5.0/rocky-8.10/7.0.10/base/bin/linux-x86_64
readonly NETWORK=atftp-ioc-net SUBNET=192.0.2.0/24
readonly SERVER_ADDRESS=192.0.2.10 IOC_ADDRESS=192.0.2.20
readonly SERVER=atftp-ioc-server IOC=atftp-ioc-client
readonly PROBE_FILE=probe.txt
readonly CLIENT_TIMEOUT=1 BOUND=7 INTERVAL=8 STALE_LIMIT=16
readonly DROP_RULE="rule priority=\"-1\" family=\"ipv4\" source address=\"$IOC_ADDRESS\" service name=\"tftp\" drop"
readonly SIX_PVS=(ProbeResult ProbeReason ProbeElapsed Failures LastSuccess SuccessAge)
readonly PLAY_TIMEOUT=1800
# The longest wait in seconds for what has to happen. It gives no limit to the product; it ends a
# wait for what never happens.
readonly WAIT_LIMIT=60
# Where the CA clients of this script find the monitor; empty while no other IOC runs on the host.
declare -a CA_ROUTE=()

function cleanup {
    local status=$?
    if [[ -n $WORKSPACE ]]; then docker cp "$IOC:/ioc/ioc.log" "$WORKSPACE/ioc.log" >/dev/null 2>&1 || true; fi
    docker rm --force "$SERVER" "$IOC" >/dev/null 2>&1 || true
    docker network rm "$NETWORK" >/dev/null 2>&1 || true
    if (( TEST_FAILED != 0 )); then status=1; fi
    finish "$status"
    if (( status == 0 )); then printf '%s\n' 'PASS: monitoring IOC against the TFTP service on Rocky Linux 8.10 containers'; fi
    exit "$status"
}

function in_server { docker exec "$SERVER" "$@"; }
function in_ioc { docker exec "$IOC" "$@"; }

# Prints value and severity of a PV as "value|severity"; an undefined value has its own severity.
function pv {
    docker exec "${CA_ROUTE[@]}" "$IOC" "$BASE/caget" -w 2 -t -F '|' -n "MON:$1" "MON:$1.SEVR" 2>/dev/null | paste -sd'|'
}

function pv_is {
    local actual
    actual=$(pv "$1")
    [[ $actual == "$2" ]] || { printf 'MON:%s is %s, expected %s\n' "$1" "$actual" "$2" >&2; return 1; }
}

# Waits until a PV has the given value and severity.
function wait_pv {
    local name=$1 expected=$2 deadline=$((SECONDS + $3))
    until [[ $(pv "$name") == "$expected" ]]; do
        (( SECONDS < deadline )) || { printf 'MON:%s is %s, expected %s\n' "$name" "$(pv "$name")" "$expected" >&2; return 1; }
        sleep 0.2
    done
}

function start_ioc {
    run docker exec --detach "$IOC" bash -c 'cd /ioc; rm -f console; mkfifo console; sleep infinity > console & exec ./st.cmd < console >> ioc.log 2>&1'
}

# The kernel names the IOC process after its startup file, so the IOC is found by its command line.
function ioc_running { in_ioc pgrep -f "^$BASE/softIoc " >/dev/null; }
function ioc_stopped { ! ioc_running; }

function client_running { in_ioc pgrep -x atftp >/dev/null; }

function wait_client {
    local deadline=$((SECONDS + 2 * INTERVAL))
    until client_running; do
        (( SECONDS < deadline )) || return 1
        sleep 0.2
    done
}

function between_probes { ioc_running && ! client_running; }

function no_leftovers {
    local files
    files=$(in_ioc bash -c 'ls -A /ioc/work')
    ! client_running && ! in_ioc pgrep -f 'tftp-probe.bash|sleep [0-9]+[.][0-9]{6}' >/dev/null && [[ -z $files ]] || { printf 'left: %s\n' "$files" >&2; in_ioc ps -ef >&2; return 1; }
}

# On failure the output names the processes of the executor and lists every process of the IOC container.
function no_executor {
    local found
    found=$(in_ioc pgrep -af tftp-probe.bash) || return 0
    printf 'left:\n%s\n' "$found" >&2
    in_ioc ps -eo pid,ppid,etimes,args >&2
    return 1
}

function wait_until {
    local deadline=$((SECONDS + WAIT_LIMIT))
    until "$@"; do
        (( SECONDS < deadline )) || return 1
        sleep 0.2
    done
}

function executor_gone { ! in_ioc pgrep -f tftp-probe.bash >/dev/null; }
function other_ioc_gone { ! in_ioc pgrep -f '/softIoc [^ ]*/other[.]cmd$' >/dev/null; }

# Waits for the end of the executor; when it does not end, no_executor names what is left.
function wait_no_executor { wait_until executor_gone || no_executor; }

function drop_probe { run docker exec "$SERVER" firewall-cmd --zone=public --add-rich-rule="$DROP_RULE"; }
function admit_probe { run docker exec "$SERVER" firewall-cmd --zone=public --remove-rich-rule="$DROP_RULE"; }

function recovers {
    require "T8 recovery after $1: Failures is 0" wait_pv Failures '0|0' $((2 * INTERVAL + BOUND))
    require "T8 recovery after $1: ProbeResult is Success" pv_is ProbeResult '0|0'
    require "T8 recovery after $1: Stale is 0" pv_is Stale '0|0'
}

function setup {
    local digest deadline
    WORKSPACE=$(mktemp -d "$TEST_ROOT/work/tmp/atftp-ioc.XXXXXX")
    run docker build --quiet --tag "$SERVER_IMAGE" "$TEST_ROOT/tests/role"
    run docker network create --subnet "$SUBNET" "$NETWORK"
    run docker run --detach --privileged --cgroupns=private --tmpfs /run --tmpfs /run/lock \
        --network "$NETWORK" --ip "$SERVER_ADDRESS" --name "$SERVER" "$SERVER_IMAGE"
    deadline=$((SECONDS + 60))
    until [[ $(in_server systemctl is-system-running 2>/dev/null || true) == running ]]; do
        (( SECONDS < deadline )) || { printf '[ABORT] server container is not ready\n' >&2; exit 1; }
        sleep 1
    done
    (cd -- "$TEST_ROOT/tests/role" && ANSIBLE_CONFIG=ansible.cfg timeout "$PLAY_TIMEOUT" ansible-playbook playbook.yml \
        -i "$SERVER," -c community.docker.docker \
        -e '{"TFTPD_CLIENT_NETWORKS":["'"$IOC_ADDRESS"'"],"TFTPD_FIREWALL_ZONE":"public"}') > "$WORKSPACE/play.log" 2>&1 \
        || { tail -20 "$WORKSPACE/play.log" >&2; exit 1; }
    run docker cp "$FIXTURE" "$SERVER:/srv/tftp/$PROBE_FILE"
    run docker exec "$SERVER" chmod 0644 "/srv/tftp/$PROBE_FILE"
    run docker exec "$SERVER" systemctl start atftpd.socket

    digest=$(sha256sum < "$FIXTURE")
    run docker run --detach --init --network "$NETWORK" --ip "$IOC_ADDRESS" --name "$IOC" --entrypoint sleep "$IOC_IMAGE" infinity
    run docker cp "$TEST_ROOT/ioc" "$IOC:/monitor"
    run bash -c 'docker exec "$1" cat /opt/atftp/bin/atftp | docker exec -i "$2" bash -c "cat > /usr/local/bin/atftp && chmod 0755 /usr/local/bin/atftp"' _ "$SERVER" "$IOC"
    run docker exec "$IOC" mkdir /ioc
    sed -e "s|/path/to/epics/base/bin/linux-x86_64/softIoc|$BASE/softIoc|" -e 's|/path/to/atftp-env/ioc|/monitor|' \
        -e 's|PREFIX:|MON:|' -e "s|tftp.example.org|$SERVER_ADDRESS|" -e "s|SHA-256 of the approved copy of the probe file|${digest%% *}|" \
        -e 's|/opt/atftp/bin/atftp|/usr/local/bin/atftp|' -e 's|/path/to/the/IOC/directory/probe-work|/ioc/work|' \
        -e "/^< /i epicsEnvSet(\"TFTP_PROBE_INTERVAL\", \"$INTERVAL\")\nepicsEnvSet(\"TFTP_PROBE_CLIENT_TIMEOUT\", \"$CLIENT_TIMEOUT\")\nepicsEnvSet(\"TFTP_PROBE_BOUND\", \"$BOUND\")\nepicsEnvSet(\"TFTP_PROBE_STALE_LIMIT\", \"$STALE_LIMIT\")" \
        "$TEST_ROOT/ioc/st.cmd.example" > "$WORKSPACE/st.cmd"
    run docker cp "$WORKSPACE/st.cmd" "$IOC:/ioc/st.cmd"
    run docker exec "$IOC" chmod 0755 /ioc/st.cmd
}

function test_success {
    local name value
    start_ioc
    require 'T1 first probe succeeds' wait_pv ProbeResult '0|0' 10
    sleep $((2 * INTERVAL))
    require 'T1 ProbeResult is Success' pv_is ProbeResult '0|0'
    require 'T1 ProbeReason is empty' pv_is ProbeReason '|0'
    require 'T1 Failures is 0' pv_is Failures '0|0'
    require 'T1 Stale is 0' pv_is Stale '0|0'
    for name in ProbeElapsed LastSuccess SuccessAge ResultAge; do
        require "T1 $name has no alarm" test "$(in_ioc "$BASE/caget" -t -n "MON:$name.SEVR")" = 0
    done
    require 'T1 LastSuccess is a UTC time' grep -qE '^20[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' <<< "$(in_ioc "$BASE/caget" -t MON:LastSuccess)"
    for value in ProbeResult:mbbi ProbeReason:stringin ProbeElapsed:ai Failures:longin LastSuccess:stringin Stale:bi; do
        require "T1 ${value%%:*} has the record type ${value#*:}" test "$(in_ioc "$BASE/caget" -t "MON:${value%%:*}.RTYP")" = "${value#*:}"
    done
    # On the IOC host itself only the staging records accept a write.
    for name in "${SIX_PVS[@]}" ResultAge Stale; do
        capture docker exec "$IOC" "$BASE/caput" -w 2 "MON:$name" 1
        require "T1 a client cannot write $name" grep -q 'Write access denied' <<< "$RUN_OUTPUT"
    done
    # Through the network address of the IOC host, a client cannot write a result either.
    capture docker exec --env EPICS_CA_ADDR_LIST="$IOC_ADDRESS" --env EPICS_CA_AUTO_ADDR_LIST=NO "$SERVER" /probe-caput -w 2 MON:In:Result 4
    require 'T1 a client of another host cannot write a result' grep -q 'Write access denied' <<< "$RUN_OUTPUT"
    complete_check 'successful probes and refused writes'
}

function test_failures {
    local elapsed
    # T2: timeout.
    drop_probe
    require 'T2 first timeout raises MINOR' wait_pv Failures '1|1' $((2 * INTERVAL + BOUND))
    require 'T2 ProbeResult is Timeout' pv_is ProbeResult '3|0'
    require 'T2 ProbeReason is empty' pv_is ProbeReason '|0'
    elapsed=$(in_ioc "$BASE/caget" -t MON:ProbeElapsed)
    require 'T2 ProbeElapsed is near 6 times the client timeout' awk -v e="$elapsed" -v t="$CLIENT_TIMEOUT" 'BEGIN{exit !(e >= 6 * t && e < 6 * t + 1)}'
    require 'T2 third timeout raises MAJOR' wait_pv Failures '3|2' $((3 * INTERVAL))
    require 'T2 Stale stays 0 while probes fail' pv_is Stale '0|0'
    admit_probe
    recovers 'the timeouts'
    complete_check 'timeout'

    # T3: server error.
    run docker exec "$SERVER" mv "/srv/tftp/$PROBE_FILE" "/srv/tftp/$PROBE_FILE.away"
    require 'T3 third server error raises MAJOR' wait_pv Failures '3|2' $((4 * INTERVAL))
    require 'T3 ProbeResult is ServerError' pv_is ProbeResult '2|0'
    require 'T3 ProbeReason holds the text of the server' pv_is ProbeReason 'File not found|0'
    run docker exec "$SERVER" mv "/srv/tftp/$PROBE_FILE.away" "/srv/tftp/$PROBE_FILE"
    recovers 'the server errors'
    complete_check 'server error'

    # T4: other bytes of the same size.
    run docker exec "$SERVER" bash -c 'cp -p "$1" "$1.approved"; tr a-z b-za < "$1.approved" > "$1"' _ "/srv/tftp/$PROBE_FILE"
    require 'T4 third mismatch raises MAJOR' wait_pv Failures '3|2' $((4 * INTERVAL))
    require 'T4 ProbeResult is ContentMismatch' pv_is ProbeResult '1|0'
    run docker exec "$SERVER" mv "/srv/tftp/$PROBE_FILE.approved" "/srv/tftp/$PROBE_FILE"
    recovers 'the mismatches'
    complete_check 'content mismatch'
}

function test_stale {
    local name before executor
    # T5: the executor is suspended between two probes.
    executor=$(in_ioc pgrep -o -f tftp-probe.bash)
    before=$(pv LastSuccess)
    run docker exec "$IOC" kill -STOP "$executor"
    require 'T5 Stale turns 1 with MAJOR' wait_pv Stale '1|2' $((STALE_LIMIT + 3))
    for name in "${SIX_PVS[@]}"; do
        require "T5 $name is INVALID" test "$(in_ioc "$BASE/caget" -t -n "MON:$name.SEVR")" = 3
    done
    require 'T5 LastSuccess keeps its value' test "$(pv LastSuccess)" = "${before%|*}|3"
    require 'T5 ResultAge has no alarm' test "$(in_ioc "$BASE/caget" -t -n MON:ResultAge.SEVR)" = 0
    run docker exec "$IOC" kill -CONT "$executor"
    recovers 'a stale state'
    complete_check 'stale state'
}

function test_restart {
    # T6: orderly stop between two probes.
    require 'T6 the IOC runs and no client runs before the first stop' between_probes
    run docker exec "$IOC" bash -c 'echo exit > /ioc/console'
    require 'T6 the executor ends after a stop between two probes' wait_no_executor
    require 'T6 no IOC remains after a stop between two probes' ioc_stopped
    require 'T6 no process or work file remains after a stop between two probes' no_leftovers
    start_ioc
    require 'T6 first probe after that stop succeeds' wait_pv ProbeResult '0|0' 10
    complete_check 'stop between two probes'

    # T6: orderly stop while a probe runs.
    drop_probe
    require 'T6 a client runs' wait_client
    require 'T6 the IOC runs' ioc_running
    run docker exec "$IOC" bash -c 'echo exit > /ioc/console'
    require 'T6 the executor ends after a stop during a probe' wait_no_executor
    require 'T6 no IOC remains' ioc_stopped
    require 'T6 no client, executor, or work file remains' no_leftovers
    start_ioc
    require 'T6 IOC serves the PVs again' wait_pv Stale '0|0' 10
    require 'T6 ProbeResult is undefined and INVALID before the first result' pv_is ProbeResult '0|3'
    require 'T6 Failures is undefined and INVALID before the first result' pv_is Failures '0|3'
    require 'T6 first probe started at once' client_running
    require 'T6 count starts again after the first result' wait_pv Failures '1|1' $((BOUND + 2))
    require 'T6 LastSuccess stays INVALID without a Success' test "$(in_ioc "$BASE/caget" -t -n MON:LastSuccess.SEVR)" = 3
    complete_check 'stop during a probe'

    # T7: the IOC is killed while a probe runs; an old file of an earlier probe lies in the directory.
    require 'T7 a client runs' wait_client
    require 'T7 the parent of the client is timeout' test "$(in_ioc bash -c 'ps -o comm= -p "$(ps -o ppid= -p "$(pgrep -x atftp)" | tr -d " ")"')" = timeout
    run docker exec "$IOC" pkill -KILL -f tftp-probe.bash
    run docker exec "$IOC" pkill -KILL -f "^$BASE/softIoc "
    require 'T7 client outlives the killed executor' client_running
    sleep $((BOUND + 1))
    require 'T7 no client remains after the execution bound' bash -c '! docker exec "$1" pgrep -x atftp >/dev/null' _ "$IOC"
    require 'T7 work files remain after the kill' test -n "$(in_ioc ls -A /ioc/work)"
    admit_probe
    start_ioc
    require 'T7 first probe after the restart succeeds' wait_pv ProbeResult '0|0' 10
    sleep $((INTERVAL + 1))
    require 'T7 work directory is empty after the second probe' test -z "$(in_ioc ls -A /ioc/work)"
    complete_check 'kill during a probe'
}

function test_unclassified {
    # T9: the client of a running probe is ended by a signal.
    drop_probe
    require 'T9 a client runs' wait_client
    run docker exec "$IOC" pkill -TERM -x atftp
    require 'T9 ended client gives Unclassified' wait_pv ProbeResult '4|0' 3
    require 'T9 ended client counts as a failure' pv_is Failures '1|1'
    admit_probe
    recovers 'an unclassified failure'
    complete_check 'ended client'
}

function test_settings {
    local setting
    for setting in RSRV_SERVER_PORT=abc TFTP_PROBE_FILE=../etc/passwd TFTP_PROBE_FILE=/etc/passwd "TFTP_PROBE_INTERVAL=$BOUND" TFTP_PROBE_BOUND=6 \
        TFTP_PROBE_STALE_LIMIT=15 TFTP_PROBE_SHA256=abc TFTP_PROBE_PORT=70000 TFTP_PROBE_HOST=-x TFTP_PROBE_CLIENT=/no/client \
        TFTP_PROBE_WORK_DIR=/tmp; do
        capture docker exec --env IOC_PID="$(in_ioc pgrep -f "^$BASE/softIoc ")" --env RSRV_SERVER_PORT=5064 \
            --env TFTP_MONITOR_PREFIX=NONE: --env TFTP_PROBE_HOST="$SERVER_ADDRESS" \
            --env TFTP_PROBE_FILE="$PROBE_FILE" --env TFTP_PROBE_SHA256="$(printf 'a%.0s' {1..64})" --env TFTP_PROBE_PORT=69 \
            --env TFTP_PROBE_CLIENT_TIMEOUT="$CLIENT_TIMEOUT" --env TFTP_PROBE_BOUND="$BOUND" --env TFTP_PROBE_INTERVAL="$INTERVAL" \
            --env TFTP_PROBE_STALE_LIMIT="$STALE_LIMIT" --env TFTP_PROBE_CLIENT=/usr/local/bin/atftp --env TFTP_PROBE_WORK_DIR=/ioc/other \
            --env "$setting" "$IOC" timeout 5 /monitor/tftp-probe.bash
        require "T9 setting $setting stops the executor" test "$RUN_STATUS" -eq 1
        require 'T9 message names the setting' grep -qF "setting ${setting%%=*} " <<< "$RUN_OUTPUT"
    done
}

# Points the CA clients of this script at the TCP port of the monitor, which no other IOC answers.
function find_monitor {
    local deadline=$((SECONDS + 10)) port=''
    until port=$(in_ioc bash -c 'ss -lntp | grep "pid=$(pgrep -f "/softIoc [^ ]*/st[.]cmd$")," | grep -oE ":[0-9]+ " | head -n 1 | tr -d ": "') && [[ -n $port ]]; do
        (( SECONDS < deadline )) || { printf '[ABORT] the monitor listens on no TCP port\n' >&2; exit 1; }
        sleep 0.2
    done
    CA_ROUTE=(--env EPICS_CA_ADDR_LIST= --env EPICS_CA_AUTO_ADDR_LIST=NO --env "EPICS_CA_NAME_SERVERS=127.0.0.1:$port")
}

function lost_results { in_ioc grep -c 'could not be written' /ioc/ioc.log || true; }

# Waits for two probes and requires that both results arrived.
function results_arrive {
    local lost age
    lost=$(lost_results)
    sleep $((2 * INTERVAL + 2))
    require "every result is written beside another IOC that started $1" test "$(lost_results)" = "$lost"
    require "ProbeResult is Success beside another IOC that started $1" pv_is ProbeResult '0|0'
    require "Stale is 0 beside another IOC that started $1" pv_is Stale '0|0'
    age=$(pv ResultAge)
    require "ResultAge stays below the interval plus the bound beside another IOC that started $1" \
        awk -v a="${age%|*}" -v m=$((INTERVAL + BOUND)) 'BEGIN{exit !(a != "" && a < m)}'
}

# Another IOC on the host takes the same CA port.
function test_other_ioc {
    run docker exec "$IOC" bash -c 'mkdir /other && printf "#!%s/softIoc\niocInit\n" "$1" > /other/other.cmd && chmod 0755 /other/other.cmd' _ "$BASE"
    run docker exec --detach "$IOC" bash -c 'cd /other; sleep infinity | ./other.cmd > ioc.log 2>&1'
    require 'another IOC runs on the host' wait_until in_ioc grep -q 'iocRun: All initialization complete' /other/ioc.log
    find_monitor
    results_arrive 'after the monitor'
    run docker exec "$IOC" bash -c 'echo exit > /ioc/console'
    require 'the executor ends after the stop beside another IOC' wait_no_executor
    require 'the monitor is stopped and the other IOC runs' in_ioc bash -c '! pgrep -f "/softIoc [^ ]*/st[.]cmd$" && pgrep -f "/softIoc [^ ]*/other[.]cmd$"'
    start_ioc
    find_monitor
    results_arrive 'before the monitor'
    run docker exec "$IOC" pkill -f '/softIoc [^ ]*/other[.]cmd$'
    wait_until other_ioc_gone || { printf '[ABORT] the other IOC did not stop\n' >&2; exit 1; }
    CA_ROUTE=()
}

# A start without one of the files of the monitor. The input stays open longer than the time limit,
# so only an error ends the IOC in time.
function test_missing_files {
    local name
    run docker exec "$IOC" bash -c 'echo exit > /ioc/console'
    require 'the executor of the stopped IOC ends before the faulty starts' wait_no_executor
    require 'no IOC runs before the faulty starts' ioc_stopped
    for name in directory database access; do
        run docker exec "$IOC" bash -c 'cp -r /monitor "/$1" && mkdir "/start-$1" && sed "s|\"/monitor\"|\"/$1\"|" /ioc/st.cmd > "/start-$1/st.cmd" && chmod 0755 "/start-$1/st.cmd"' _ "$name"
    done
    run docker exec "$IOC" mv /directory /elsewhere
    run docker exec "$IOC" mv /database/tftp-monitor.db /database/away
    run docker exec "$IOC" mv /access/tftp-monitor.acf /access/away
    for name in directory database access; do
        capture docker exec "$IOC" bash -c 'cd "/start-$1" && exec timeout 5 ./st.cmd < <(sleep 8)' _ "$name"
        require "a start without the monitor $name ends with an error" bash -c '(( $1 != 0 && $1 != 124 ))' _ "$RUN_STATUS"
        require "the output names the missing monitor $name" grep -qE "Can't open .*/$name/" <<< "$RUN_OUTPUT"
        require "no executor runs after the start without the monitor $name" no_executor
    done
}

function main {
    plan_checks \
        'successful probes and refused writes' \
        'timeout' \
        'server error' \
        'content mismatch' \
        'stale state' \
        'stop between two probes' \
        'stop during a probe' \
        'kill during a probe' \
        'ended client' \
        'another IOC on the host' \
        'refused settings' \
        'missing monitor files'
    require 'docker is available' command -v docker
    require 'ansible-playbook is available' command -v ansible-playbook
    setup
    # A CA client on the server host, to test a write from another host.
    run bash -c 'docker exec "$1" tar -C /opt/epics/1.5.0/rocky-8.10/7.0.10/base -chf - bin/linux-x86_64/caput lib/linux-x86_64 | docker exec -i "$2" bash -c "mkdir /cabase && tar -C /cabase -xf -"' _ "$IOC" "$SERVER"
    run docker exec "$SERVER" bash -c 'printf "#!/bin/bash\nLD_LIBRARY_PATH=/cabase/lib/linux-x86_64 exec /cabase/bin/linux-x86_64/caput \"\$@\"\n" > /probe-caput; chmod 0755 /probe-caput'
    test_success
    test_failures
    test_stale
    test_restart
    test_unclassified
    test_other_ioc
    complete_check 'another IOC on the host'
    test_settings
    complete_check 'refused settings'
    test_missing_files
    complete_check 'missing monitor files'
    require 'every planned check is completed' all_checks_completed
}

trap cleanup EXIT
main
