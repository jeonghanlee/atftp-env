# Shared assertions and command execution for isolated systemd tests.

set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV

TEST_ROOT=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd -P)
readonly TEST_ROOT
# The sourced test scripts use this fixture path.
# shellcheck disable=SC2034
readonly FIXTURE="$TEST_ROOT/tests/fixtures/download.txt"
readonly COMMAND_TIMEOUT=60
declare TEST_TOTAL=0 TEST_PASSED=0 TEST_FAILED=0 RUN_STATUS=0 RUN_OUTPUT='' WORKSPACE=''
declare -a PLANNED_CHECKS=()
declare -A COMPLETED_CHECKS=()
cd -- "$TEST_ROOT"

# The platform of the server containers of the role tests, chosen by ATFTP_PLATFORM.
readonly PLATFORM=${ATFTP_PLATFORM:-rocky-8.10}
case $PLATFORM in
    rocky-8.10) ROLE_BUILD_ARGS=(--build-arg ROCKY_VERSION=8.10 --build-arg PYTHON=python3.9) ;;
    rocky-10.3) ROLE_BUILD_ARGS=(--build-arg ROCKY_VERSION=10.3 --build-arg PYTHON=python3) ;;
    debian-13 | debian-13-package) ROLE_BUILD_ARGS=(--file "$TEST_ROOT/tests/role/Dockerfile.debian") ;;
    *) printf '[ABORT] Unknown ATFTP_PLATFORM %s; use rocky-8.10, rocky-10.3, debian-13, or debian-13-package\n' "$PLATFORM" >&2; exit 1 ;;
esac
# The package platform installs the distribution package instead of building the source, on
# the image of the source platform of the same release.
INSTALL_METHOD=source
if [[ $PLATFORM == *-package ]]; then INSTALL_METHOD=package; fi
release=${PLATFORM#*-}
# The sourced test scripts use this image, these arguments, and these role variables.
# shellcheck disable=SC2034
readonly INSTALL_METHOD ROLE_IMAGE="atftp-role-base:${release%-package}"
# shellcheck disable=SC2034
readonly ROLE_VARS="{\"atftp_install_method\":\"$INSTALL_METHOD\"}"
unset release
# shellcheck disable=SC2034
readonly -a ROLE_BUILD_ARGS

function require {
    local message=$1
    shift
    TEST_TOTAL=$((TEST_TOTAL + 1))
    if "$@"; then
        TEST_PASSED=$((TEST_PASSED + 1))
        printf '[PASS] %s\n' "$message"
    else
        TEST_FAILED=$((TEST_FAILED + 1))
        printf '[FAIL] %s\n' "$message" >&2
        exit 1
    fi
}

# Names the checks that a script plans, one per scenario, before the first one runs. A run that stops
# early then names those that it did not complete.
function plan_checks {
    PLANNED_CHECKS=("$@")
}

# Marks a planned check as completed, after its last assertion.
function complete_check {
    local name
    for name in "${PLANNED_CHECKS[@]}"; do
        if [[ $name == "$1" ]]; then
            COMPLETED_CHECKS[$name]=1
            return 0
        fi
    done
    printf '[ABORT] Check is not planned: %s\n' "$1" >&2
    exit 1
}

function all_checks_completed {
    (( ${#COMPLETED_CHECKS[@]} == ${#PLANNED_CHECKS[@]} ))
}

function capture {
    RUN_STATUS=0
    RUN_OUTPUT=$(timeout "$COMMAND_TIMEOUT" "$@" 2>&1) || RUN_STATUS=$?
    if [[ -n $WORKSPACE ]]; then
        {
            printf 'Command:'
            printf ' %q' "$@"
            printf '\n%s\nExit: %s\n' "$RUN_OUTPUT" "$RUN_STATUS"
        } >> "$WORKSPACE/commands.log"
    fi
}

function run {
    capture "$@"
    if (( RUN_STATUS != 0 )); then
        printf '%s\n' "$RUN_OUTPUT" >&2
        printf '[ABORT] Command exited %s:' "$RUN_STATUS" >&2
        printf ' %q' "$@" >&2
        printf '\n' >&2
        exit 1
    fi
}

function rejected {
    local message=$1 marker=$2
    shift 2
    capture "$@"
    if (( RUN_STATUS == 0 )) || [[ $RUN_OUTPUT != *"$marker"* ]]; then
        printf '%s\n' "$RUN_OUTPUT" >&2
    fi
    require "$message" test "$RUN_STATUS" -ne 0
    require "$message reports the failed condition" test "${RUN_OUTPUT#*"$marker"}" != "$RUN_OUTPUT"
}

function reset_units {
    run systemctl reset-failed atftpd.service atftpd.socket
}

function finish {
    local status=$1 name
    printf 'Tests: %s total, %s passed, %s failed\n' "$TEST_TOTAL" "$TEST_PASSED" "$TEST_FAILED"
    if (( ${#PLANNED_CHECKS[@]} != 0 )); then
        printf 'Planned checks: %s total, %s completed\n' "${#PLANNED_CHECKS[@]}" "${#COMPLETED_CHECKS[@]}"
        for name in "${PLANNED_CHECKS[@]}"; do
            if [[ -z ${COMPLETED_CHECKS[$name]:-} ]]; then printf '[NOT COMPLETED] %s\n' "$name"; fi
        done
    fi
    if (( status != 0 || TEST_FAILED != 0 )); then
        printf '[ABORT] Test execution is incomplete; workspace retained: %s\n' "$WORKSPACE" >&2
    elif [[ ${KEEP_WORKSPACE:-0} == 1 ]]; then
        printf 'Workspace retained: %s\n' "$WORKSPACE"
    elif [[ -n $WORKSPACE ]]; then
        rm -rf -- "$WORKSPACE"
    fi
}
