#!/bin/bash -p

# Verifies the Ansible role on a Rocky Linux 8.10 virtual machine with real TFTP clients.
# The role runs from this host over SSH. The listed source is a client virtual machine; the
# unlisted source is this host (--source) or a second client virtual machine (--unlisted-client).
# Addresses and the SSH user are arguments and are never stored.
# A file given with --networks-file adds more listed addresses; the script then asserts that the zone
# holds exactly one tftp rule per listed address and no tftp rule for another address.
# The role removes the tftp and atftpd rules that the zone holds for other addresses. Save the permanent rich
# rules of the zone before the run, and restore them after it when the server needs them.
# Before the first role run the script checks that the zone holds no tftp or atftpd rule for the unlisted source;
# when it does, the run ends as Incomplete (exit status 2), because no refusal can then be shown.
# Requires ssh, tar, and ansible-playbook on this host, and sudo without a password on the targets.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
# shellcheck source=tests/lib.bash
source "${BASH_SOURCE[0]%/*}/lib.bash"

readonly PLAY_TIMEOUT=1800
readonly REBOOT_TIMEOUT=300
readonly PORT_CUSTOM=6969
readonly PUBLISHED=device1/probe.txt
readonly ZONE=public
declare SERVER='' CLIENT_VM='' SSH_USER='' SOURCE='' PORT=69 NETWORKS_FILE='' UNLISTED_CLIENT='' UNLISTED=''
declare PLAY_STATUS=0 PLAY_OUTPUT='' AUDIT_START='' BASELINE_RULES=''
declare -a SSH_BASE=() LISTED=() EXPECTED=()

function usage {
    printf 'Usage: %s --server ADDRESS --client ADDRESS --user NAME (--source ADDRESS | --unlisted-client ADDRESS)' "$0"
    printf ' [--networks-file FILE]\n'
    printf '  server: address of the Rocky Linux 8.10 virtual machine that receives the role\n'
    printf '  client: address of the client virtual machine, the listed source\n'
    printf '  user: SSH user on both virtual machines, with passwordless sudo\n'
    printf '  source: address of this host as the server sees it, the unlisted source\n'
    printf '  unlisted-client: address of a second client virtual machine, the unlisted source, in place of --source\n'
    printf '  networks-file: more listed source addresses, one per line; blank lines and lines starting with # are ignored\n'
}

function cleanup {
    local status=$?
    if (( TEST_FAILED != 0 )); then status=1; fi
    finish "$status"
    if (( status == 0 )); then
        printf '%s\n' 'PASS: Ansible role host acceptance on Rocky Linux 8.10 virtual machines'
    fi
    exit "$status"
}

function parse_arguments {
    while (( $# > 0 )); do
        case "$1" in
            -h|--help) trap - EXIT; usage; exit 0 ;;
            --server|--client|--user|--source|--networks-file|--unlisted-client)
                (( $# >= 2 )) || { printf '[FAIL] Missing value for %s\n' "$1" >&2; exit 1; }
                case "$1" in
                    --server) SERVER=$2 ;; --client) CLIENT_VM=$2 ;; --user) SSH_USER=$2 ;; --source) SOURCE=$2 ;;
                    --networks-file) NETWORKS_FILE=$2 ;; --unlisted-client) UNLISTED_CLIENT=$2 ;;
                esac
                shift 2
                ;;
            *) printf '[FAIL] Unknown argument: %s\n' "$1" >&2; usage >&2; exit 1 ;;
        esac
    done
    if [[ -z $SERVER || -z $CLIENT_VM || -z $SSH_USER ]] || [[ -z $SOURCE && -z $UNLISTED_CLIENT ]] \
        || [[ -n $SOURCE && -n $UNLISTED_CLIENT ]]; then
        usage >&2
        exit 1
    fi
    UNLISTED=${UNLISTED_CLIENT:-$SOURCE}
    if [[ -n $NETWORKS_FILE && ! -r $NETWORKS_FILE ]]; then
        printf '[FAIL] Cannot read the networks file: %s\n' "$NETWORKS_FILE" >&2
        exit 1
    fi
}

# Builds EXPECTED, the addresses that the zone must hold a rule for, from the arguments by a path other
# than load_listed: the client address, then the non-blank, non-comment lines of the networks file.
# A reading error of load_listed therefore changes the list sent to the role but not this one.
function load_expected {
    EXPECTED=("$CLIENT_VM")
    if [[ -n $NETWORKS_FILE ]]; then
        mapfile -t -O 1 EXPECTED < <(tr -d '\r' < "$NETWORKS_FILE" | sed -e '/^$/d' -e '/^#/d')
    fi
}

# Builds LISTED, the list that the role is applied with: the client address, then the addresses of the
# networks file.
function load_listed {
    local line
    LISTED=("$CLIENT_VM")
    if [[ -n $NETWORKS_FILE ]]; then
        while IFS= read -r line || [[ -n ${line:-} ]]; do
            line=${line//$'\r'/}
            if [[ -n $line && $line != '#'* ]]; then LISTED+=("$line"); fi
        done < "$NETWORKS_FILE"
    fi
}

# Runs one command on a virtual machine; the result is in RUN_STATUS and RUN_OUTPUT.
function remote {
    local host=$1 command=$2
    capture "${SSH_BASE[@]}" -n "$SSH_USER@$host" "$command"
}

function remote_ok {
    remote "$1" "$2"
    (( RUN_STATUS == 0 )) || { printf '%s\n' "$RUN_OUTPUT" >&2; return 1; }
}

# Sends a file to a command on a virtual machine through standard input.
function push {
    local host=$1 source=$2 command=$3
    RUN_STATUS=0
    RUN_OUTPUT=$(timeout "$COMMAND_TIMEOUT" "${SSH_BASE[@]}" "$SSH_USER@$host" "$command" < "$source" 2>&1) || RUN_STATUS=$?
    (( RUN_STATUS == 0 )) || { printf '%s\n' "$RUN_OUTPUT" >&2; return 1; }
}

function play {
    local extra=$1
    PLAY_STATUS=0
    PLAY_OUTPUT=$(cd -- "$TEST_ROOT/tests/role" && ANSIBLE_CONFIG=ansible.cfg \
        ANSIBLE_SSH_COMMON_ARGS="-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=$WORKSPACE/known_hosts" \
        timeout "$PLAY_TIMEOUT" ansible-playbook playbook.yml -i "$SERVER," -u "$SSH_USER" --become -e "$extra" 2>&1) \
        || PLAY_STATUS=$?
    printf '%s\n' "$PLAY_OUTPUT" >> "$WORKSPACE/play.log"
}

# Prints the source addresses of the tftp and atftpd rules in the baseline that are not expected. The
# script names them as removed, so that the role accepts their removal.
function baseline_sources_outside_list {
    local line
    while IFS= read -r line; do
        if [[ $line =~ ^rule\ family=\"ipv[46]\"\ source\ address=\"([^\"]+)\"\ service\ name=\"a?tftpd?\"\ accept$ ]]; then
            printf '%s\n' "${BASH_REMATCH[1]}"
        fi
    done <<< "$BASELINE_RULES" | sort -u | grep -vxF -f <(printf '%s\n' "${EXPECTED[@]}") || true
}

function extra_vars {
    local port=$1 text address separator=''
    text='{"TFTPD_CLIENT_NETWORKS":['
    for address in "${LISTED[@]}"; do
        text+="$separator\"$address\""
        separator=,
    done
    text+='],"TFTPD_CLIENT_NETWORKS_REMOVED":['
    separator=''
    while IFS= read -r address; do
        text+="$separator\"$address\""
        separator=,
    done < <(baseline_sources_outside_list)
    text+='],"TFTPD_FIREWALL_ZONE":"'"$ZONE"'"'
    if (( port != 69 )); then text+=',"TFTPD_PORT":'"$port"; fi
    printf '%s}' "$text"
}

# Succeeds when each expected address has exactly one rule of the tftp service in the given rules.
function listed_have_one_rule {
    local rules=$1 address line count status=0
    for address in "${EXPECTED[@]}"; do
        count=0
        while IFS= read -r line; do
            if [[ $line == *"source address=\"$address\""* && $line == *'service name="tftp"'* ]]; then
                count=$((count + 1))
            fi
        done <<< "$rules"
        if (( count != 1 )); then
            printf 'tftp rules for %s: %s, expected 1\n' "$address" "$count" >&2
            status=1
        fi
    done
    return "$status"
}

# Prints the rules of the tftp service whose source address is not expected, one per line.
function tftp_rules_outside_list {
    local rules=$1 line source address
    local -A in_list=()
    for address in "${EXPECTED[@]}"; do in_list[$address]=1; done
    while IFS= read -r line; do
        if [[ $line != *'service name="tftp"'* ]]; then continue; fi
        source=''
        if [[ $line =~ source\ address=\"([^\"]+)\" ]]; then source=${BASH_REMATCH[1]}; fi
        if [[ -n $source && -n ${in_list[$source]:-} ]]; then continue; fi
        printf '%s\n' "$line"
    done <<< "$rules"
}

# Downloads the published file from the client virtual machine (listed) or from this host (unlisted).
function download {
    local from=$1 port=$2
    RUN_STATUS=0
    if [[ $from == client ]]; then
        RUN_OUTPUT=$(timeout "$COMMAND_TIMEOUT" "${SSH_BASE[@]}" -n "$SSH_USER@$CLIENT_VM" \
            "bash client.bash --host $SERVER --port $port --remote $PUBLISHED --expected expected.txt" 2>&1) || RUN_STATUS=$?
    elif [[ -n $UNLISTED_CLIENT ]]; then
        RUN_OUTPUT=$(timeout "$COMMAND_TIMEOUT" "${SSH_BASE[@]}" -n "$SSH_USER@$UNLISTED_CLIENT" \
            "bash client.bash --host $SERVER --port $port --remote $PUBLISHED --expected expected.txt" 2>&1) || RUN_STATUS=$?
    else
        RUN_OUTPUT=$(timeout "$COMMAND_TIMEOUT" "$TEST_ROOT/tests/client.bash" --host "$SERVER" --port "$port" \
            --remote "$PUBLISHED" --expected "$FIXTURE" --client "$WORKSPACE/local/atftp/bin/atftp" 2>&1) || RUN_STATUS=$?
    fi
    printf 'download %s -> %s:%s exit %s\n%s\n' "$from" "$SERVER" "$port" "$RUN_STATUS" "$RUN_OUTPUT" >> "$WORKSPACE/download.log"
}

function copy_client_to_vm {
    local target=$1
    "${SSH_BASE[@]}" -n "$SSH_USER@$SERVER" 'sudo tar -C /opt -cf - atftp' \
        | "${SSH_BASE[@]}" "$SSH_USER@$target" 'sudo tar -C /opt -xf -'
}

# Succeeds and prints the rule when the given rules hold a rule of the tftp service (the default port) or
# of the atftpd service (the custom port) that names the unlisted source.
function unlisted_has_service_rule {
    local rules=$1 line
    while IFS= read -r line; do
        if [[ $line == *"source address=\"$UNLISTED\""* \
            && ( $line == *'service name="tftp"'* || $line == *'service name="atftpd"'* ) ]]; then
            printf '%s\n' "$line"
            return 0
        fi
    done <<< "$rules"
    return 1
}

# Counts and reports a check that passed, in the format of require, for a check whose failure ends the
# run in another way than require does.
function record_pass {
    TEST_TOTAL=$((TEST_TOTAL + 1))
    TEST_PASSED=$((TEST_PASSED + 1))
    printf '[PASS] %s\n' "$1"
}

# Ends the run as Incomplete: the environment does not meet a precondition, so no verdict is possible.
function incomplete {
    printf '[INCOMPLETE] %s\n' "$1" >&2
    exit 2
}

function copy_client_to_host {
    mkdir -p -- "$WORKSPACE/local"
    "${SSH_BASE[@]}" -n "$SSH_USER@$SERVER" 'sudo tar -C /opt -cf - atftp' | tar -C "$WORKSPACE/local" -xf -
}

function rules_of_server {
    "${SSH_BASE[@]}" -n "$SSH_USER@$SERVER" "sudo firewall-cmd --zone=$ZONE --list-rich-rules | sort"
}

function helper_count {
    remote "$SERVER" 'lsmod | grep -c "^nf_conntrack_tftp" || true'
    printf '%s' "$RUN_OUTPUT"
}

function wait_for_reboot {
    local before=$1 current='' deadline
    deadline=$((SECONDS + REBOOT_TIMEOUT))
    sleep 10
    until current=$("${SSH_BASE[@]}" -n -o ConnectTimeout=5 "$SSH_USER@$SERVER" 'cat /proc/sys/kernel/random/boot_id' 2>/dev/null) \
        && [[ -n $current && $current != "$before" ]]; do
        if (( SECONDS >= deadline )); then
            printf '[ABORT] server did not return after the reboot\n' >&2
            exit 1
        fi
        sleep 5
    done
    until remote "$SERVER" 'systemctl is-system-running' && [[ $RUN_OUTPUT == running || $RUN_OUTPUT == degraded ]]; do
        if (( SECONDS >= deadline )); then
            printf '[ABORT] server did not finish booting: %s\n' "$RUN_OUTPUT" >&2
            exit 1
        fi
        sleep 5
    done
}

function main {
    local mode context before_rules after_rules boot_before rules_after_play rules_before_running rule
    parse_arguments "$@"
    load_listed
    load_expected
    printf '[INFO] script SHA-256: %s\n' "$(sha256sum -- "${BASH_SOURCE[0]}" | cut -d' ' -f1)"
    require 'ssh is available' command -v ssh
    require 'tar is available' command -v tar
    require 'ansible-playbook is available' command -v ansible-playbook
    WORKSPACE=$(mktemp -d "$TEST_ROOT/work/tmp/atftp-host.XXXXXX")
    SSH_BASE=(ssh -o BatchMode=yes -o StrictHostKeyChecking=no -o "UserKnownHostsFile=$WORKSPACE/known_hosts"
        -o ConnectTimeout=10 -o LogLevel=ERROR)

    # Environment: both virtual machines are reachable and the server has the state the role requires.
    require 'server virtual machine is reachable' remote_ok "$SERVER" 'true'
    require 'client virtual machine is reachable' remote_ok "$CLIENT_VM" 'true'
    remote_ok "$SERVER" 'getenforce; systemctl is-active firewalld; grep -o "release [0-9.]*" /etc/redhat-release; uname -r'
    printf '[INFO] server: %s\n' "$(tr '\n' ' ' <<< "$RUN_OUTPUT")"
    require 'server runs SELinux in Enforcing mode' grep -qx Enforcing <<< "$RUN_OUTPUT"
    require 'server firewalld is active' grep -qx active <<< "$RUN_OUTPUT"
    require 'server is Rocky Linux 8.10' grep -qx 'release 8.10' <<< "$RUN_OUTPUT"
    remote_ok "$CLIENT_VM" 'getenforce; grep -o "release [0-9.]*" /etc/redhat-release'
    printf '[INFO] client: %s\n' "$(tr '\n' ' ' <<< "$RUN_OUTPUT")"
    # The unlisted source is this host or a second client virtual machine: the server must see the given
    # address, and it must not be the listed one.
    if [[ -n $UNLISTED_CLIENT ]]; then
        require 'unlisted client virtual machine is reachable' remote_ok "$UNLISTED_CLIENT" 'true'
        remote_ok "$UNLISTED_CLIENT" "ip -o route get $SERVER | grep -o 'src [0-9.]*'"
        printf '[INFO] source address of the unlisted client toward the server: %s\n' "$RUN_OUTPUT"
        require 'the unlisted client virtual machine uses the given address toward the server' \
            test "$RUN_OUTPUT" = "src $UNLISTED_CLIENT"
    else
        remote_ok "$SERVER" 'echo "${SSH_CONNECTION%% *}"'
        printf '[INFO] source address seen by the server: %s\n' "$RUN_OUTPUT"
        require 'the server sees this host at the source address' test "$RUN_OUTPUT" = "$SOURCE"
    fi
    require 'the unlisted source is not the listed client address' test "$UNLISTED" != "$CLIENT_VM"

    # T1: install, then compare the service check, the device directories, and the SELinux report.
    # A repeated run starts from a stopped socket, as on a first installation.
    remote_ok "$SERVER" 'sudo systemctl stop atftpd.socket 2>/dev/null || true'
    # The baseline is the permanent configuration of the zone before the first role run. The role removes the
    # rules of other addresses in it; the count of the running configuration is printed beside it.
    remote_ok "$SERVER" "sudo firewall-cmd --permanent --zone=$ZONE --list-rich-rules"
    BASELINE_RULES=$RUN_OUTPUT
    printf '[INFO] tftp rules in the baseline: %s\n' "$(grep -c 'service name="tftp"' <<< "$BASELINE_RULES" || true)"
    remote_ok "$SERVER" "sudo firewall-cmd --zone=$ZONE --list-rich-rules"
    rules_before_running=$RUN_OUTPUT
    printf '[INFO] tftp rules running before the role run: %s\n' "$(grep -c 'service name="tftp"' <<< "$rules_before_running" || true)"
    # P1: with a tftp or atftpd rule for the unlisted source in the zone, no refusal can be shown.
    if rule=$(unlisted_has_service_rule "$BASELINE_RULES"); then
        incomplete "the permanent configuration of the zone holds a tftp or atftpd rule for the unlisted source: $rule"
    fi
    if rule=$(unlisted_has_service_rule "$rules_before_running"); then
        incomplete "the running configuration of the zone holds a tftp or atftpd rule for the unlisted source: $rule"
    fi
    record_pass 'P1 the zone holds no tftp or atftpd rule for the unlisted source'
    play "$(extra_vars 69)"
    require 'T1 role run exits zero' test "$PLAY_STATUS" -eq 0
    remote_ok "$SERVER" 'cd /opt/src/atftp-env && sudo make service.check'
    require 'T1 service.check prints PASS' grep -qx 'PASS: installed service configuration' <<< "$RUN_OUTPUT"
    remote_ok "$SERVER" 'stat -c "%U:%G %a" /srv/tftp/device1 /srv/tftp/device2'
    require 'T1 device directories are root:root 0755' test "$RUN_OUTPUT" = $'root:root 755\nroot:root 755'
    remote_ok "$SERVER" 'systemctl is-enabled atftpd.socket'
    require 'T1 socket is enabled' test "$RUN_OUTPUT" = enabled
    remote "$SERVER" 'systemctl is-active atftpd.socket'
    require 'T1 socket is not started' test "$RUN_OUTPUT" = inactive
    remote_ok "$SERVER" "sudo firewall-cmd --get-active-zones"
    printf '[INFO] active zones: %s\n' "$(tr '\n' ' ' <<< "$RUN_OUTPUT")"
    require 'T1 the interface is in the configured zone' grep -qx "$ZONE" <<< "$RUN_OUTPUT"
    remote_ok "$SERVER" "sudo firewall-cmd --zone=$ZONE --list-rich-rules"
    rules_after_play=$RUN_OUTPUT
    printf '[INFO] rich rules: %s\n' "$(tr '\n' ' ' <<< "$rules_after_play")"
    require 'T1 one rich rule names the client network and the tftp service' \
        test "$(grep -c "source address=\"$CLIENT_VM\".*service name=\"tftp\"" <<< "$rules_after_play")" -eq 1
    require 'T1 A1 each listed address has exactly one tftp rule' listed_have_one_rule "$rules_after_play"
    printf '[INFO] tftp rules of other addresses before the role run: %s\n' \
        "$(tftp_rules_outside_list "$BASELINE_RULES" | sort | tr '\n' ' ')"
    printf '[INFO] tftp rules of other addresses after the role run: %s\n' \
        "$(tftp_rules_outside_list "$rules_after_play" | sort | tr '\n' ' ')"
    require 'T1 A2 no other address has a tftp rule after the role run' \
        test -z "$(tftp_rules_outside_list "$rules_after_play")"
    remote_ok "$SERVER" 'getenforce'
    mode=${RUN_OUTPUT,,}
    remote_ok "$SERVER" 'ls -Zd /srv/tftp'
    context=$RUN_OUTPUT
    printf '[INFO] host SELinux: %s; %s\n' "$mode" "$context"
    printf '[INFO] role report: %s\n' "$(grep -o 'SELinux mode [^"]*' <<< "$PLAY_OUTPUT" | head -1)"
    require 'T1 role reports the SELinux mode of the host' grep -qF "SELinux mode enabled $mode;" <<< "$PLAY_OUTPUT"
    require 'T1 role reports the context of the published root' grep -qF "; $context" <<< "$PLAY_OUTPUT"

    # Publish a file, provision both sources, and start the socket.
    require 'fixture is published on the server' push "$SERVER" "$FIXTURE" \
        "sudo tee /srv/tftp/$PUBLISHED >/dev/null && sudo chmod 0644 /srv/tftp/$PUBLISHED"
    require 'client is copied to the client virtual machine' copy_client_to_vm "$CLIENT_VM"
    require 'client script is copied to the client virtual machine' push "$CLIENT_VM" "$TEST_ROOT/tests/client.bash" 'cat > client.bash'
    require 'expected file is copied to the client virtual machine' push "$CLIENT_VM" "$FIXTURE" 'cat > expected.txt'
    remote_ok "$CLIENT_VM" '/opt/atftp/bin/atftp --help 2>&1 | head -1'
    printf '[INFO] client virtual machine usage line: %s\n' "$RUN_OUTPUT"
    require 'client runs on the client virtual machine' grep -q '^Usage' <<< "$RUN_OUTPUT"
    if [[ -n $UNLISTED_CLIENT ]]; then
        require 'client is copied to the unlisted client virtual machine' copy_client_to_vm "$UNLISTED_CLIENT"
        require 'client script is copied to the unlisted client virtual machine' \
            push "$UNLISTED_CLIENT" "$TEST_ROOT/tests/client.bash" 'cat > client.bash'
        require 'expected file is copied to the unlisted client virtual machine' \
            push "$UNLISTED_CLIENT" "$FIXTURE" 'cat > expected.txt'
        remote_ok "$UNLISTED_CLIENT" '/opt/atftp/bin/atftp --help 2>&1 | head -1'
        printf '[INFO] unlisted client virtual machine usage line: %s\n' "$RUN_OUTPUT"
        require 'client runs on the unlisted client virtual machine' grep -q '^Usage' <<< "$RUN_OUTPUT"
    else
        require 'client is copied to this host' copy_client_to_host
        RUN_OUTPUT=$("$WORKSPACE/local/atftp/bin/atftp" --help 2>&1 | head -1)
        printf '[INFO] this host usage line: %s\n' "$RUN_OUTPUT"
        require 'client runs on this host' grep -q '^Usage' <<< "$RUN_OUTPUT"
    fi
    remote_ok "$SERVER" 'date "+%m/%d/%Y %H:%M:%S"'
    AUDIT_START=$RUN_OUTPUT
    remote_ok "$SERVER" 'sudo systemctl start atftpd.socket'

    # T2: the listed client downloads; the unlisted host is refused; stopping firewalld is the control.
    download client 69
    require 'T2 listed client downloads the file' test "$RUN_STATUS" -eq 0
    require 'T2 downloaded file is byte-identical' grep -q 'download content matches' <<< "$RUN_OUTPUT"
    download host 69
    require 'T2 unlisted source does not receive the file' test "$RUN_STATUS" -ne 0
    require 'T2 client reports a failed transfer' grep -q 'client exited' <<< "$RUN_OUTPUT"
    remote_ok "$SERVER" 'sudo systemctl stop firewalld'
    download host 69
    require 'T2 unlisted source downloads while firewalld is stopped' test "$RUN_STATUS" -eq 0
    require 'T2 downloaded file is byte-identical while firewalld is stopped' grep -q 'download content matches' <<< "$RUN_OUTPUT"
    remote_ok "$SERVER" 'sudo systemctl start firewalld'
    remote "$SERVER" 'systemctl is-active firewalld'
    require 'T2 firewalld is active again' test "$RUN_OUTPUT" = active
    remote_ok "$SERVER" "sudo firewall-cmd --zone=$ZONE --list-rich-rules"
    require 'T2 rules are restored' grep -q "source address=\"$CLIENT_VM\"" <<< "$RUN_OUTPUT"
    download host 69
    require 'T2 unlisted source is refused again after firewalld starts' test "$RUN_STATUS" -ne 0

    # T3: the same two results on a non-default port; the connection tracking helper outcome is recorded.
    remote_ok "$SERVER" 'sudo systemctl stop atftpd.socket'
    play "$(extra_vars "$PORT_CUSTOM")"
    require 'T3 role run on the custom port exits zero' test "$PLAY_STATUS" -eq 0
    remote_ok "$SERVER" 'sudo systemctl start atftpd.socket'
    PORT=$PORT_CUSTOM
    printf '[INFO] helper module loaded before the custom-port download: %s\n' "$(helper_count)"
    remote_ok "$SERVER" 'sudo firewall-cmd --permanent --get-helpers; sudo firewall-cmd --permanent --info-service=atftpd'
    printf '[INFO] firewalld helpers and service: %s\n' "$(tr '\n' ' ' <<< "$RUN_OUTPUT")"
    remote_ok "$SERVER" "sudo firewall-cmd --zone=$ZONE --list-rich-rules"
    printf '[INFO] rich rules on the custom port: %s\n' "$(tr '\n' ' ' <<< "$RUN_OUTPUT")"
    download client "$PORT"
    printf '[INFO] listed source on port %s: exit %s: %s\n' "$PORT" "$RUN_STATUS" "$RUN_OUTPUT"
    require 'T3 listed client downloads the file on the custom port' test "$RUN_STATUS" -eq 0
    require 'T3 downloaded file is byte-identical' grep -q 'download content matches' <<< "$RUN_OUTPUT"
    download host "$PORT"
    require 'T3 unlisted source does not receive the file on the custom port' test "$RUN_STATUS" -ne 0
    printf '[INFO] helper module loaded after the custom-port downloads: %s\n' "$(helper_count)"
    remote "$SERVER" 'sudo journalctl -u firewalld --no-pager | grep -ci helper || true'
    printf '[INFO] firewalld helper messages: %s\n' "$RUN_OUTPUT"

    # T4: the audit log holds no denial that names atftpd for the period of T2 and T3.
    remote_ok "$SERVER" 'systemctl is-active auditd; getenforce'
    printf '[INFO] audit: %s\n' "$(tr '\n' ' ' <<< "$RUN_OUTPUT")"
    remote "$SERVER" "sudo ausearch -m avc,user_avc -ts $AUDIT_START 2>&1 || true"
    printf '[INFO] denials since %s: %s\n' "$AUDIT_START" "$RUN_OUTPUT"
    require 'T4 the audit search ran' grep -Eq 'no matches|type=(USER_)?AVC' <<< "$RUN_OUTPUT"
    require 'T4 no denial names atftpd' bash -c '! grep -q atftpd <<< "$1"' _ "$RUN_OUTPUT"

    # T5: after a reboot the socket is active, the rules persist, and the listed client downloads.
    before_rules=$(rules_of_server)
    remote_ok "$SERVER" 'cat /proc/sys/kernel/random/boot_id'
    boot_before=$RUN_OUTPUT
    remote "$SERVER" 'sudo systemctl reboot'
    wait_for_reboot "$boot_before"
    remote "$SERVER" 'systemctl is-active atftpd.socket'
    require 'T5 socket is active after the reboot' test "$RUN_OUTPUT" = active
    remote "$SERVER" 'systemctl is-active firewalld'
    require 'T5 firewalld is active after the reboot' test "$RUN_OUTPUT" = active
    after_rules=$(rules_of_server)
    printf '[INFO] rules before the reboot: %s\n' "$(tr '\n' ' ' <<< "$before_rules")"
    printf '[INFO] rules after the reboot: %s\n' "$(tr '\n' ' ' <<< "$after_rules")"
    require 'T5 rules are unchanged after the reboot' test "$after_rules" = "$before_rules"
    download client "$PORT"
    require 'T5 listed client downloads the file after the reboot' test "$RUN_STATUS" -eq 0
    require 'T5 downloaded file is byte-identical' grep -q 'download content matches' <<< "$RUN_OUTPUT"
    download host "$PORT"
    require 'T5 unlisted source is refused after the reboot' test "$RUN_STATUS" -ne 0
}

trap cleanup EXIT
main "$@"
