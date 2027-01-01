#!/bin/bash -p

# Runs the Ansible role against containers of the platform of ATFTP_PLATFORM with real systemd.
# Requires docker, ansible-playbook, and the community.docker collection on this host.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
# shellcheck source=tests/lib.bash
source "${BASH_SOURCE[0]%/*}/lib.bash"

# The commands and texts that differ between the distribution families.
if [[ $PLATFORM == debian-* ]]; then
    readonly LIST_PACKAGES='dpkg-query -W | sort' OTHER_UNIT=tftpd-hpa.service PLANNED_PACKAGE='^ +"autoconf",?$'
    readonly -a OTHER_INSTALL=(bash -c 'apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y tftpd-hpa')
else
    readonly LIST_PACKAGES='rpm -qa | sort' OTHER_UNIT=tftp.socket PLANNED_PACKAGE='^ +".* autoconf '
    readonly -a OTHER_INSTALL=(dnf install -y tftp-server)
fi
# The paths and texts that differ between the installation methods.
if [[ $INSTALL_METHOD == package ]]; then
    readonly CLIENT=/usr/bin/atftp UNIT_FILE=/etc/systemd/system/atftpd.service.d/10-atftp-env.conf
    readonly PLANNED_STEPS='then install the configuration and the unit drop-ins'
    readonly PLANNED_METHOD_PACKAGE='^ +"atftpd",?$'
else
    readonly CLIENT=/opt/atftp/bin/atftp UNIT_FILE=/etc/systemd/system/atftpd.service
    readonly PLANNED_STEPS='then build and install the programs'
    readonly PLANNED_METHOD_PACKAGE=$PLANNED_PACKAGE
fi
readonly PLAY_TIMEOUT=1800
readonly READY_TIMEOUT=60
readonly NETWORKS='["192.0.2.0/24","198.51.100.0/24"]'
readonly UPLOAD_NAME=incoming
# A published commit that is not the head of master.
readonly OTHER_COMMIT=913113b1a11aa70b4e45dc20834f2a9ee5c92fb1
readonly RULE_OTHER_SERVICE='rule family="ipv4" source address="203.0.113.6" service name="ssh" accept'
readonly RULE_REJECT='rule family="ipv4" source address="203.0.113.5" service name="tftp" reject'
readonly RULE_OTHER_SPELLING='rule family="ipv4" source address="198.51.100.7/32" service name="tftp" accept'
# Entries that open the service without a rule of the role, as firewall-cmd option and value.
readonly -a OTHER_OPENINGS=(
    'service=tftp'
    'port=69/udp'
    'rich-rule=rule service name="tftp" accept'
    'rich-rule=rule family="ipv4" source NOT address="203.0.113.3" service name="tftp" accept'
    'rich-rule=rule priority="-5" family="ipv4" source address="203.0.113.2" service name="tftp" accept'
    'rich-rule=rule family="ipv4" source address="203.0.113.1" service name="tftp" log prefix="t" level="info" accept'
    'rich-rule=rule family="ipv4" source address="203.0.113.4" port port="69" protocol="udp" accept'
)
declare -a CONTAINERS=()
declare PLAY_STATUS=0 PLAY_OUTPUT=''

function cleanup {
    local status=$? name
    for name in "${CONTAINERS[@]}"; do
        docker rm --force "$name" >/dev/null 2>&1 || true
    done
    if (( TEST_FAILED != 0 )); then status=1; fi
    finish "$status"
    if (( status == 0 )); then
        printf 'PASS: Ansible role on a %s container\n' "$PLATFORM"
    fi
    exit "$status"
}

function start_container {
    local name=$1 state deadline
    CONTAINERS+=("$name")
    run docker run --detach --privileged --cgroupns=private --tmpfs /run --tmpfs /run/lock --name "$name" "$ROLE_IMAGE"
    deadline=$((SECONDS + READY_TIMEOUT))
    until state=$(docker exec "$name" systemctl is-system-running 2>/dev/null) && [[ $state == running ]]; do
        if (( SECONDS >= deadline )); then
            printf '[ABORT] container %s did not reach running: %s\n' "$name" "$state" >&2
            exit 1
        fi
        sleep 1
    done
}

function play {
    local name=$1 extra=$2
    shift 2
    PLAY_STATUS=0
    PLAY_OUTPUT=$(cd -- "$TEST_ROOT/tests/role" && ANSIBLE_CONFIG=ansible.cfg timeout "$PLAY_TIMEOUT" \
        ansible-playbook playbook.yml -i "$name," -c community.docker.docker -e "$ROLE_VARS" -e "$extra" "$@" 2>&1) || PLAY_STATUS=$?
    printf '%s\n' "$PLAY_OUTPUT" >> "$WORKSPACE/play.log"
}

# Prints the output of the named task in the last role run.
function task_output {
    awk -v name="$1" '/^TASK /{show = index($0, name)} show' <<< "$PLAY_OUTPUT"
}

# Runs the role in check mode and shows the differences of files.
function dry_run {
    play "$1" "$2" --check --diff
}

# Prints what a role run can change: packages, accounts, units, files, and the firewall. Ansible keeps
# its own temporary files under /root/.ansible, and the package manager its cache under /var.
function snapshot {
    docker exec "$1" bash -c "$LIST_PACKAGES"'; sha256sum /etc/passwd /etc/group
        ls -lR --time-style=full-iso /srv /opt /etc/systemd/system /etc/firewalld 2>/dev/null
        firewall-cmd --permanent --zone=public --list-all; firewall-cmd --zone=public --list-all; systemctl is-active atftpd.socket || true'
}

function inside {
    local name=$1
    shift
    docker exec "$name" "$@"
}

# Counts the results "changed" of the two tasks that add and remove rules in the last role run.
function changed_rule_tasks {
    awk '/^TASK /{rule = /Add the missing rich rules|Remove the rich rules of sources/} rule && /^changed:/{n++} END{print n + 0}' \
        <<< "$PLAY_OUTPUT"
}

function main {
    local c1=atftp-role-t1 c2=atftp-role-t2 c3=atftp-role-t3 c4=atftp-role-t4 c5=atftp-role-t5 c6=atftp-role-t6
    local before after rules extra setting value listed commit advice
    plan_checks \
        'installation with valid settings' \
        'one rule for each client network' \
        'second run changes nothing' \
        'rules of other owners stay' \
        'dry run on the installed host' \
        'checkout at another commit' \
        'non-default port and options' \
        'distribution TFTP socket' \
        'invalid settings' \
        'dry run on a new host' \
        'zone that opens the service in another way' \
        'upload directory below the root' \
        'upload directory inside a device directory'
    if [[ $PLATFORM == debian-13 ]]; then PLANNED_CHECKS+=('distribution atftpd package'); fi
    if [[ $INSTALL_METHOD == package ]]; then PLANNED_CHECKS+=('source installation present' 'rerun on an active socket'); fi
    require 'docker is available' command -v docker
    require 'ansible-playbook is available' command -v ansible-playbook
    WORKSPACE=$(mktemp -d "$TEST_ROOT/work/tmp/atftp-role.XXXXXX")
    printf '[INFO] platform %s\n' "$PLATFORM"
    run docker build --quiet "${ROLE_BUILD_ARGS[@]}" --tag "$ROLE_IMAGE" "$TEST_ROOT/tests/role"
    extra='{"TFTPD_CLIENT_NETWORKS":'"$NETWORKS"',"TFTPD_FIREWALL_ZONE":"public"}'

    # T1: valid inputs on a container without the service.
    start_container "$c1"
    play "$c1" "$extra"
    require 'T1 role run exits zero' test "$PLAY_STATUS" -eq 0
    require 'T1 service.check prints the pass line' \
        bash -c 'docker exec "$1" make -C /opt/src/atftp-env service.check | grep -qx "PASS: installed service configuration"' _ "$c1"
    require 'T1 published root is root:atftp 0755' \
        test "$(inside "$c1" stat -c '%U:%G %a' /srv/tftp)" = 'root:atftp 755'
    require 'T1 device1 is root:root 0755' test "$(inside "$c1" stat -c '%U:%G %a' /srv/tftp/device1)" = 'root:root 755'
    require 'T1 device2 is root:root 0755' test "$(inside "$c1" stat -c '%U:%G %a' /srv/tftp/device2)" = 'root:root 755'
    require 'T1 socket is enabled' test "$(inside "$c1" systemctl is-enabled atftpd.socket)" = enabled
    require 'T1 socket is not started' test "$(docker exec "$c1" systemctl is-active atftpd.socket || true)" = inactive
    require 'T1 options disable multicast' inside "$c1" grep -q -- '--no-multicast' /opt/atftp/atftpd.conf
    require 'T1 default options equal the line installed before the role took the limit and timeouts' \
        test "$(inside "$c1" grep '^OPTIONS=' /opt/atftp/atftpd.conf)" = \
        'OPTIONS="--tftpd-timeout 300 --retry-timeout 5 --no-multicast --maxthread 100 --verbose=100 /srv/tftp"'
    complete_check 'installation with valid settings'

    # T4, default port: one tftp service rule per client network.
    rules=$(inside "$c1" firewall-cmd --zone=public --list-rich-rules)
    require 'T4 rule for the first client network' \
        grep -qx 'rule family="ipv4" source address="192.0.2.0/24" service name="tftp" accept' <<< "$rules"
    require 'T4 rule for the second client network' \
        grep -qx 'rule family="ipv4" source address="198.51.100.0/24" service name="tftp" accept' <<< "$rules"
    require 'T4 two rules in the zone' test "$(wc -l <<< "$rules")" -eq 2
    complete_check 'one rule for each client network'

    # T5: a second run leaves the check passing and the state unchanged.
    before=$(inside "$c1" bash -c 'stat -c "%n %U:%G %a" /srv/tftp/* ; firewall-cmd --zone=public --list-rich-rules | sort')
    play "$c1" "$extra"
    require 'T5 second run exits zero' test "$PLAY_STATUS" -eq 0
    after=$(inside "$c1" bash -c 'stat -c "%n %U:%G %a" /srv/tftp/* ; firewall-cmd --zone=public --list-rich-rules | sort')
    require 'T5 directories and rules are unchanged' test "$before" = "$after"
    complete_check 'second run changes nothing'

    # T6: the role replaces another spelling of a listed address and leaves the rules that it does not
    # own: a rule of another service, and a rule that rejects the tftp service.
    for value in "$RULE_OTHER_SERVICE" "$RULE_REJECT" "$RULE_OTHER_SPELLING"; do
        run docker exec "$c1" firewall-cmd --permanent --zone=public --add-rich-rule="$value"
    done
    run docker exec "$c1" firewall-cmd --reload
    listed='{"TFTPD_CLIENT_NETWORKS":["192.0.2.0/24","198.51.100.7"],"TFTPD_CLIENT_NETWORKS_REMOVED":["198.51.100.0/24"],"TFTPD_FIREWALL_ZONE":"public"}'
    play "$c1" "$listed"
    require 'T6 run with other rules in the zone exits zero' test "$PLAY_STATUS" -eq 0
    rules=$(inside "$c1" firewall-cmd --permanent --zone=public --list-rich-rules)
    require 'T6 rule of another service stays' grep -qxF "$RULE_OTHER_SERVICE" <<< "$rules"
    require 'T6 rule that rejects the tftp service stays' grep -qxF "$RULE_REJECT" <<< "$rules"
    require 'T6 other spelling of the listed address is removed' test "$(grep -cxF "$RULE_OTHER_SPELLING" <<< "$rules" || true)" -eq 0
    require 'T6 listed spelling is present' \
        grep -qxF 'rule family="ipv4" source address="198.51.100.7" service name="tftp" accept' <<< "$rules"
    require 'T6 four rules in the zone' test "$(wc -l <<< "$rules")" -eq 4
    require 'T6 removed rules are named in the output' grep -qF '198.51.100.7/32' <<< "$PLAY_OUTPUT"
    play "$c1" "$listed"
    require 'T6 second run with the same list exits zero' test "$PLAY_STATUS" -eq 0
    require 'T6 second run changes no firewall rule' test "$(changed_rule_tasks)" -eq 0
    require 'T6 permanent rules are equal after the second run' \
        test "$(inside "$c1" firewall-cmd --permanent --zone=public --list-rich-rules)" = "$rules"
    require 'T6 running rules equal the permanent ones' \
        test "$(inside "$c1" firewall-cmd --zone=public --list-rich-rules | sort)" = "$(sort <<< "$rules")"
    complete_check 'rules of other owners stay'

    # T8: a dry run on the installed host names the rules to add and to remove and changes nothing.
    before=$(snapshot "$c1")
    dry_run "$c1" '{"TFTPD_CLIENT_NETWORKS":["192.0.2.0/24","203.0.113.9"],"TFTPD_CLIENT_NETWORKS_REMOVED":["198.51.100.7"],"TFTPD_MAXTHREAD":150,"TFTPD_FIREWALL_ZONE":"public"}'
    require 'T8 dry run on the installed host exits zero' test "$PLAY_STATUS" -eq 0
    require 'T8 dry run names the source to add' \
        grep -qF '203.0.113.9' <<< "$(task_output 'Name the sources whose rules a run would add')"
    require 'T8 dry run names the rule to remove' \
        grep -qF '198.51.100.7' <<< "$(task_output 'Name the rules that a run would remove')"
    require 'T8 dry run shows the changed setting' grep -qx '+MAXTHREAD=150' <<< "$PLAY_OUTPUT"
    require 'T8 dry run changes nothing on the installed host' test "$(snapshot "$c1")" = "$before"
    dry_run "$c1" '{"TFTPD_CLIENT_NETWORKS":["192.0.2.0/24"],"TFTPD_FIREWALL_ZONE":"public"}'
    require 'T8 dry run with an unnamed removal fails' test "$PLAY_STATUS" -ne 0
    require 'T8 dry run message names the unnamed source' \
        grep -qF 'sources that are not in TFTPD_CLIENT_NETWORKS: 198.51.100.7. Add each' <<< "$PLAY_OUTPUT"
    complete_check 'dry run on the installed host'

    # T9: a checkout at another commit than the requested version stops the role. The full and the short
    # form of the commit of the checkout are accepted, an unknown version is named as such, and the
    # commands of the message bring the checkout to the requested commit.
    commit=$(inside "$c1" git -C /opt/src/atftp-env rev-parse HEAD)
    run docker exec "$c1" git -C /opt/src/atftp-env checkout --quiet "$OTHER_COMMIT"
    play "$c1" "$listed"
    require 'T9 run with a checkout at another commit fails' test "$PLAY_STATUS" -ne 0
    require 'T9 message names the commit of the checkout and the requested one' \
        grep -qF "is at commit $OTHER_COMMIT, and atftp_repo_version master is $commit." <<< "$PLAY_OUTPUT"
    advice=$(sed -n 's/.*Run on the target as root: \(.*\)\. Or set atftp_repo_version.*/\1/p' <<< "$PLAY_OUTPUT" | head -n 1)
    require 'T9 message gives commands for the target' test -n "$advice"
    dry_run "$c1" "${listed%\}}"',"atftp_repo_version":"'"${OTHER_COMMIT:0:10}"'"}'
    require 'T9 dry run with the short commit of the checkout exits zero' test "$PLAY_STATUS" -eq 0
    dry_run "$c1" "${listed%\}}"',"atftp_repo_version":"'"$OTHER_COMMIT"'"}'
    require 'T9 dry run with the full commit of the checkout exits zero' test "$PLAY_STATUS" -eq 0
    dry_run "$c1" "${listed%\}}"',"atftp_repo_version":"no-such-version"}'
    require 'T9 unknown version fails' test "$PLAY_STATUS" -ne 0
    require 'T9 message says that the repository does not have the version' \
        grep -qF 'atftp_repo_version no-such-version names no branch or tag' <<< "$PLAY_OUTPUT"
    run docker exec "$c1" bash -c "$advice"
    require 'T9 commands of the message bring the checkout to the requested commit' \
        test "$(inside "$c1" git -C /opt/src/atftp-env rev-parse HEAD)" = "$commit"
    dry_run "$c1" "$listed"
    require 'T9 dry run after the commands of the message exits zero' test "$PLAY_STATUS" -eq 0
    complete_check 'checkout at another commit'

    # T4, non-default port: the service and the rules follow TFTPD_PORT.
    start_container "$c2"
    play "$c2" "${extra%\}}"',"TFTPD_PORT":6969,"TFTPD_MAXTHREAD":250,"TFTPD_TIMEOUT":120,"TFTPD_RETRY_TIMEOUT":3,"TFTPD_VERBOSE":6}'
    require 'T4 run with a non-default port exits zero' test "$PLAY_STATUS" -eq 0
    require 'settings given to the role reach the options line' \
        test "$(inside "$c2" grep '^OPTIONS=' /opt/atftp/atftpd.conf)" = \
        'OPTIONS="--tftpd-timeout 120 --retry-timeout 3 --no-multicast --maxthread 250 --verbose=6 /srv/tftp"'
    play "$c2" "${extra%\}}"',"TFTPD_PORT":6969,"TFTPD_MAXTHREAD":300,"TFTPD_TIMEOUT":120,"TFTPD_RETRY_TIMEOUT":3,"TFTPD_VERBOSE":6}'
    require 'rerun with a changed thread limit exits zero' test "$PLAY_STATUS" -eq 0
    require 'rerun on the installed service updates the options line' \
        test "$(inside "$c2" grep '^OPTIONS=' /opt/atftp/atftpd.conf)" = \
        'OPTIONS="--tftpd-timeout 120 --retry-timeout 3 --no-multicast --maxthread 300 --verbose=6 /srv/tftp"'
    require 'T4 service atftpd names the configured port' \
        test "$(inside "$c2" firewall-cmd --permanent --service=atftpd --get-ports)" = '6969/udp'
    rules=$(inside "$c2" firewall-cmd --zone=public --list-rich-rules)
    require 'T4 rules name the atftpd service' test "$(grep -c 'service name="atftpd" accept' <<< "$rules")" -eq 2
    require 'T4 no rule uses the tftp service' test "$(grep -c 'service name="tftp"' <<< "$rules" || true)" -eq 0
    complete_check 'non-default port and options'

    # T2: a distribution TFTP socket stops the role before any change.
    start_container "$c3"
    run docker exec "$c3" "${OTHER_INSTALL[@]}"
    run docker exec "$c3" systemctl enable "$OTHER_UNIT"
    play "$c3" "$extra"
    require 'T2 run fails' test "$PLAY_STATUS" -ne 0
    require "T2 message names $OTHER_UNIT" grep -q "$OTHER_UNIT is active or enabled" <<< "$PLAY_OUTPUT"
    require 'T2 no atftpd socket unit' bash -c '! docker exec "$1" systemctl cat atftpd.socket >/dev/null 2>&1' _ "$c3"
    require 'T2 no checkout' bash -c '! docker exec "$1" test -e /opt/src/atftp-env' _ "$c3"
    require 'T2 no firewalld rule' test -z "$(inside "$c3" firewall-cmd --zone=public --list-rich-rules)"
    complete_check 'distribution TFTP socket'

    # On Debian the distribution package of the same unit names stops the role before any change.
    if [[ $PLATFORM == debian-13 ]]; then
        start_container "$c6"
        run docker exec "$c6" bash -c 'apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y atftpd'
        play "$c6" "$extra"
        require 'run with the atftpd package fails' test "$PLAY_STATUS" -ne 0
        require 'message names the atftpd package' grep -q 'The package atftpd is installed' <<< "$PLAY_OUTPUT"
        require 'no checkout with the atftpd package' bash -c '! docker exec "$1" test -e /opt/src/atftp-env' _ "$c6"
        require 'no firewalld rule with the atftpd package' test -z "$(inside "$c6" firewall-cmd --zone=public --list-rich-rules)"
        complete_check 'distribution atftpd package'
    fi

    # The package method refuses a host with a source installation, which the role makes first.
    if [[ $INSTALL_METHOD == package ]]; then
        start_container "$c6"
        play "$c6" "${extra%\}}"',"atftp_install_method":"source"}'
        require 'source installation before the package method exits zero' test "$PLAY_STATUS" -eq 0
        play "$c6" "$extra"
        require 'package method on a source installation fails' test "$PLAY_STATUS" -ne 0
        require 'message names the source installation' grep -q 'A source installation is present' <<< "$PLAY_OUTPUT"
        require 'no package after the refused run' bash -c '! docker exec "$1" test -e /usr/sbin/in.tftpd' _ "$c6"
        complete_check 'source installation present'
    fi

    # T3: invalid inputs stop the role before any change and name the setting.
    start_container "$c4"
    play "$c4" '{"TFTPD_CLIENT_NETWORKS":[],"TFTPD_FIREWALL_ZONE":"public"}'
    require 'T3 empty client networks fail' test "$PLAY_STATUS" -ne 0
    require 'T3 message names TFTPD_CLIENT_NETWORKS' grep -q 'TFTPD_CLIENT_NETWORKS must be' <<< "$PLAY_OUTPUT"
    play "$c4" '{"TFTPD_CLIENT_NETWORKS":'"$NETWORKS"'}'
    require 'T3 missing zone fails' test "$PLAY_STATUS" -ne 0
    require 'T3 message names TFTPD_FIREWALL_ZONE' grep -q 'TFTPD_FIREWALL_ZONE must' <<< "$PLAY_OUTPUT"
    play "$c4" '{"TFTPD_CLIENT_NETWORKS":'"$NETWORKS"',"TFTPD_FIREWALL_ZONE":"public","TFTPD_PORT":"abc"}'
    require 'T3 non-numeric port fails' test "$PLAY_STATUS" -ne 0
    require 'T3 message names TFTPD_PORT' grep -q 'TFTPD_PORT must be' <<< "$PLAY_OUTPUT"
    for setting in TFTPD_MAXTHREAD TFTPD_TIMEOUT TFTPD_RETRY_TIMEOUT; do
        for value in '"abc"' 0; do
            play "$c4" "${extra%\}}"',"'"$setting"'":'"$value"'}'
            require "T3 $setting=$value fails" test "$PLAY_STATUS" -ne 0
            require "T3 message names $setting" grep -q "$setting must be an integer of at least 1" <<< "$PLAY_OUTPUT"
        done
    done
    for value in '"abc"' 8; do
        play "$c4" "${extra%\}}"',"TFTPD_VERBOSE":'"$value"'}'
        require "T3 TFTPD_VERBOSE=$value fails" test "$PLAY_STATUS" -ne 0
        require 'T3 message names TFTPD_VERBOSE' grep -q 'TFTPD_VERBOSE must be an integer from 0 to 7' <<< "$PLAY_OUTPUT"
    done
    play "$c4" "${extra%\}}"',"atftp_install_method":"archive"}'
    require 'unknown installation method fails' test "$PLAY_STATUS" -ne 0
    require 'message names atftp_install_method' grep -q 'atftp_install_method must be source, or package' <<< "$PLAY_OUTPUT"
    play "$c4" "${extra%\}}"',"TFTPD_UPLOAD":2}'
    require 'upload switch other than 0 or 1 fails' test "$PLAY_STATUS" -ne 0
    require 'message names TFTPD_UPLOAD' grep -q 'TFTPD_UPLOAD must be 0 or 1' <<< "$PLAY_OUTPUT"
    for value in '"a/b"' '".hidden"' '"device1"' '"device1/a/b"' '"device1/.."' '"device1/"'; do
        play "$c4" "${extra%\}}"',"TFTPD_UPLOAD":1,"TFTPD_UPLOAD_DIR":'"$value"'}'
        require "upload directory name $value fails" test "$PLAY_STATUS" -ne 0
        require 'message names TFTPD_UPLOAD_DIR' grep -q 'TFTPD_UPLOAD_DIR must be a name' <<< "$PLAY_OUTPUT"
    done
    require 'T3 no checkout after the invalid runs' bash -c '! docker exec "$1" test -e /opt/src/atftp-env' _ "$c4"
    require 'T3 no firewalld rule after the invalid runs' test -z "$(inside "$c4" firewall-cmd --zone=public --list-rich-rules)"
    complete_check 'invalid settings'

    # T8: a dry run on a host without the service names the packages and the installation and changes
    # nothing. An address in both lists stops it.
    before=$(snapshot "$c4")
    dry_run "$c4" "$extra"
    require 'T8 dry run on a new host exits zero' test "$PLAY_STATUS" -eq 0
    require 'T8 dry run lists the packages to install' grep -qE "$PLANNED_METHOD_PACKAGE" <<< "$PLAY_OUTPUT"
    require 'T8 dry run names the steps that it leaves out' grep -qF "$PLANNED_STEPS" <<< "$PLAY_OUTPUT"
    require 'T8 dry run changes nothing on a new host' test "$(snapshot "$c4")" = "$before"
    play "$c4" "${extra%\}}"',"TFTPD_CLIENT_NETWORKS_REMOVED":["192.0.2.0/24"]}'
    require 'T8 network in both lists fails' test "$PLAY_STATUS" -ne 0
    require 'T8 message names TFTPD_CLIENT_NETWORKS_REMOVED' grep -q 'TFTPD_CLIENT_NETWORKS_REMOVED must be a list' <<< "$PLAY_OUTPUT"
    complete_check 'dry run on a new host'

    # T7: a zone that opens the service in another way stops the role before any change.
    for value in "${OTHER_OPENINGS[@]}"; do
        run docker exec "$c4" firewall-cmd --zone=public "--add-${value%%=*}=${value#*=}"
        play "$c4" "$extra"
        require "T7 run fails with ${value#*=}" test "$PLAY_STATUS" -ne 0
        require 'T7 message says that the zone opens the service and names the entry' \
            grep -qF -- "opens the TFTP service in another way than the rules of this role: ${value#*=}. Remove" <<< "${PLAY_OUTPUT//\\/}"
        run docker exec "$c4" firewall-cmd --zone=public "--remove-${value%%=*}=${value#*=}"
    done
    run docker exec "$c4" firewall-cmd --permanent --zone=public --add-service=tftp
    play "$c4" "$extra"
    require 'T7 run fails with the service in the permanent zone only' test "$PLAY_STATUS" -ne 0
    require 'T7 no checkout after the refused runs' bash -c '! docker exec "$1" test -e /opt/src/atftp-env' _ "$c4"
    complete_check 'zone that opens the service in another way'

    # Uploads on with a non-default directory: the unit line, the directory, and a real upload.
    start_container "$c5"
    play "$c5" "${extra%\}}"',"TFTPD_UPLOAD":1,"TFTPD_UPLOAD_DIR":"'"$UPLOAD_NAME"'"}'
    require 'run with uploads on exits zero' test "$PLAY_STATUS" -eq 0
    require 'unit permits writes to the configured upload directory' \
        inside "$c5" grep -qx "ReadWritePaths=/srv/tftp/$UPLOAD_NAME" "$UNIT_FILE"
    require 'upload directory is atftp:atftp 0755' \
        test "$(inside "$c5" stat -c '%U:%G %a' "/srv/tftp/$UPLOAD_NAME")" = 'atftp:atftp 755'
    run docker exec "$c5" systemctl start atftpd.socket
    if [[ $INSTALL_METHOD == package ]]; then run docker exec "$c5" apt-get install -y atftp; fi
    run docker exec "$c5" "$CLIENT" --tftp-timeout 2 --put --remote-file "$UPLOAD_NAME/probe" \
        --local-file /opt/atftp/atftpd.conf 127.0.0.1 69
    require 'upload to the configured directory is stored whole' \
        inside "$c5" cmp -s /opt/atftp/atftpd.conf "/srv/tftp/$UPLOAD_NAME/probe"
    complete_check 'upload directory below the root'

    # The upload directory moves into a device directory on the installed service.
    run docker exec "$c5" systemctl stop atftpd.socket atftpd.service
    play "$c5" "${extra%\}}"',"TFTPD_UPLOAD":1,"TFTPD_UPLOAD_DIR":"device1/'"$UPLOAD_NAME"'"}'
    require 'rerun with an upload directory inside device1 exits zero' test "$PLAY_STATUS" -eq 0
    require 'unit permits writes to the directory inside device1' \
        inside "$c5" grep -qx "ReadWritePaths=/srv/tftp/device1/$UPLOAD_NAME" "$UNIT_FILE"
    require 'device1 stays root:root 0755' \
        test "$(inside "$c5" stat -c '%U:%G %a' /srv/tftp/device1)" = 'root:root 755'
    require 'directory inside device1 is atftp:atftp 0755' \
        test "$(inside "$c5" stat -c '%U:%G %a' "/srv/tftp/device1/$UPLOAD_NAME")" = 'atftp:atftp 755'
    run docker exec "$c5" systemctl start atftpd.socket
    run docker exec "$c5" "$CLIENT" --tftp-timeout 2 --put --remote-file "device1/$UPLOAD_NAME/probe" \
        --local-file /opt/atftp/atftpd.conf 127.0.0.1 69
    require 'upload to the directory inside device1 is stored whole' \
        inside "$c5" cmp -s /opt/atftp/atftpd.conf "/srv/tftp/device1/$UPLOAD_NAME/probe"
    complete_check 'upload directory inside a device directory'

    # A run on a serving host leaves the socket active, although the install stops the units.
    if [[ $INSTALL_METHOD == package ]]; then
        play "$c5" "${extra%\}}"',"TFTPD_UPLOAD":1,"TFTPD_UPLOAD_DIR":"device1/'"$UPLOAD_NAME"'"}'
        require 'rerun on an active socket exits zero' test "$PLAY_STATUS" -eq 0
        require 'socket is active after the rerun' test "$(docker exec "$c5" systemctl is-active atftpd.socket || true)" = active
        complete_check 'rerun on an active socket'
    fi
    require 'every planned check is completed' all_checks_completed
}

trap cleanup EXIT
main
