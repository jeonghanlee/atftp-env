#!/bin/bash -p

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV
# shellcheck source=tests/lib.bash
source "${BASH_SOURCE[0]%/*}/lib.bash"

readonly SERVICE=atftpd.service SOCKET=atftpd.socket
readonly UNIT_PATH=/etc/systemd/system
readonly READY_TIMEOUT=30
readonly SITE_SETTINGS=configure/CONFIG_SITE.local
declare DOWNLOAD='' OVERWRITE='' UPLOAD='' PUBLICATION_READY=0
declare UPLOAD_DIR='' STORED='' ESCAPE='' SITE_CHANGED=0 UPLOAD_DIR_CREATED=0 DEVICE_DIR=''

# Returns the site settings file to its content before the test.
function restore_site_settings {
    if [[ -f $WORKSPACE/site-settings ]]; then
        cp -p -- "$WORKSPACE/site-settings" "$SITE_SETTINGS"
    else
        rm -f -- "$SITE_SETTINGS"
    fi
}

function cleanup {
    local status=$?
    systemctl stop "$SOCKET" "$SERVICE" >/dev/null 2>&1 || status=1
    if (( SITE_CHANGED )); then
        restore_site_settings
        timeout "$COMMAND_TIMEOUT" make install >/dev/null 2>&1 || status=1
    fi
    if (( PUBLICATION_READY )); then rm -f -- "$DOWNLOAD" "$OVERWRITE" "$UPLOAD"; fi
    if [[ -n $STORED ]]; then rm -f -- "$STORED" "$ESCAPE"; fi
    if (( UPLOAD_DIR_CREATED )) && [[ -d $UPLOAD_DIR ]]; then rmdir -- "$UPLOAD_DIR" || status=1; fi
    if [[ -n $DEVICE_DIR && -d $DEVICE_DIR ]]; then
        rm -f -- "$DEVICE_DIR/boot" "$DEVICE_DIR/new" "$DEVICE_DIR/upload/stored"
        if [[ -d $DEVICE_DIR/upload ]]; then rmdir -- "$DEVICE_DIR/upload" || status=1; fi
        rmdir -- "$DEVICE_DIR" || status=1
    fi
    if (( TEST_FAILED != 0 )); then status=1; fi
    finish "$status"
    if (( status == 0 )); then
        printf '%s\n' 'PASS: real systemd socket activation, download-only default, and upload setting'
    fi
    exit "$status"
}

function main {
    local deadline state executable client user group data endpoint address port prefix pid uid gid entry value stored_name
    local -a fields=()
    require 'test runs on the isolated systemd host as root' test "$EUID" -eq 0
    WORKSPACE=$(mktemp -d /tmp/atftp-service.XXXXXX)
    trap cleanup EXIT
    deadline=$((SECONDS + READY_TIMEOUT))
    while :; do
        capture systemctl is-system-running
        state=$RUN_OUTPUT
        [[ $state == running || $state == degraded ]] && break
        (( SECONDS < deadline )) || break
        sleep 0.2
    done
    require 'systemd becomes ready before the deadline' grep -qxE 'running|degraded' <<< "$state"
    run systemctl show "$SERVICE" --property=User --value
    user=$RUN_OUTPUT
    run systemctl show "$SERVICE" --property=Group --value
    group=$RUN_OUTPUT
    run systemctl show "$SERVICE" --property=ReadOnlyPaths --value
    data=$RUN_OUTPUT
    executable=$(awk -F= '$1 == "ExecStart" {split($2, words, " "); print words[1]}' "$UNIT_PATH/$SERVICE")
    client=${executable%/sbin/*}/bin/atftp
    run systemctl show "$SOCKET" --property=Listen --value
    endpoint=${RUN_OUTPUT% (Datagram)}
    address=${endpoint%:*} port=${endpoint##*:}
    [[ $address != 0.0.0.0 ]] || address=127.0.0.1
    uid=$(id -u "$user")
    entry=$(getent group "$group")
    IFS=: read -r value value gid value <<< "$entry"
    require 'service user is unprivileged' test "$uid" -ne 0
    require 'service group is unprivileged' test "$gid" -ne 0
    run systemctl show "$SERVICE" --property=ProtectSystem --value
    require 'service filesystem is read-only' test "$RUN_OUTPUT" = strict
    require 'server executable is root-owned' test "$(stat -L -c '%u' "$executable")" -eq 0
    run "$client" --version
    require 'installed client version is 0.8.1' test "$RUN_OUTPUT" = 'atftp-0.8.1 (client)'
    run "$executable" --version
    require 'installed server version is 0.8.1' test "$RUN_OUTPUT" = 'atftp-0.8.1 (server)'
    prefix=${WORKSPACE##*/}
    DOWNLOAD=$data/$prefix-download OVERWRITE=$data/$prefix-overwrite UPLOAD=$data/$prefix-upload
    require 'test publication paths are unused' test ! -e "$DOWNLOAD"
    require 'overwrite probe path is unused' test ! -e "$OVERWRITE"
    require 'upload probe path is unused' test ! -e "$UPLOAD"
    PUBLICATION_READY=1
    install -m 644 "$FIXTURE" "$DOWNLOAD"
    install -m 666 "$FIXTURE" "$OVERWRITE"
    run systemctl stop "$SOCKET" "$SERVICE"
    run systemctl start "$SOCKET"
    run systemctl is-active "$SOCKET"
    require 'socket is active before the first request' test "$RUN_OUTPUT" = active
    capture systemctl is-active "$SERVICE"
    require 'service waits for socket activation' test "$RUN_OUTPUT" = inactive
    run "$client" --tftp-timeout 2 --get --remote-file "${DOWNLOAD##*/}" \
        --local-file "$WORKSPACE/received" "$address" "$port"
    require 'download matches the shipped fixture' cmp -s "$FIXTURE" "$WORKSPACE/received"
    run ./tests/client.bash --host "$address" --port "$port" --remote "${DOWNLOAD##*/}" \
        --expected "$FIXTURE" --client "$client"
    require 'operator client check verifies the published download' \
        test "${RUN_OUTPUT#*'[PASS] download content matches'}" != "$RUN_OUTPUT"
    run systemctl show "$SERVICE" --property=MainPID --value
    pid=$RUN_OUTPUT
    while read -r -a fields; do
        case "${fields[0]}" in
            Uid:) entry=$uid ;; Gid:) entry=$gid ;; *) continue ;;
        esac
        require 'process identity exposes all four IDs' test "${#fields[@]}" -eq 5
        for value in "${fields[@]:1}"; do
            require 'running server uses the configured identity' test "$value" = "$entry"
        done
    done < "/proc/$pid/status"
    rejected 'upload of a new file is rejected' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${UPLOAD##*/}" --local-file "$FIXTURE" "$address" "$port"
    require 'rejected upload creates no file' test ! -e "$UPLOAD"
    printf '%s\n' 'Upload must not replace server content.' > "$WORKSPACE/changed"
    rejected 'upload cannot overwrite a world-writable file' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${OVERWRITE##*/}" \
        --local-file "$WORKSPACE/changed" "$address" "$port"
    require 'rejected overwrite preserves the approved bytes' cmp -s "$FIXTURE" "$OVERWRITE"
    run systemctl stop "$SOCKET" "$SERVICE"
    capture systemctl is-active "$SOCKET"
    require 'stop deactivates the socket' test "$RUN_OUTPUT" = inactive
    capture systemctl is-active "$SERVICE"
    require 'stop deactivates the service' test "$RUN_OUTPUT" = inactive
    run systemctl start "$SOCKET"
    run "$client" --tftp-timeout 2 --get --remote-file "${DOWNLOAD##*/}" \
        --local-file "$WORKSPACE/received" "$address" "$port"
    require 'download works after restarting the socket' cmp -s "$FIXTURE" "$WORKSPACE/received"

    # Uploads on: the installation changes through the site settings and the Make rules alone.
    run make print-TFTPD_UPLOAD_PATH
    UPLOAD_DIR=$RUN_OUTPUT
    require 'upload directory lies directly below the published root' test "${UPLOAD_DIR%/*}" = "$data"
    [[ -e $UPLOAD_DIR ]] || UPLOAD_DIR_CREATED=1
    ESCAPE=$data/$prefix-escape STORED=$UPLOAD_DIR/$prefix-stored
    require 'stored-file probe path is unused' test ! -e "$STORED"
    require 'escape probe path is unused' test ! -e "$ESCAPE"
    stored_name=${UPLOAD_DIR##*/}/${STORED##*/}
    run systemctl stop "$SOCKET" "$SERVICE"
    if [[ -e $SITE_SETTINGS ]]; then cp -p -- "$SITE_SETTINGS" "$WORKSPACE/site-settings"; fi
    SITE_CHANGED=1
    printf 'TFTPD_UPLOAD=1\n' >> "$SITE_SETTINGS"
    run make install
    require 'installed unit permits writes to the upload directory alone' \
        test "$(awk -F= '$1 == "ReadWritePaths" {print $2}' "$UNIT_PATH/$SERVICE")" = "$UPLOAD_DIR"
    require 'upload directory belongs to the service account with mode 755' \
        test "$(stat -c '%U:%G %a' "$UPLOAD_DIR")" = "$user:$group 755"
    run systemctl start "$SOCKET"
    run "$client" --tftp-timeout 2 --put --remote-file "$stored_name" --local-file "$FIXTURE" "$address" "$port"
    require 'upload to the upload directory is stored whole' cmp -s "$FIXTURE" "$STORED"
    require 'stored file belongs to the service account without group or other write' \
        test "$(stat -c '%U:%G %a' "$STORED")" = "$user:$group 644"
    run "$client" --tftp-timeout 2 --put --remote-file "$stored_name" \
        --local-file "$WORKSPACE/changed" "$address" "$port"
    require 'second upload replaces the stored file' cmp -s "$WORKSPACE/changed" "$STORED"
    run "$client" --tftp-timeout 2 --get --remote-file "$stored_name" \
        --local-file "$WORKSPACE/returned" "$address" "$port"
    require 'download returns the bytes sent last' cmp -s "$WORKSPACE/changed" "$WORKSPACE/returned"
    run make service.check
    require 'service check inspects the running server with uploads on' \
        test "${RUN_OUTPUT#*'PASS: running server UID/GID'}" != "$RUN_OUTPUT"
    require 'service check accepts the upload directory as the only writable path' \
        test "${RUN_OUTPUT#*"write policy limited to $UPLOAD_DIR"}" != "$RUN_OUTPUT"
    rejected 'upload over a published file is rejected with uploads on' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${DOWNLOAD##*/}" \
        --local-file "$WORKSPACE/changed" "$address" "$port"
    require 'published file keeps the approved bytes with uploads on' cmp -s "$FIXTURE" "$DOWNLOAD"
    rejected 'upload over a world-writable published file is rejected with uploads on' \
        'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${OVERWRITE##*/}" \
        --local-file "$WORKSPACE/changed" "$address" "$port"
    require 'world-writable published file keeps the approved bytes with uploads on' cmp -s "$FIXTURE" "$OVERWRITE"
    rejected 'upload of a new name outside the upload directory is rejected' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${UPLOAD##*/}" --local-file "$FIXTURE" "$address" "$port"
    require 'rejected upload outside the upload directory creates no file' test ! -e "$UPLOAD"
    rejected 'upload that leaves the upload directory through /../ is rejected' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${UPLOAD_DIR##*/}/../${ESCAPE##*/}" \
        --local-file "$FIXTURE" "$address" "$port"
    require 'rejected upload through /../ creates no file' test ! -e "$ESCAPE"

    # Uploads on with the upload directory inside a device directory that does not exist yet.
    require 'device directory probe path is unused' test ! -e "$data/${prefix//./-}-device"
    DEVICE_DIR=$data/${prefix//./-}-device
    run systemctl stop "$SOCKET" "$SERVICE"
    printf 'TFTPD_UPLOAD_DIR=%s/upload\n' "${DEVICE_DIR##*/}" >> "$SITE_SETTINGS"
    run make install
    require 'installed unit permits writes to the inner upload directory alone' \
        test "$(awk -F= '$1 == "ReadWritePaths" {print $2}' "$UNIT_PATH/$SERVICE")" = "$DEVICE_DIR/upload"
    require 'created device directory is root:root 755' test "$(stat -c '%U:%G %a' "$DEVICE_DIR")" = 'root:root 755'
    require 'inner upload directory belongs to the service account with mode 755' \
        test "$(stat -c '%U:%G %a' "$DEVICE_DIR/upload")" = "$user:$group 755"
    install -m 666 "$FIXTURE" "$DEVICE_DIR/boot"
    # The starts of this test come faster than the start limit of systemd, so the counter is cleared.
    run systemctl reset-failed "$SOCKET" "$SERVICE"
    run systemctl start "$SOCKET"
    run "$client" --tftp-timeout 2 --put --remote-file "${DEVICE_DIR##*/}/upload/stored" \
        --local-file "$WORKSPACE/changed" "$address" "$port"
    require 'upload to the inner upload directory is stored whole' cmp -s "$WORKSPACE/changed" "$DEVICE_DIR/upload/stored"
    rejected 'upload over a boot file of the device directory is rejected' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${DEVICE_DIR##*/}/boot" \
        --local-file "$WORKSPACE/changed" "$address" "$port"
    require 'boot file of the device directory keeps the approved bytes' cmp -s "$FIXTURE" "$DEVICE_DIR/boot"
    rejected 'upload of a new name to the device directory is rejected' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "${DEVICE_DIR##*/}/new" \
        --local-file "$FIXTURE" "$address" "$port"
    require 'rejected upload to the device directory creates no file' test ! -e "$DEVICE_DIR/new"
    rejected 'upload to the earlier upload directory is rejected after the change' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "$stored_name" --local-file "$FIXTURE" "$address" "$port"
    run make service.check
    require 'service check accepts the inner upload directory as the only writable path' \
        test "${RUN_OUTPUT#*"write policy limited to $DEVICE_DIR/upload"}" != "$RUN_OUTPUT"
    require 'service check inspects the running server with the inner upload directory' \
        test "${RUN_OUTPUT#*'PASS: running server UID/GID'}" != "$RUN_OUTPUT"

    # Uploads off again: the retained upload directory and its file stay unwritable.
    run systemctl stop "$SOCKET" "$SERVICE"
    restore_site_settings
    run make install
    SITE_CHANGED=0
    require 'default installation carries no ReadWritePaths' \
        test -z "$(awk -F= '$1 == "ReadWritePaths" {print $2}' "$UNIT_PATH/$SERVICE")"
    run systemctl start "$SOCKET"
    rejected 'upload to the retained upload directory is rejected with uploads off' 'error received from server' \
        "$client" --tftp-timeout 2 --put --remote-file "$stored_name" --local-file "$FIXTURE" "$address" "$port"
    require 'stored file is unchanged with uploads off' cmp -s "$WORKSPACE/changed" "$STORED"
}

main "$@"
