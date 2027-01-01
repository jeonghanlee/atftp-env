# TFTP verification procedures

Select checks for installed configuration, real service behavior, and client-network acceptance. Follow the [operator workflow](index.md) for the complete installation and operating order.

## Test classification and scope

| Check | Target | Execution context | Changes |
| --- | --- | --- | --- |
| `make service.check` | Installed options, identities, symlink target ownership and modes, unit policy, effective command and socket service, running executable, arguments, UID/GID and mounts, boot enablement | Installed server with sudo access | None |
| `tests/service.bash` | Socket activation, actual UID/GID, downloads, upload rejection, and stop/start; with `TFTPD_UPLOAD=1`, storage and replacement in the upload directory, rejection outside it, and `make service.check`; the same with the upload directory inside a device directory, whose boot files stay unwritable; rejection again after the return to the default | Dedicated systemd test server or disposable CI container, as root | Stops both units; publishes and removes uniquely named test files; sets `TFTPD_UPLOAD=1`, and then also `TFTPD_UPLOAD_DIR`, in `configure/CONFIG_SITE.local`, restores that file, and runs `make install` each time; creates and removes a device directory; removes an upload directory that it created; leaves both units stopped |
| `tests/installation.bash` | Help discovery, data-root and command drift, socket endpoint and service overrides, retained socket consumers, executable symlinks and replacement, pending reloads, writable exceptions, retained root processes, mount state, and safe removal failure | Dedicated default-path systemd test host, as root | Changes configuration, programs and unit policy, tests uninstall, reinstalls, and leaves both units stopped |
| `tests/client.bash` | Exact bytes from a published file through the installed client | Server or actual network client, ordinary user | Temporary client download; the request can activate an idle server |
| `bash tests/network.bash` | Peer downloads, PUT rejection, idle activation, stop/start/restart, and container restart | Docker host with privileged-container support | Builds two images; creates and removes two containers and one network; retains images and logs |
| `bash tests/ioc.bash` | The monitoring IOC against the service: every result, the alarms, the stale state, stop, kill, and restart of the IOC, another IOC on the same host, refused writes, refused settings, and missing files | Docker host with privileged-container support and Ansible | Builds one image and downloads one; creates and removes two containers and one network; retains images |
| `bash tests/role.bash` | The Ansible role: installation, settings and refused settings, the firewall rules, the second run, the dry run, the version check, and the upload directory | Docker host with privileged-container support and Ansible | Builds one image; creates and removes five containers, on Debian 13 six; retains the image |
| `bash tests/role-network.bash` | The firewall rules of the role with real clients: downloads from a listed network, refusal of an unlisted and of a removed network, and the stop before an unnamed removal | Docker host with privileged-container support and Ansible | Builds one image; creates and removes four containers and two networks; retains the image |
| `tests/mutations.bash` | That `role.bash`, `role-network.bash`, `ioc.bash`, and `uboot-board.bash` can fail: each of 13 changes to a copy of the code fails at its expected check | The same host as those four scripts, with Perl | Runs the four scripts and then each change; keeps the copies and logs in `work/tmp/atftp-mutations.<series_id>` |
| `tests/host.bash` | The Ansible role under SELinux and firewalld with real clients, across a reboot | Two or three dedicated Rocky Linux 8.10 virtual machines, over SSH | Installs the service, replaces the firewall rules of the service in the zone, and reboots the server |
| `tests/uboot-build.bash` | Build of the U-Boot image that `uboot.bash` starts | Docker host | Downloads the U-Boot source and writes the image to the given directory |
| `tests/uboot.bash` | Download by U-Boot, and its refusal when unlisted | Host with QEMU, and a dedicated Rocky Linux 8.10 virtual machine, over SSH | Installs the service and changes the firewall rules on the virtual machine |
| `bash tests/uboot-board.bash` | Network boot of virtual Zynq boards with U-Boot under QEMU: the received bytes, the upload, an update of the flash, and the boot from flash without the service | Docker host with `/dev/net/tun`, privileged-container support, Git, and Ansible | Fetches the U-Boot source once into `work/tmp/uboot-upstream`; builds two images and U-Boot; creates and removes two containers and one network; retains the images |
| `tests/loadgen.bash` | Time and content of many concurrent boot downloads, by the [capacity plan](CAPACITY_PLAN.md) | Dedicated server and client hosts | Loads the network and the server; writes one record per client; with uploads, writes files on the server |

The lifecycle suite executes the installed programs and real systemd units. It uses the shipped fixture in `tests/fixtures/download.txt`. It must not run against an operational service: it interrupts transfers and publishes a world-writable overwrite probe.

The client check sends only a download request and does not change server files. With an active systemd socket, the request can activate an idle server. Checks and tests use Bash 4.4 or later, coreutils, gawk, and diffutils. Client download checks also require an installed atftp client. The isolated suites use `lib.bash` for assertions and bounded execution; they run the installed Make targets, systemd units, and TFTP programs directly.

## When to run each check

Continuous integration (CI) runs `tests/service.bash` and `tests/installation.bash` on both Rocky Linux releases for each pull request and for each push to `master`, except a push that changes only Markdown files in the repository root. The table names the changes that call for each check. The role is verified on Rocky Linux 8.10 and 10.3 and on Debian 13, from source and from the distribution package, so run `role.bash`, `role-network.bash`, and `uboot-board.bash` once for each of the four platforms, as [Select the server platform](#select-the-server-platform) shows. Run by hand every check that CI does not run:

| Check | Run after |
| --- | --- |
| `make service.check` | Every installation, update, or change of a setting on a server |
| `tests/service.bash` | A change of the units, the options, the upload setting, or the pinned atftp version |
| `tests/installation.bash` | A change in `configure/` or `site-template/` |
| `tests/client.bash` | Every publication of a file and every change of the client network or the firewall |
| `tests/network.bash` | A change of the units, the options, or the pinned atftp version |
| `tests/ioc.bash` | A change in `ioc/`, or of the pinned atftp version |
| `tests/role.bash` | A change in `ansible/`, or of a Make rule or setting that the role uses |
| `tests/role-network.bash` | A change of the firewall tasks, the preflight tasks, or the variables of the role |
| `tests/mutations.bash` | A change of `role.bash`, `role-network.bash`, `ioc.bash`, `uboot-board.bash`, or `lib.bash` in `tests/`, not a change of the code under test |
| `tests/host.bash` | A change of the role or the units, before it reaches a production host |
| `tests/uboot-build.bash` | A change of the U-Boot release or its configuration in `tests/uboot-build/` |
| `tests/uboot.bash` | A new U-Boot image, or a change of the pinned atftp version |
| `tests/uboot-board.bash` | A change of the upload setting, of the pinned atftp version, or of the test board in `tests/uboot-board/` |
| `tests/loadgen.bash` | A change of the thread limit, the timeouts, the server hardware, or the number of devices |

The role installs the published repository and not the working tree, so `role.bash`, `role-network.bash`, `ioc.bash`, and `uboot-board.bash` test a changed unit or Make rule only after it is pushed. Each of the four scripts uses fixed container and network names, so do not run a script twice at the same time or beside `mutations.bash`.

A row of `tests/mutations.bash` replaces text of the code under test. When that text changes, the script stops and names the row; correct the row, and derive its expected check again.

## Select the server platform

`tests/role.bash`, `tests/role-network.bash`, and `tests/uboot-board.bash` run the server on Rocky Linux 8.10. Set `ATFTP_PLATFORM` to `rocky-10.3` for Rocky Linux 10.3, to `debian-13` for Debian 13 installing from source, or to `debian-13-package` for Debian 13 installing the distribution package:

```bash
ATFTP_PLATFORM=rocky-10.3 bash tests/role.bash
```

The value `rocky-8.10` selects the default. `tests/mutations.bash` passes the variable to the scripts that it runs. `tests/ioc.bash` always runs the server on Rocky Linux 8.10, also inside the mutation series. Every test script that loads `tests/lib.bash` stops on any other non-empty value of `ATFTP_PLATFORM`.

## Run verification in order

1. Complete the [installation procedure](INSTALL.md). Run server-side commands from the retained repository root.
2. Run `make service.check`; stop on any failed check.
3. On a dedicated systemd test host, run the lifecycle suite:

   ```bash
   sudo ./tests/service.bash
   ```

   Require exit status zero and the final `PASS` line. Both units remain stopped after the suite.

4. On the same dedicated host, run the installation regressions:

   ```bash
   sudo ./tests/installation.bash
   ```

   Require exit status zero and the final `PASS` line. This suite requires the default account, unit names, and paths; never run it on an operational service. It resets systemd failure and start-limit counters between independent activation cases.

5. On the intended deployment host, complete [host acceptance](ACCEPTANCE.md), including the real client network. Isolated test results cannot replace deployment acceptance.

## Check a published download

On the client, use Bash 4.4 or later, coreutils, diffutils, and an installed atftp client. From the client's test checkout root, use an independently approved copy of the published file:

```bash
./tests/client.bash --host <server_ip> --remote <published_file> --expected <approved_file>
```

Replace `<server_ip>` with the server address, `<published_file>` with its relative TFTP path, and `<approved_file>` with the local approved copy. The default client is `/opt/atftp/bin/atftp` and the default UDP port is 69. Use `--client` for another installed client path and `--port` for a non-default port.

Require exit status zero and `[PASS] download content matches`. A failed client command, timeout, missing output, or content mismatch exits nonzero. The check prints the byte count and SHA-256 digest of the matching content.

## Run peer network verification

This procedure exercises both supported servers through real TFTP transfers between separate containers.

Prerequisites: Bash, coreutils, a running Docker daemon accessible to your account, privileged-container support, and network access for image and source downloads.

From the repository root, execute the peer verification:

```bash
bash tests/network.bash
```

The script builds the current checkout with `.github/ci/Dockerfile` for Rocky 8.10 and 10.3. It uses a dedicated Docker network and tests both transfer directions with the shipped fixture.

The checks cover exact downloaded bytes, rejected new-file and overwrite PUT requests, unchanged server files, idle exit and socket reactivation, stopped-server failure, start/restart recovery, and socket activation after container restart.

Verification requires exit status zero and the final output:

```text
PASS: two-container TFTP network lifecycle
```

The script prints its evidence directory, `/tmp/atftp-network.<run_id>`. It retains `commands.log`, container logs named by container ID, and `cleanup.log` on success or failure. Cleanup removes the containers and network created by that run. Images `atftp-peer:8.10` and `atftp-peer:10.3` remain; subsequent runs rebuild these tags.

Container restart checks do not establish OS reboot behavior. This procedure does not exercise production firewall rules, SELinux policy, physical devices, or concurrent-load capacity.

## Boot virtual boards with U-Boot

This procedure checks the service with a boot loader as a client. QEMU emulates a Zynq-7000 board with its network interface and flash, and U-Boot on it boots by DHCP and TFTP from the service as the Ansible role installs it, with the upload directory `device1/upload`. The boot script, the flash layout, and the published files belong to the test and describe no real device.

Prerequisites: a Docker host with `/dev/net/tun` and privileged-container support, Git, Ansible with the `community.docker` collection, and network access for image and source downloads.

1. From the repository root, boot 8 virtual boards:

   ```bash
   bash tests/uboot-board.bash
   ```

   The script fetches the public U-Boot source at a fixed commit and builds it with `tests/uboot-board/fragment.config`. To use a checkout that holds that commit, add `--uboot-source <uboot_directory>`.

   Verification requires exit status zero and the final output:

   ```text
   PASS: U-Boot test boards under QEMU against the service on a rocky-8.10 container
   ```

The first stage loader of a real board is not emulated; U-Boot starts from its file and not from the flash. The test does not stand in for the boot of a real device from the server.

## Results and verification limits

Retain OS version, source tag, site settings, endpoint, client location, output, and exit status for acceptance. Every mandatory check must pass; a missing prerequisite or an unexecuted check cannot count as success.

CI runs real systemd in disposable Rocky 8.10 and 10.3 containers. Those results cover installed state and local lifecycle behavior. They do not verify a deployment host's firewall, SELinux policy, OS reboot, external client network, or device firmware-loading behavior.

The isolated suites print assertion totals and retain their temporary workspace on failure. Set `KEEP_WORKSPACE=1` to retain it after success. `role.bash`, `role-network.bash`, `ioc.bash`, and `uboot-board.bash` also print the planned checks: after an early stop, each `[NOT COMPLETED]` line names a check that the run interrupted or did not reach. The client check removes its temporary download on exit.
