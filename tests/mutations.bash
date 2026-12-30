#!/bin/bash -p

# Proves that the container tests can fail. Each row of the table breaks one thing in a scratch copy
# of the tree, runs one test script there, and requires its first failure to be the expected check.
# The unchanged scripts run first, because a check that fails without a change proves nothing.
# Usage: tests/mutations.bash [row ...]; without a name, every row runs.
# Requires perl and what the test scripts require: docker, ansible-playbook, and the community.docker
# collection on this host.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV

ROOT=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd -P)
readonly ROOT
# The copies share the U-Boot source that uboot-board.bash fetched, when there is one.
if [[ -z ${UBOOT_BOARD_SOURCE:-} && -d $ROOT/work/tmp/uboot-upstream ]]; then export UBOOT_BOARD_SOURCE="$ROOT/work/tmp/uboot-upstream"; fi
readonly ROLE=ansible/roles/atftp
readonly -a TREE=(ansible ioc tests)
declare -a ROWS=()
declare -A FILE=() SCRIPT=() EXPECTED=() OLD=() NEW=()
declare SERIES='' FAILURES=0

# Adds a row: name, changed file, test script, expected first failed check, old text, new text.
function row {
    ROWS+=("$1")
    FILE[$1]=$2 SCRIPT[$1]=$3 EXPECTED[$1]=$4 OLD[$1]=$5 NEW[$1]=$6
}

# No rule is ever selected for removal.
row role-removal "$ROLE/vars/main.yml" role-network.bash 'T4 client of the removed network does not receive the file' \
    "| select('match', atftp_role_rule)" \
    "| select('match', 'no rule is ever selected')"
# The selection for removal ignores the service name.
row role-other-service "$ROLE/vars/main.yml" role.bash 'T6 rule of another service stays' \
    "| select('match', atftp_role_rule)" \
    "| select('match', '^rule family=\"ipv[46]\" source address=\"[^\"]+\" service name=\"[^\"]+\" accept\$')"
# The stop before removals accepts an unnamed source.
row role-unnamed-removal "$ROLE/tasks/preflight.yml" role-network.bash 'T5 role run that would remove an unnamed network fails' \
    'atftp_unnamed_sources | length == 0' \
    'atftp_unnamed_sources | length >= 0'
# The task that adds rules also runs in check mode.
row role-dry-run "$ROLE/tasks/firewall.yml" role.bash 'T8 dry run changes nothing on the installed host' \
    $'- name: Add the missing rich rules\n' \
    $'- name: Add the missing rich rules\n  check_mode: false\n'
# The comparison of commits accepts any commit.
row role-commit "$ROLE/tasks/preflight.yml" role.bash 'T9 run with a checkout at another commit fails' \
    'atftp_head.stdout.startswith(atftp_wanted)' \
    'atftp_head.stdout | length > 0'
# The digest of the received file is not compared.
row ioc-digest ioc/tftp-probe.bash ioc.bash 'T4 third mismatch raises MAJOR' \
    'if [[ ${digest%% *} == "$TFTP_PROBE_SHA256" ]]; then' \
    'if [[ -n ${digest%% *} ]]; then'
# No separate process enforces the execution bound of the client.
row ioc-bound ioc/tftp-probe.bash ioc.bash 'T7 the parent of the client is timeout' \
    'timeout --kill-after=1 "$TFTP_PROBE_BOUND" "$TFTP_PROBE_CLIENT"' \
    '"$TFTP_PROBE_CLIENT"'
# Any client may write the status PVs.
row ioc-write ioc/tftp-monitor.acf ioc.bash 'T1 a client cannot write ProbeResult' \
    $'ASG(DEFAULT) {\n    RULE(1, READ)' \
    $'ASG(DEFAULT) {\n    RULE(1, WRITE)'
# The executor searches at the common port instead of the port of its own IOC.
row ioc-search ioc/tftp-probe.bash ioc.bash 'every result is written beside another IOC that started after the monitor' \
    'export EPICS_CA_NAME_SERVERS="127.0.0.1:$RSRV_SERVER_PORT"' \
    'export EPICS_CA_ADDR_LIST=127.0.0.1'
# A failed command of the monitor does not end the IOC.
row ioc-start-error ioc/tftp-monitor.iocsh ioc.bash 'a start without the monitor database ends with an error' \
    $'on error break\n' \
    ''
# One byte range of the image on the server differs from the published file.
row board-image tests/uboot-board.bash uboot-board.bash 'unit 1 received the published image' \
    $'    run docker exec "$SERVER" systemctl start atftpd.socket\n\n' \
    $'    run docker exec "$SERVER" dd if=/dev/urandom of="$ROOT/$DEVICE_DIR/image.bin" bs=1 count=16 seek=4000000 conv=notrunc\n    run docker exec "$SERVER" systemctl start atftpd.socket\n\n'
# The boot script sends the dump to the device directory, which the service does not write.
row board-dump-path tests/uboot-board.bash uboot-board.bash 'the dump of unit 1 is stored in the upload directory' \
    'make_script read n "$UPLOAD_DIR/dump"' \
    'make_script read n "$DEVICE_DIR/dump"'
# The boot script replaces the environment of the unit instead of merging the published one into it.
row board-environment tests/uboot-board.bash uboot-board.bash 'the environment at 0xe00000 keeps the MAC address of the unit' \
    '-e "s|@DUMP@|$3|"' \
    '-e "s|@DUMP@|$3|" -e "s/env import -c /env import -d -c /"'

function stop {
    printf '[ABORT] %s\n' "$1" >&2
    exit 2
}

function report {
    printf '%s\n' "$1" | tee -a "$SERIES/results.txt"
}

function digest_of {
    local digest
    digest=$(sha256sum < "$1")
    printf '%s' "${digest%% *}"
}

function copy_tree {
    local name
    mkdir -p "$1/work/tmp"
    for name in "${TREE[@]}"; do cp -r -- "$ROOT/$name" "$1/"; done
}

# Replaces the old text, which has to be in the file exactly once.
function apply_row {
    local file="$SERIES/$1/${FILE[$1]}"
    copy_tree "$SERIES/$1"
    OLD_TEXT=${OLD[$1]} NEW_TEXT=${NEW[$1]} perl -0pi -e '
        my $count = () = /\Q$ENV{OLD_TEXT}\E/g;
        die "the old text is in the file $count times\n" unless $count == 1;
        s/\Q$ENV{OLD_TEXT}\E/$ENV{NEW_TEXT}/' "$file" || stop "Row $1 does not apply to ${FILE[$1]}"
    if cmp -s -- "$ROOT/${FILE[$1]}" "$file"; then stop "Row $1 does not change ${FILE[$1]}"; fi
}

# Runs a script of a copy; prints its exit status.
function run_script {
    local status=0
    bash "$SERIES/$1/tests/$2" > "$SERIES/$3.log" 2>&1 < /dev/null || status=$?
    printf '%s' "$status"
}

function first_failure {
    grep -m1 -E '^\[(FAIL|ABORT)\] ' "$SERIES/$1.log" || true
}

function run_unchanged {
    local script=$1 status
    report "$(date -u +%FT%TZ) unchanged $script, SHA-256 $(digest_of "$SERIES/unchanged/tests/$script")"
    status=$(run_script unchanged "$script" "unchanged-$script")
    if (( status != 0 )); then
        report "[FAIL] unchanged $script: exit $status, $(first_failure "unchanged-$script")"
        stop 'An unchanged script does not pass, so the mutations are not run'
    fi
    report "[PASS] unchanged $script: $(grep -m1 '^Tests: ' "$SERIES/unchanged-$script.log")"
}

function run_row {
    local name=$1 status failure
    report "$(date -u +%FT%TZ) $name in ${FILE[$name]}, SHA-256 $(digest_of "$SERIES/$name/${FILE[$name]}")"
    status=$(run_script "$name" "${SCRIPT[$name]}" "$name")
    failure=$(first_failure "$name")
    if (( status != 0 )) && [[ $failure == "[FAIL] ${EXPECTED[$name]}" ]]; then
        report "[PASS] $name: ${SCRIPT[$name]} fails at: ${EXPECTED[$name]}"
        return 0
    fi
    FAILURES=$((FAILURES + 1))
    if (( status == 0 )); then
        report "[FAIL] $name: ${SCRIPT[$name]} passes"
    elif [[ $failure == '[FAIL] '* ]]; then
        report "[FAIL] $name: expected: ${EXPECTED[$name]}; first failure: ${failure#'[FAIL] '}"
    else
        report "[INCOMPLETE] $name: exit $status without a failed check: $failure"
    fi
}

function main {
    local name script
    local -a selected=("$@")
    local -A needed=()
    if (( ${#selected[@]} == 0 )); then selected=("${ROWS[@]}"); fi
    for name in "${selected[@]}"; do
        [[ -n ${FILE[$name]:-} ]] || stop "Unknown row $name; the rows are: ${ROWS[*]}"
        needed[${SCRIPT[$name]}]=1
    done
    mkdir -p "$ROOT/work/tmp"
    SERIES=$(mktemp -d "$ROOT/work/tmp/atftp-mutations.XXXXXX")
    printf 'Results: %s\n' "$SERIES"
    copy_tree "$SERIES/unchanged"
    for name in "${selected[@]}"; do apply_row "$name"; done
    report "SHA-256 of mutations.bash $(digest_of "$SERIES/unchanged/tests/mutations.bash"), of lib.bash $(digest_of "$SERIES/unchanged/tests/lib.bash")"
    for script in role.bash role-network.bash ioc.bash uboot-board.bash; do
        if [[ -n ${needed[$script]:-} ]]; then run_unchanged "$script"; fi
    done
    for name in "${selected[@]}"; do run_row "$name"; done
    report "$(date -u +%FT%TZ) mutations: ${#selected[@]} total, $FAILURES without the expected failure"
    (( FAILURES == 0 )) || exit 1
    report 'PASS: every mutation fails at its expected check'
}

main "$@"
