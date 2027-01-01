#!/bin/bash -p

# Verifies the firewalld rules created by the Ansible role with real TFTP clients.
# One server container per port, of the platform of ATFTP_PLATFORM, is attached to two Docker networks; a client container
# sits on each network. Only the first network is listed in TFTPD_CLIENT_NETWORKS, except in T4, which
# lists both and then removes the second one.
# Requires docker, ansible-playbook, and the community.docker collection on this host.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
# shellcheck source=tests/lib.bash
source "${BASH_SOURCE[0]%/*}/lib.bash"

readonly PLAY_TIMEOUT=1800
readonly READY_TIMEOUT=60
readonly NET_LISTED=atftp-role-net-listed
readonly NET_UNLISTED=atftp-role-net-unlisted
readonly SUBNET_LISTED=192.0.2.0/24
readonly SUBNET_UNLISTED=198.51.100.0/24
readonly PORT_CUSTOM=6969
readonly PUBLISHED=device1/probe.txt
declare -a CONTAINERS=()
declare -a NETWORKS=()
declare PLAY_STATUS=0 PLAY_OUTPUT=''

function cleanup {
    local status=$? name
    for name in "${CONTAINERS[@]}"; do
        docker rm --force "$name" >/dev/null 2>&1 || true
    done
    for name in "${NETWORKS[@]}"; do
        docker network rm "$name" >/dev/null 2>&1 || true
    done
    if (( TEST_FAILED != 0 )); then status=1; fi
    finish "$status"
    if (( status == 0 )); then
        printf 'PASS: Ansible role network acceptance on %s containers\n' "$PLATFORM"
    fi
    exit "$status"
}

function wait_running {
    local name=$1 state='' deadline
    deadline=$((SECONDS + READY_TIMEOUT))
    until state=$(docker exec "$name" systemctl is-system-running 2>/dev/null) && [[ $state == running ]]; do
        if (( SECONDS >= deadline )); then
            printf '[ABORT] container %s did not reach running: %s\n' "$name" "$state" >&2
            exit 1
        fi
        sleep 1
    done
}

function start_server {
    local name=$1
    CONTAINERS+=("$name")
    run docker run --detach --privileged --cgroupns=private --tmpfs /run --tmpfs /run/lock \
        --network "$NET_LISTED" --name "$name" "$ROLE_IMAGE"
    run docker network connect "$NET_UNLISTED" "$name"
    wait_running "$name"
}

function start_client {
    local name=$1 network=$2
    CONTAINERS+=("$name")
    run docker run --detach --network "$network" --name "$name" "$ROLE_IMAGE" sleep infinity
}

function address_of {
    docker inspect --format "{{(index .NetworkSettings.Networks \"$2\").IPAddress}}" "$1"
}

function play {
    local name=$1 extra=$2
    PLAY_STATUS=0
    PLAY_OUTPUT=$(cd -- "$TEST_ROOT/tests/role" && ANSIBLE_CONFIG=ansible.cfg timeout "$PLAY_TIMEOUT" \
        ansible-playbook playbook.yml -i "$name," -c community.docker.docker -e "$ROLE_VARS" -e "$extra" 2>&1) || PLAY_STATUS=$?
    printf '%s\n' "$PLAY_OUTPUT" >> "$WORKSPACE/play.log"
}

# Applies the role with another list, and with the networks named as removed, to an installed server.
# The service is stopped first, because the check at the end of the role refuses a server from before
# the run.
function apply_list {
    local name=$1 networks=$2 removed=${3:-[]}
    run docker exec "$name" systemctl stop atftpd.socket atftpd.service
    play "$name" '{"TFTPD_CLIENT_NETWORKS":'"$networks"',"TFTPD_CLIENT_NETWORKS_REMOVED":'"$removed"',"TFTPD_FIREWALL_ZONE":"public"}'
    run docker exec "$name" systemctl start atftpd.socket
}

# Downloads the published file inside a client container with the shipped client script.
function download {
    local client=$1 host=$2 port=$3
    RUN_STATUS=0
    RUN_OUTPUT=$(timeout "$COMMAND_TIMEOUT" docker exec "$client" /opt/client.bash --host "$host" \
        --port "$port" --remote "$PUBLISHED" --expected /opt/expected.txt 2>&1) || RUN_STATUS=$?
    printf 'download %s -> %s:%s exit %s\n%s\n' "$client" "$host" "$port" "$RUN_STATUS" "$RUN_OUTPUT" \
        >> "$WORKSPACE/download.log"
}

function provision_client {
    local client=$1 source=$2
    if [[ $INSTALL_METHOD == package ]]; then
        # The server has no client of its own build, so the client takes the distribution one.
        run docker exec "$client" bash -c 'apt-get update && apt-get install -y atftp && mkdir -p /opt/atftp/bin && ln -s /usr/bin/atftp /opt/atftp/bin/atftp'
    else
        run bash -c 'docker exec "$1" tar -C /opt -cf - atftp | docker exec -i "$2" tar -C /opt -xf -' _ "$source" "$client"
    fi
    run docker cp "$TEST_ROOT/tests/client.bash" "$client:/opt/client.bash"
    run docker cp "$FIXTURE" "$client:/opt/expected.txt"
}

function publish {
    local server=$1
    run docker cp "$FIXTURE" "$server:/srv/tftp/$PUBLISHED"
    run docker exec "$server" chmod 0644 "/srv/tftp/$PUBLISHED"
}

function record_helper {
    local server=$1
    printf '[INFO] helpers known to firewalld: %s\n' "$(docker exec "$server" firewall-cmd --permanent --get-helpers | tr '\n' ' ')"
    printf '[INFO] service atftpd: %s\n' "$(docker exec "$server" firewall-cmd --permanent --info-service=atftpd | tr '\n' ' ')"
    printf '[INFO] nf_conntrack_tftp module loaded: %s\n' \
        "$(grep -c '^nf_conntrack_tftp ' /proc/modules || true)"
    printf '[INFO] firewalld helper messages: %s\n' \
        "$(docker exec "$server" journalctl -u firewalld --no-pager | grep -ci helper || true)"
}

function main {
    local s1=atftp-role-srv-default s2=atftp-role-srv-custom ca=atftp-role-cli-listed cb=atftp-role-cli-unlisted
    local extra a1 b1 a2 b2 rule
    plan_checks \
        'listed client downloads' \
        'unlisted client is refused' \
        'non-default port' \
        'both networks listed' \
        'unnamed removal' \
        'removed network is refused'
    require 'docker is available' command -v docker
    require 'ansible-playbook is available' command -v ansible-playbook
    WORKSPACE=$(mktemp -d "$TEST_ROOT/work/tmp/atftp-role-net.XXXXXX")
    printf '[INFO] platform %s\n' "$PLATFORM"
    run docker build --quiet "${ROLE_BUILD_ARGS[@]}" --tag "$ROLE_IMAGE" "$TEST_ROOT/tests/role"
    NETWORKS+=("$NET_LISTED" "$NET_UNLISTED")
    run docker network create --subnet "$SUBNET_LISTED" "$NET_LISTED"
    run docker network create --subnet "$SUBNET_UNLISTED" "$NET_UNLISTED"
    extra='{"TFTPD_CLIENT_NETWORKS":["'"$SUBNET_LISTED"'"],"TFTPD_FIREWALL_ZONE":"public"'

    start_server "$s1"
    play "$s1" "$extra}"
    require 'default-port role run exits zero' test "$PLAY_STATUS" -eq 0
    publish "$s1"
    run docker exec "$s1" systemctl start atftpd.socket
    start_server "$s2"
    play "$s2" "$extra"',"TFTPD_PORT":'"$PORT_CUSTOM"'}'
    require 'custom-port role run exits zero' test "$PLAY_STATUS" -eq 0
    publish "$s2"
    run docker exec "$s2" systemctl start atftpd.socket

    start_client "$ca" "$NET_LISTED"
    start_client "$cb" "$NET_UNLISTED"
    provision_client "$ca" "$s1"
    provision_client "$cb" "$s1"
    a1=$(address_of "$s1" "$NET_LISTED")
    b1=$(address_of "$s1" "$NET_UNLISTED")
    a2=$(address_of "$s2" "$NET_LISTED")
    b2=$(address_of "$s2" "$NET_UNLISTED")
    require 'listed client address lies in the listed network' \
        bash -c '[[ $(docker inspect --format "{{(index .NetworkSettings.Networks \"$2\").IPAddress}}" "$1") == 192.0.2.* ]]' \
        _ "$ca" "$NET_LISTED"
    require 'unlisted client address lies in the unlisted network' \
        bash -c '[[ $(docker inspect --format "{{(index .NetworkSettings.Networks \"$2\").IPAddress}}" "$1") == 198.51.100.* ]]' \
        _ "$cb" "$NET_UNLISTED"
    printf '[INFO] client addresses: listed %s, unlisted %s\n' "$(address_of "$ca" "$NET_LISTED")" "$(address_of "$cb" "$NET_UNLISTED")"
    printf '[INFO] server addresses: default %s %s, custom %s %s\n' "$a1" "$b1" "$a2" "$b2"

    # T1: a client in a listed network downloads the published file.
    download "$ca" "$a1" 69
    require 'T1 listed client downloads the file' test "$RUN_STATUS" -eq 0
    require 'T1 downloaded file is byte-identical' grep -q 'download content matches' <<< "$RUN_OUTPUT"
    printf '[INFO] %s\n' "$RUN_OUTPUT"
    complete_check 'listed client downloads'

    # T2: a client in an unlisted network receives nothing, from the same server and file.
    download "$cb" "$b1" 69
    require 'T2 unlisted client does not receive the file' test "$RUN_STATUS" -ne 0
    require 'T2 client reports a failed transfer' grep -q 'client exited' <<< "$RUN_OUTPUT"
    # T2 control: with firewalld stopped the same client succeeds, so firewalld caused the refusal.
    run docker exec "$s1" systemctl stop firewalld
    download "$cb" "$b1" 69
    require 'T2 unlisted client downloads while firewalld is stopped' test "$RUN_STATUS" -eq 0
    require 'T2 downloaded file is byte-identical while firewalld is stopped' grep -q 'download content matches' <<< "$RUN_OUTPUT"
    run docker exec "$s1" systemctl start firewalld
    require 'T2 firewalld is active again' test "$(docker exec "$s1" systemctl is-active firewalld)" = active
    require 'T2 rules are restored' bash -c \
        'docker exec "$1" firewall-cmd --zone=public --list-rich-rules | grep -q "source address=\"$2\""' _ "$s1" "$SUBNET_LISTED"
    download "$cb" "$b1" 69
    require 'T2 unlisted client is refused again after firewalld starts' test "$RUN_STATUS" -ne 0
    complete_check 'unlisted client is refused'

    # T3: the same two results on a non-default port.
    record_helper "$s2"
    download "$ca" "$a2" "$PORT_CUSTOM"
    printf '[INFO] listed client on port %s: exit %s: %s\n' "$PORT_CUSTOM" "$RUN_STATUS" "$RUN_OUTPUT"
    require 'T3 listed client downloads the file on the custom port' test "$RUN_STATUS" -eq 0
    require 'T3 downloaded file is byte-identical' grep -q 'download content matches' <<< "$RUN_OUTPUT"
    download "$cb" "$b2" "$PORT_CUSTOM"
    require 'T3 unlisted client does not receive the file on the custom port' test "$RUN_STATUS" -ne 0
    complete_check 'non-default port'

    # T4: a network that leaves the list loses its rule, and its client is refused. The downloads
    # with both networks listed show that the refusal comes from the shorter list.
    apply_list "$s1" '["'"$SUBNET_LISTED"'","'"$SUBNET_UNLISTED"'"]'
    require 'T4 role run with both networks exits zero' test "$PLAY_STATUS" -eq 0
    download "$ca" "$a1" 69
    require 'T4 first client downloads while both networks are listed' test "$RUN_STATUS" -eq 0
    download "$cb" "$b1" 69
    require 'T4 second client downloads while both networks are listed' test "$RUN_STATUS" -eq 0
    complete_check 'both networks listed'
    # T5: a network that is missing from the list and not named as removed stops the role, and its
    # client keeps its access.
    apply_list "$s1" '["'"$SUBNET_LISTED"'"]'
    require 'T5 role run that would remove an unnamed network fails' test "$PLAY_STATUS" -ne 0
    require 'T5 message names the network' \
        grep -qF "sources that are not in TFTPD_CLIENT_NETWORKS: $SUBNET_UNLISTED. Add each" <<< "$PLAY_OUTPUT"
    download "$cb" "$b1" 69
    require 'T5 client of the unnamed network still downloads' test "$RUN_STATUS" -eq 0
    complete_check 'unnamed removal'
    apply_list "$s1" '["'"$SUBNET_LISTED"'"]' '["'"$SUBNET_UNLISTED"'"]'
    require 'T4 role run with the shorter list exits zero' test "$PLAY_STATUS" -eq 0
    download "$ca" "$a1" 69
    require 'T4 client of the remaining network still downloads' test "$RUN_STATUS" -eq 0
    download "$cb" "$b1" 69
    require 'T4 client of the removed network does not receive the file' test "$RUN_STATUS" -ne 0
    rule='rule family="ipv4" source address="'"$SUBNET_LISTED"'" service name="tftp" accept'
    require 'T4 permanent rules hold only the remaining network' \
        test "$(docker exec "$s1" firewall-cmd --permanent --zone=public --list-rich-rules)" = "$rule"
    require 'T4 running rules hold only the remaining network' \
        test "$(docker exec "$s1" firewall-cmd --zone=public --list-rich-rules)" = "$rule"
    complete_check 'removed network is refused'
    require 'every planned check is completed' all_checks_completed
}

trap cleanup EXIT
main
