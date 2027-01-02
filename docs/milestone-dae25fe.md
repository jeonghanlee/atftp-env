# TFTP work register

Release line: master
Milestone index: dae25fe
Canonical path: `docs/milestone-dae25fe.md`
Canonical branch or ref: master
Git upstream: origin/master
Remote tracker: none

Next session entry point: `docs/milestone-dae25fe.md`, no assigned work is Ready: M6 waits for G1 and M15 waits for its condition. M19, the monitoring IOC in `ioc/`, and M23, its correction for a host that runs other IOCs, are Complete. The start on a production IOC host is on hold by decision of the owner on 2026-12-29 (2026-12-28 PST). M24, the network boot of virtual boards with U-Boot in `tests/uboot-board.bash`, is Complete. M25, the support of Debian 13 and Rocky Linux 10.3, is In progress: steps 1 to 4 of its Implementation Plan are done and T1 to T4 passed, and the pages of step 5 are updated. The next action is one run of the whole mutation series. `tests/ioc.bash`, which stopped at a failed check in step 1, is corrected and passes; the Closure Evidence of M25 records it. When the monitoring IOC is taken up again, it starts from a checkout at ad526c2 or later, by the steps of `docs/IOC_OPERATION.md`, which needs the host, the PV prefix, and the order of the owner; it also needs the address of that host in the client list and a probe file on the server. M22, the repeatable mutation series in `tests/mutations.bash`, is Complete. M17 is Deferred. M4 (EPICS IOC monitoring design) is Complete. M20 (role removal of firewall rules for sources not in the list) is Complete; M21 (role stop before removals, dry run, and version check) is Complete. The production host gets both at the next role run, which has to use a role checkout at 254a628 or later and first an update of the checkout on the host. The use of the role beside the roles of `ansible-provision` (D50) belongs to the session of that repository and is not started: it waits for decisions of the owner there, on how the role is fetched, on the use of modules, and on where it runs. M13 (load test execution) and M18 (load test with uploads on) are Complete; what their runs left on the test server and the two client hosts of M13 is listed in the Closure Evidence of M13. The finished notice sent on 2026-12-22 (2026-12-21 PST) covers the server, one client host of M13, and the unlisted client machine of M16; it does not cover the second client host of M13, which still holds its load test files. The on state of the upload setting on a host with SELinux in enforcing mode is established by T2 and T3 of M18 (no AVC record). M16 (allowed sources for the production devices) is Complete: the service is installed and started on the production host with the site configuration of D45, and T1 passed. No real PSC or BLM has loaded a file from that host yet; device acceptance is M6. Three things wait for the device owners: a first boot of one PSC from that host, the answer whether the register dump is needed, and the BLM boot files, without which no BLM can boot from it, because its BLM directory is empty. M5, M9, M8, M10, M11, M12, M14, G2, and G3 are also Complete.

This document separates implemented behavior, observed verification, and proposed work. The baseline is recorded in commits bb2111a, d91195c, and b582cc5. Container results do not establish production-host acceptance or concurrent-device capacity. The commit numbers in this document name commits of the history as rewritten on 2026-12-16. The number dae25fe in the file name and in the Origin lines is a name only; the commit it named now has the number 8a9fbc2.

## Milestone

### Work

| ID | Work unit | Type | Status | Ready | Deps | Done when / Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| M1 | Download-only service baseline | Milestone | Complete | No | none | Implemented service and Bash verification; container checks passed. [Detail](#m1---download-only-service-baseline). |
| M2 | Document and prepare baseline commit | Milestone | Complete | No | M1 | Baseline documentation and commit preparation completed; three commits published on 2026-10-10. [Detail](#m2---document-and-prepare-baseline-commit). |
| M3 | Published directory policy | Milestone | Complete | No | D9, D10 | Reviewable policy defines ownership, publication, and recursive checks. [Detail](#m3---published-directory-policy). |
| M4 | EPICS IOC monitoring design | Milestone | Complete | No | none | Reviewable design defines real TFTP probes, PVs, alarms, and failure tests. [Detail](#m4---epics-ioc-monitoring-design). |
| M5 | Concurrent boot capacity plan | Milestone | Complete | No | D18, D19, D20, D21 | Approved measurement criteria and repeatable real-client load procedure. [Detail](#m5---concurrent-boot-capacity-plan). |
| G1 | Representative device information and access | External gate | Open | No | none | Device owners provide boot information and access to representative BLM and PSC devices. [Detail](#g1---representative-device-information-and-access). |
| M6 | U-Boot device acceptance | Milestone | Blocked | No | G1 | Actual downloads, boot, and recovery meet device-specific criteria. [Detail](#m6---u-boot-device-acceptance). |
| M7 | Service installation and configuration design | Milestone | Complete | No | D3, D4, D5, D6, D7, D8 | Reviewed design and verified Make installation path for a safe, predictable, reliable, easily configured service; role implementation follows in M9 and network acceptance in M8. [Detail](#m7---service-installation-and-configuration-design). |
| G2 | Verification hosts and real client | External gate | Complete | No | none | A Rocky 8.10 test host with firewalld and SELinux active, and a real TFTP client, are provided for host acceptance. [Detail](#g2---verification-hosts-and-real-client). |
| M9 | Ansible role implementation and container verification | Milestone | Complete | No | M7, D4, D5, D7, D8, D11, D12 | Role installs and configures a Rocky 8.10 container; input validation, preflight, and a second run behave as designed. [Detail](#m9---ansible-role-implementation-and-container-verification). |
| M8 | Ansible role network acceptance on containers | Milestone | Complete | No | M9, D4, D5, D7, D8, D12, D13 | A client container on a listed network downloads a published file through the firewalld rule; an unlisted network is refused. [Detail](#m8---ansible-role-network-acceptance-on-containers). |
| M10 | Ansible role host acceptance on Rocky 8.10 virtual machines | Milestone | Complete | No | M9, M8, G2, D12, D14, D16 | With SELinux enforcing and firewalld active, a listed source downloads a published file, an unlisted source is refused, and the service works after a reboot. [Detail](#m10---ansible-role-host-acceptance-on-rocky-810-virtual-machines). |
| M11 | U-Boot client emulation under QEMU | Milestone | Complete | No | M10, D15, D17 | A generic U-Boot under QEMU downloads a published file from the server by `tftpboot`, byte-identical, and is refused when unlisted. [Detail](#m11---u-boot-client-emulation-under-qemu). |
| M12 | Role settings for the thread limit, timeouts, and log verbosity | Milestone | Complete | No | M9, D22 | The role sets the thread limit, both timeouts, and the log verbosity from settings, rejects invalid values before any change, and keeps today's configuration when none is set. [Detail](#m12---role-settings-for-the-thread-limit-timeouts-and-log-verbosity). |
| M13 | Boot capacity load test execution | Milestone | Complete | No | M5, D18, D19, D20, D21 | The scenarios of `docs/CAPACITY_PLAN.md` are run and the records of every run exist, except as decided in its Closure Evidence for the option variation and the calibration runs. [Detail](#m13---boot-capacity-load-test-execution). |
| M14 | Upload on and off server setting | Milestone | Complete | No | M5, D21, D23, D24, D25, D26 | A server setting turns the upload on and off under a write restriction, off by default. [Detail](#m14---upload-on-and-off-server-setting). |
| M18 | Boot capacity load test with uploads on | Milestone | Complete | No | M14, D19, D20, D21 | The upload scenario of `docs/CAPACITY_PLAN.md` is run with uploads on, and every uploaded file is compared with the file sent. [Detail](#m18---boot-capacity-load-test-with-uploads-on). |
| M15 | Multicast boot evaluation | Milestone | Conditional | No | none | Evaluated when support in the devices and the network is established. [Detail](#m15---multicast-boot-evaluation). |
| G3 | Device addresses for the allowed sources | External gate | Complete | No | none | The controls network owner names the record that gives the addresses of the PSC and BLM boot clients. [Detail](#g3---device-addresses-for-the-allowed-sources). |
| M16 | Allowed sources for the production devices | Milestone | Complete | No | G3, D27, D28, D29, D30, D31, D32, D33, D34, D35, D36, D37, D38, D39, D40, D41, D42, D43, D44, D45 | The allowed-source setting holds the addresses of the PSC and BLM boot clients, a listed device downloads a published file, and an unlisted source is refused. [Detail](#m16---allowed-sources-for-the-production-devices). |
| M20 | Role removal of firewall rules for sources not in the list | Milestone | Complete | No | D29, D46, D47 | After a run of the role with a shorter list, the zone holds no rule of the service for the removed address, and a request from it is refused. [Detail](#m20---role-removal-of-firewall-rules-for-sources-not-in-the-list). |
| M21 | Role stop before removals, dry run, and version check | Milestone | Complete | No | M20, D48, D49, D50 | A run that would remove an unnamed source stops before any change, a dry run reports the changes and makes none, and a checkout at another commit stops the role. [Detail](#m21---role-stop-before-removals-dry-run-and-version-check). |
| M19 | EPICS IOC monitoring implementation | Milestone | Complete | No | M4, D51, D52, D53 | A monitoring IOC runs the download probe of the design against the real service and passes the 8 acceptance tests of the design on a real IOC. [Detail](#m19---epics-ioc-monitoring-implementation). |
| M22 | Repeatable mutation series and test coverage reporting | Milestone | Complete | No | D54 | The 8 mutations of the container tests run from the repository with one command, a test that stops early names the checks it did not reach, and every test has a row that says when to run it. [Detail](#m22---repeatable-mutation-series-and-test-coverage-reporting). |
| M23 | Monitoring IOC beside other IOCs and on a faulty start | Milestone | Complete | No | none | Every probe result reaches the PVs while another IOC runs on the same host and port, and a missing monitor file ends the IOC with an error. [Detail](#m23---monitoring-ioc-beside-other-iocs-and-on-a-faulty-start). |
| M24 | Network boot of virtual boards with U-Boot under QEMU | Milestone | Complete | No | D55, D56 | Virtual Zynq boards with the public U-Boot boot from the service as the role installs it, store their uploads, update a virtual flash, and start from flash without the service. [Detail](#m24---network-boot-of-virtual-boards-with-u-boot-under-qemu). |
| M25 | Debian 13 and Rocky Linux 10.3 support of the role and its tests | Milestone | In progress | No | D57, D58 | The role installs the service on Rocky Linux 8.10 and 10.3 and on Debian 13, from source or from the Debian package, and its tests and the boot test pass on each. [Detail](#m25---debian-13-and-rocky-linux-103-support-of-the-role-and-its-tests). |

### Decisions

| ID | Decision | Decision Date |
| --- | --- | --- |
| D1 | Prepare the implemented baseline and its documentation before implementing the next-stage proposals. | 2026-10-09 |
| D2 | Record concurrent-device performance as work requiring measurement, without asserting a guaranteed device count. | 2026-10-09 |
| D3 | Multicast is disabled by default and enabled by an option. | 2026-12-09 |
| D4 | The Make installation path stays as it is. An Ansible role in this repository installs and configures the host independently, using the Make rules for installation. | 2026-12-09 |
| D5 | The Ansible role does not start the socket. Boot enablement is only what `make install` performs; the role adds none. | 2026-12-09 |
| D6 | Site-specific values (device directory names, client networks, firewall zone) are set in site configuration; repository defaults are generic. | 2026-12-09 |
| D7 | The listening port defaults to 69 and can be changed with `TFTPD_PORT`; the firewalld rule follows the configured port. | 2026-12-09 |
| D8 | Setting names: `TFTPD_CLIENT_NETWORKS` (required), `TFTPD_FIREWALL_ZONE` (required), `TFTPD_DEVICE_DIRS` (default `device1 device2`), `TFTPD_MULTICAST` (default `0`; `1` enables the multicast options). | 2026-12-09 |
| D9 | Publication is done by operators with sudo privileges; there is no separate publisher account. Published directories below the published root are `root:root` `0755`, the published root stays `root:atftp` `0755`, and published files are `root:root` `0644` unless a later decision changes the modes. | 2026-12-09 |
| D10 | Published tree policy: operators publish by copy; no group or other write bit; symlinks are relative and resolve inside the published root; no name starting with a dot; no extended ACL entry; the tree is checked by read-only inspection, and migration of an existing tree reports violations without changing content. | 2026-12-09 |
| D11 | The Ansible role is tracked in this repository at `ansible/roles/atftp/`. | 2026-12-12 |
| D12 | Role verification covers Rocky 8.10 only; Rocky 10.2 is left out. | 2026-12-12 |
| D13 | Role network behavior is verified with a Rocky 8.10 server container and client containers on separate Docker networks; SELinux and Rocky kernel behavior are left to host acceptance under G2. | 2026-12-12 |
| D14 | Host acceptance runs on Rocky 8.10 virtual machines from the provisioning host. The base image has no firewalld, so firewalld is installed and enabled on the server virtual machine before the role runs; the role keeps requiring a running firewalld. | 2026-12-12 |
| D15 | The representative device client is emulated first by a generic U-Boot build under QEMU; it is rebuilt for the board and U-Boot version of the representative devices when the owner provides them. | 2026-12-12 |
| D16 | The owner decided that G2 is met by two Rocky 8.10 virtual machines on one network with SELinux Enforcing and firewalld running on the server, with the client virtual machine and this host as separate source addresses. A real client reaching the server across the firewalld zone is verified in M10, not by the gate. | 2026-12-13 |
| D17 | The first generic U-Boot build is for the x86 QEMU machine; an ARM target is left to the board build of D15. | 2026-12-13 |
| D18 | Each load point is measured with the thread limit (`MAXTHREAD`) at or above the number of clients; the default of 100 is not tested on its own. One overload test sends more clients than the set limit. | 2026-12-14 |
| D19 | A client is complete when every file of its boot sequence is fully received and the SHA-256 of each equals that of the published file; its time runs from its first read request to the end of the last file. For a PSC with uploads on, its upload is the last step: the client is complete when the server holds the uploaded file whole and its SHA-256 equals that of the file the client sent. Kernel start, root file system mounting, and application start are not measured here and belong to M6. | 2026-12-14 |
| D20 | Pass rule: zero failed clients, and every test is repeated 3 times with all 3 meeting the rule. The pass line is 60 s for the slowest client under D19. A run over 60 s fails the pass line and is analysed; a run over 300 s is beyond what is acceptable, and a different way must be found. The exact time of every client and the records that explain it are kept for every run. Whether the pass line can be met, and what shortens the time, are results of the measurement, not assumptions. | 2026-12-14 |
| D21 | The upload a PSC performs at the end of its boot is inside the capacity measurement, and its completion ends the time of that PSC (D19). A server setting that turns uploads on and off is designed as separate work; the current service is download-only. | 2026-12-14 |
| D22 | The role takes four more optional settings, named like the existing role settings with the prefix `TFTPD_`: `TFTPD_MAXTHREAD` (default `100`), `TFTPD_TIMEOUT` (default `300`), `TFTPD_RETRY_TIMEOUT` (default `5`), and `TFTPD_VERBOSE` (default `100`). They are written to `CONFIG_SITE.local` as `MAXTHREAD`, `TFTPD_TIMEOUT`, `RETRY_TIMEOUT`, and `TFTPD_VERBOSE`, and their defaults equal those of `configure/CONFIG_SITE`. This extends the names of D8. | 2026-12-14 |
| D23 | With uploads on, a write request may create or replace files only in one upload directory directly below the published root. That directory and the files in it are owned by the service account, the directory with mode `0755`; this is an exception to D9 and D10 for that directory alone, and no group or other write bit is added. Everything else in the published tree stays unwritable by the service. | 2026-12-17 |
| D24 | The upload settings are `TFTPD_UPLOAD` (0 or 1, default 0) and `TFTPD_UPLOAD_DIR` (a plain directory name, default `upload`), under the same names in the Make configuration and in the role. | 2026-12-17 |
| D25 | A PSC sends its file as `<TFTPD_UPLOAD_DIR>/<name>`. The server does not prescribe the name; the name a real PSC uses is confirmed with the device owners and does not block the upload setting. | 2026-12-17 |
| D26 | With uploads on, the following limits are recorded and not removed: every admitted client can fill the file system of the upload directory, replace the file of another client, and download any uploaded file. A separate file system for the upload directory is not required. | 2026-12-17 |
| D27 | The owner decided that PSC and BLM are the whole set of device types and zones of the boot clients of this service, and that the active rows of the network registry selected by the PSC and BLM host name rules are the record of their addresses. The confirmation of the network owner is not awaited; it is asked for again when M16 starts. | 2026-12-21 |
| D28 | The plan of M16 does not depend on the target host. The host is chosen when the role is applied; T1 runs on that host and T2 on the Rocky 8.10 virtual machines of the host acceptance. | 2026-12-21 |
| D29 | M16 does not change the role. The role only adds firewall rules and never removes one, so the checks of M16 read the rules that the zone of the target host holds, and a rule of this service for an address not in the list is removed by hand before the check. Making the role remove such rules is the work M20, whose decision D46 replaces this behavior. | 2026-12-21 |
| D30 | T2 of M16 applies a list of the production size through the shipped `tests/host.bash`, which gets an option that takes the list of single addresses from a file; a run of the script without the option stays as it is. A hand-built run of the role does not replace it. | 2026-12-21 |
| D31 | The role is applied to the production server with a variables file and a minimal playbook that both stay outside this repository, in the site configuration. The repository gets no production playbook and no address. | 2026-12-21 |
| D32 | The checks of T2 of M16 are two assertions of `tests/host.bash`, which extend D30: A1, each address of the list has exactly one rule of the service in the zone, and A2, the rules of the service for the other addresses equal the baseline read before the first role run. | 2026-12-21 |
| D33 | The test size of M16 is accepted: 3 checks (T1, T2, T3), 2 mutations and 1 control run on scratch copies of the script, 5 runs on the virtual machines, and 1 run on the target host. | 2026-12-21 |
| D34 | The unlisted source of T2 and T3 of M16 is a client virtual machine that is neither the listed one nor this host, because earlier tests left a rule in the zone of the server virtual machine for this host and for every client virtual machine, and such a rule admits the source that the check expects to be refused (D37). The script takes its address with an option and does not change the rules of the server. This revises D30 and D32 only in the choice of the unlisted source. | 2026-12-21 |
| D35 | The host acceptance script checks, before its first role run, that the unlisted source has no rule of the tftp service in the zone, in the permanent and in the running configuration. It ends the run as Incomplete, not Failed, when the source has one, and it prints its own SHA-256 at its start. | 2026-12-21 |
| D36 | The test size of M16 replaces that of D33: 4 checks (T1, T2, T3, P1), 2 mutations (M-1, M-2) and 2 controls (C-1, C-2), 6 runs on the virtual machines, and 1 run on the target host. One third-person pass reviews the change of the script. | 2026-12-21 |
| D37 | For the series of M16, the rule of the tftp service for the unlisted client virtual machine is removed by hand from the zone of the server virtual machine, in the permanent and in the running configuration, and is restored after the series and on every way the series ends. The zone is read before the removal, after it, and after the restoration, and each reading is kept. The script does not change the rules (D34). | 2026-12-21 |
| D38 | The precondition check P1 and the manual removal of D37 cover the rules of both services that the script's checks use: `tftp` for the default port and `atftpd` for the custom port. A rule of either service that names the unlisted source ends the run as Incomplete. This extends D35 and D37, because the unlisted client virtual machine held a rule of each service from the earlier host acceptance. | 2026-12-21 |
| D39 | At the start of the series of M16 the zone of the server virtual machine is read and kept. After the last run on the virtual machines, and on every way the series ends, the removed rules are restored, every rule that is not in the starting reading is removed (the rules that the runs added for the addresses of the file and for the listed client virtual machine, and the rule that C-1 adds), and the zone is read again; it equals the starting state. | 2026-12-21 |
| D40 | The test size of M16 replaces that of D36: 4 checks (T1, T2, T3, P1), 2 mutations (M-1, M-2) and 3 controls (C-1, C-2, C-3), 7 runs on the virtual machines, and 1 run on the target host. One third-person pass reviews the change of the script. | 2026-12-21 |
| D41 | Until a private repository takes it, the site configuration of M16 (D31) is the directory `work/site-config/` of this repository on the operator host. `work/` is not tracked, so no rule, count, or address is published. The directory is not removed in a cleanup of `work/` before its files are moved. | 2026-12-22 |
| D42 | The production server of M16 runs with uploads on. The device directories are `psc` and `blm`, and the upload directory is `psc/upload`, all set as overrides in the site configuration; the generic defaults stay. A PSC stores its register dump as `psc/upload/regdump_<address>.txt`. The symlinks in the published root whose names a BLM requests are made when its boot files are published (`docs/PUBLISH.md`) and not by the role, because the policy of D10 allows no broken symlink. | 2026-12-22 |
| D43 | `TFTPD_UPLOAD_DIR` takes one plain name, as before, or a device directory, a slash, and one plain name. The device directory stays owned by `root`, and only the directory inside it is writable by the service. The role accepts the second form only for a name of `TFTPD_DEVICE_DIRS`. The default stays `upload`. This extends D23 and D24. | 2026-12-22 |
| D44 | The target host of M16 (D28) is chosen; this repository does not name it, because it is public. The published directory there is the default `/srv/tftp`, and `TFTPD_DIR` stays the override. | 2026-12-22 |
| D45 | A private repository holds the site configuration of M16 (D31), and the session that owns that repository applies the role from there. The untracked note `work/site-configuration.md` on the operator host names the repository, its files, and that session. This ends D41; `work/site-config/` is no longer the site configuration and may be removed. | 2026-12-22 |
| D46 | A run of the role removes every rule of its own form for the service whose source is not in `TFTPD_CLIENT_NETWORKS`. It stops before any change when the zone opens the service in another way: the service or its port in the zone, or a rich rule of another form that accepts it. This replaces the part of D29 that the role never removes a rule. | 2026-12-25 |
| D47 | M20 is also verified on Rocky Linux 8.10 virtual machines, because the changed assertion of `tests/host.bash` runs only there. | 2026-12-25 |
| D48 | The role removes the rule of an unlisted source only when the source is named in `TFTPD_CLIENT_NETWORKS_REMOVED`; otherwise it stops before any change and names the source. A source in both lists stops it too. This narrows D46, so that a source left out of the list by mistake keeps its access. | 2026-12-25 |
| D49 | The role supports `ansible-playbook --check`: it runs every validation and read, reports what a run would change, and changes nothing. | 2026-12-25 |
| D50 | The role is kept only in this repository and stays runnable alone. The repository `ansible-provision` uses the same role together with its own roles and pins its commit; the session of that repository owns that part. The role stops when the checkout on the target is at another commit than `atftp_repo_version`. | 2026-12-25 |
| D51 | The monitoring IOC of M19 is kept in this repository, in its own directory, and not in a repository of its own. | 2026-12-27 |
| D52 | The monitoring IOC has no compiled program: a stock `softIoc` loads a database, and a Bash executor runs the probes and writes the results. | 2026-12-28 |
| D53 | The monitoring IOC runs on a host other than the TFTP server, and the address of that host is in the client list. The host and the PV prefix are site values. | 2026-12-28 |
| D54 | The mutation series and the report of planned checks cover the container tests `role`, `role-network`, and `ioc`. The other scripts that use `tests/lib.bash` and the mutations of M16, which need a dedicated host or virtual machines, stay as they are. | 2026-12-28 |
| D55 | The PSC boot test covers the script that updates the flash as well as the one that only reads, and it boots 8 units together. | 2026-12-30 |
| D56 | The boot test uses the public U-Boot source and a boot script and flash layout of its own, built and run in Debian 13 containers, and no software or settings of the PSC or of another device. This replaces the use of the PSC U-Boot and its boot script in the first plan of M24. | 2026-12-30 |
| D57 | On Debian 13 the role uses firewalld, as on Rocky Linux, and the support lands in steps, each with its tests: Rocky Linux 10.3, the source installation on Debian 13, then the package installation on Debian 13. | 2026-12-31 |
| D58 | The role is verified on Rocky Linux 8.10 and 10.3 and on Debian 13. This replaces D12. | 2026-12-31 |
| D59 | The monitoring design sets no time limit for the probe executor to end after an orderly stop of the IOC; it has to end. This replaces the one second of `docs/IOC_MONITORING.md`. | 2026-12-31 |
| D60 | The source installation on Debian 13 stops before any change while the distribution package `atftpd` is installed, because that package ships units of the same names. | 2026-12-31 |
| D61 | The package installation on Debian 13 is a method of the Make rules, selected by `TFTPD_INSTALL_METHOD`, so that both methods take their unit policy and their service check from one place. | 2026-12-31 |

### Assignment History

| Work Identity | From Canonical | To Canonical | Target Commit | Authority Moved At |
| --- | --- | --- | --- | --- |
| M20 (Origin dae25fe / M20) | `docs/milestone-dae25fe.md`, Backlog, `master` | `docs/milestone-dae25fe.md`, Milestone, `master` | this synchronization commit | this synchronization commit |
| M19 (Origin dae25fe / M19) | `docs/milestone-dae25fe.md`, Backlog, `master` | `docs/milestone-dae25fe.md`, Milestone, `master` | this synchronization commit | this synchronization commit |
| M25 (Origin dae25fe / M25) | `docs/milestone-dae25fe.md`, Backlog, `master` | `docs/milestone-dae25fe.md`, Milestone, `master` | this synchronization commit | this synchronization commit |

### Milestone Details

#### M1 - Download-only service baseline

Origin: dae25fe / M1
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Advanced TFTP 0.8.1 provides socket-activated downloads on Rocky Linux 8.10 and 10.2.

##### Scope

Source selection, service account preparation, root-managed publication directory, download-only systemd policy, Bash checks and tests, CI, and operator procedures.

Out of scope: Production acceptance, periodic monitoring, recursive publication-policy enforcement, and concurrent-load capacity.

##### Completion Criteria

- Both supported container images build and install version 0.8.1.
- Real systemd lifecycle and installation regression suites pass.
- Separate containers download matching content and reject uploads and overwrites.

##### Dependencies And Decisions

None. Completion covers the implemented baseline; M2 owns commit preparation.

##### Implementation Plan

Plan Status: draft
Plan Acceptance: none
Implementation Authorization: none
Superseded Plan Artifacts: none

The steps below describe delivered scope; they do not assert retrospective plan acceptance.

1. Select upstream v0.8.1 and configure the socket-activated service.
2. Provide Bash installed-state, client, lifecycle, and installation checks.
3. Document installation, operation, update, recovery, removal, and host acceptance.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run tests/service.bash and tests/installation.bash against installed programs and real systemd. | Rocky 8.10 and 10.2 containers | 33 service assertions and 100 installation assertions pass per OS. |
| T2 | Network integration | Run bash tests/network.bash; inspect peer downloads and new-file and overwrite PUT checks. | Two separate Rocky containers | Exact downloaded bytes; PUT rejected; server files unchanged. |
| T3 | Lifecycle | Run bash tests/network.bash; inspect idle, stop/start/restart, and container restart checks. | Two separate Rocky containers | Idle server exits while socket stays active; stop prevents transfer; subsequent starts restore downloads. |
| T4 | Static | Run Bash syntax checks, ShellCheck, and git diff --check. | Repository working tree | Checks exit zero. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-10-08 to 2026-10-09 | Rocky 8.10 and 10.2 containers | Pass | Real suite stdout: 33/33 and 100/100; exit zero. Rocky 8.10 also passed the subsequent full review run. |
| T2 | 2026-10-10 | Rocky 8.10 and 10.2 peer containers | Pass | bash tests/network.bash exited zero. Both directions matched the shipped 53-byte fixture, SHA-256 dab531fb7b895fb11378bbc067ed7fbff271eb4c29d83227ea03c0652cbfbb6a; rejected PUT requests and unchanged files observed. |
| T3 | 2026-10-10 | Rocky 8.10 and 10.2 peer containers | Pass | The same script observed idle exit, stopped-peer failure, start/restart recovery, enabled and active sockets after container restart, and matching peer downloads. Final lifecycle PASS printed after cleanup. |
| T4 | 2026-10-09 | Repository working tree | Pass | Actual syntax, ShellCheck, and whitespace checks exited zero. |

##### Closure Evidence

Implemented artifacts: configure/RELEASE, configure/RULES_INSTALL, systemd templates, bin/check-service.bash, tests/*.bash, CI workflows, and operator documentation. Original suite stdout was not archived. The 2026-10-10 peer run retains commands.log, container logs, and cleanup.log in its private /tmp/atftp-network.<run_id> directory, as described in docs/VERIFICATION.md. These temporary logs are local evidence, not repository artifacts. Temporary containers and the network were removed. No production acceptance or capacity claim is included.

#### M2 - Document and prepare baseline commit

Origin: dae25fe / M2
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Prepare a reviewable baseline commit with consistent documentation and bounded verification claims.

##### Scope

Canonical milestone record, documentation navigation, monitoring and permission boundaries, verification limits, and exact commit preparation.

Out of scope: Executing commit or push without the corresponding authorization; implementation of M3, M4, or M5.

##### Completion Criteria

- Every changed and untracked delivery file has an explicit commit scope.
- Documentation distinguishes implemented behavior from proposals.
- Commit message and staging artifacts pass their required checks.

##### Dependencies And Decisions

M1. D1 fixes the order: baseline preparation precedes next-stage implementation.

##### Implementation Plan

Plan Status: draft
Plan Acceptance: none
Implementation Authorization: none
Superseded Plan Artifacts: none

Documentation consolidation was authorized on 2026-10-09; commit preparation and execution were authorized on 2026-10-10. These steps record delivered scope without asserting retrospective plan acceptance.

1. Record completed behavior and observed tests.
2. Update documentation links and describe the verification boundary.
3. Prepare the commit message and exact staging scope under git-workflow.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Documentation | Read links and compare statements with shipped code and observed results. | Repository | No broken links or unsupported completion claims. |
| T2 | Commit preparation | Compare staged and unstaged scope, untracked delivery files, and prepared artifacts. | Repository | All intended files are accounted for; no unrelated files included. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-10-09 | Repository | Pass | Local documentation targets exist; five work rows match five details; current behavior matches configure/RULES_INSTALL, configure/RULES_SYSTEMD, Bash checks, and observed container results. Bash syntax, ShellCheck, and git diff --check exit zero. |
| T2 | 2026-10-10 | Repository and origin/master | Pass | Prepared message and staging files passed Bash syntax, ShellCheck, explicit 36-file scope, and staged whitespace checks. Commits bb2111a, d91195c, and b582cc5 were inspected and pushed; local and upstream HEAD matched b582cc5. |

##### Closure Evidence

Completed 2026-10-10. Version commit bb2111a, service/test commit d91195c, and documentation commit b582cc5 contain the baseline. The worktree was clean and origin/master matched after push. Preparation artifacts remain local under ignored work/.

#### M3 - Published directory policy

Origin: dae25fe / M3
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Specify ownership and access rules for the complete published directory tree.

##### Scope

Directory layout, publisher identity, directory traversal and file read permissions, write restrictions, symlinks, ACLs, and inspection before any permission changes. The publication procedure: versioned file names, entry symlinks, rollback by repointing a relative entry symlink, and a `SHA256SUMS` file per device directory verified after copy.

Out of scope: Applying recursive chmod/chown before policy acceptance; network-client authorization through Unix permissions.

##### Completion Criteria

- Policy names who can publish and who can read.
- The publication procedure (versioned names, entry symlink, rollback, checksum verification) is written for operators with an observable check for each step.
- Existing-file migration and recovery are defined without silently modifying content.
- Real nested-file, unreadable-file, writable-file, and link cases have test expectations.

##### Dependencies And Decisions

D9, D10. The proposed root:atftp directory mode 0750 and file mode 0640 are not adopted; D9 keeps 0755 and 0644.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-09, owner acceptance of this plan in session
Implementation Authorization: 2026-12-09, owner authorization of this plan in session
Superseded Plan Artifacts: none

The steps below are the accepted plan.

1. Inventory current root and descendant permissions, including ACLs and symlinks.
2. Compare root-only publication with an explicitly authorized publisher account.
3. Present the policy, migration procedure, and tests before implementation.
4. Write the general publication procedure (versioned file names, entry symlinks, rollback, checksum verification, publication by copy so the published root holds no repository metadata) with an observable check for each step.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Policy validation | Use actual service-user access and real TFTP reads of nested files. | Two supported Rocky containers | Approved files download; disallowed paths and permissions produce the defined result. |
| T2 | Procedure validation | Follow the written publication procedure: publish two versions, switch the entry symlink, roll back, and verify checksums, downloading through a real client after each change. | Two supported Rocky containers | Each download returns the bytes of the version the entry symlink names; a corrupted copy fails the checksum check. |
| T3 | Procedure validation | Follow the written migration procedure on a tree with every violation kind, then undo every correction from the record. | Two supported Rocky containers | The inspection lists each violation, prints nothing after the corrections, a corrected symlink downloads, and the tree and ACL equal the record after the undo. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-09 | Rocky 8.10 and 10.2 privileged containers, real systemd, installed service on the default root | Pass | Tree: cd5fb79 plus the uncommitted `docs/PERMISSIONS.md` inspection commands. On both versions the seven inspection commands in `docs/PERMISSIONS.md` printed nothing on a clean tree and after each publication, and each listed exactly its own case when the cases existed: a `0666` file, a `.git` directory, an absolute symlink, relative and absolute symlinks that resolve outside the root, a broken symlink, and a directory owned by `atftp`. Real TFTP reads on both versions returned the bytes of `/etc/hostname` through an outside symlink and the file under `.git`, which is why the policy forbids both. ACLs, with the `acl` package installed: `getfacl -R -s -p` printed nothing on a clean tree and listed a file with a read ACL and a file with a write ACL on both versions; the read ACL let the server return a `0600` file, which the write-bit command does not flag. Real reads on both versions, on a tree with directories `0755` and files `0644`: the nested file and a `0666` file downloaded with bytes equal to the fixture; a `0600` file and a `0644` file inside a `0700` directory returned `File not found`; uploads to the `0666` file and to a new name returned `Access violation` and left the file unchanged; the write-bit command listed only the `0666` file. Logs stay local under `work/tmp/`. |
| T2 | 2026-12-09 | Rocky 8.10 and 10.2 privileged containers, real systemd, installed service on the default root | Pass | Tree: cd5fb79 plus the uncommitted documentation. Both versions ran the shown commands of `docs/PUBLISH.md` (copy, checksum, symlink, and rename steps) for two versions and `docs/REVERT.md` steps 1 to 4. With a regular file at the entry name, the optional move step kept the old file in the retain directory with equal bytes, and the rename then served the published version on both versions; without that step the rename left no copy of the old file anywhere under the root. After each change `tests/client.bash` printed `[PASS] download content matches` for the version the entry symlink named (53 and 916 bytes, digests equal to the sources). After `truncate -s -1` on the second copy, the checksum check printed `FAILED` and exited 1. Commands that need a shell wrapper ran through `docker exec` with the working directory set, not through `cd`. With a `<name>.next` symlink left by an interrupted run, plain `ln -s` failed with `File exists` (exit 1) and the documented `ln -sfn` succeeded; steps 6 and 7 then served the intended version on both versions. In-flight switch on both versions: a detached client with `--option "blksize 8"` was 2.8 MiB (10.2) and 2.9 MiB (8.10) into a 20 MiB file when steps 6 and 7 switched the entry to the second version; it finished 12 s later with the SHA-256 of the first version, and a request after the switch returned the second version (a 64 MiB file with that block size was refused by the server and gave no result). |
| T3 | 2026-12-09 | Rocky 8.10 and 10.2 privileged containers, real systemd, installed service on the default root | Pass | Tree: cd5fb79 plus the uncommitted documentation. Both versions ran the shown commands of `docs/MIGRATE.md` steps 1 to 6 on a tree with a `0666` file, a file owned by `atftp`, a file with a read ACL, a `.git` directory, an absolute symlink, an outside relative symlink, and a broken symlink. Step 3 listed each case in its own inspection command, the outputs of the two versions were identical, and step 5 printed nothing from all seven commands. `tests/client.bash` printed `[PASS] download content matches` through a corrected symlink. After the undo in step 6, `find -printf` and `getfacl -R -p` output equaled the record (`diff` exit 0). Two defects found in the first run were fixed: the ACL restore ran before the moved entries returned, and it needed `-P`. |

##### Closure Evidence

Completed 2026-12-09. Deliverables: `docs/PERMISSIONS.md` (publication rules and seven inspection commands), `docs/PUBLISH.md`, `docs/REVERT.md`, `docs/MIGRATE.md`, and decisions D9 and D10. Landed in commit d61ca2a. Observed 2026-12-10T03:30:05Z after `git fetch`: `origin/master` equals d61ca2a and the committed paths show no difference from it (`git rev-parse origin/master`, `git diff --stat d61ca2a origin/master -- <paths>`). T1 to T3 passed on Rocky 8.10 and 10.2, and the second-person review of the documents reached no finding above the floor. Run logs stay local under `work/tmp/`. This record and the T1 case results are committed after d61ca2a.

#### M4 - EPICS IOC monitoring design

Origin: dae25fe / M4
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Design EPICS IOC monitoring based on actual TFTP UDP downloads.

##### Scope

Configurable endpoint, published probe file, expected content, interval, timeout, bounded transfer execution, status PVs, last-success time, consecutive failures, and alarm behavior.

Out of scope: Assuming a successful download proves disk capacity or internal process health; adding HTTP by default; choosing an IOC repository without review.

##### Completion Criteria

- The design specifies real TFTP downloads and content validation.
- The PV specification distinguishes success, timeout, server error, content mismatch, and stale results.
- IOC startup, shutdown, scheduling, and recovery behavior are defined.

##### Dependencies And Decisions

None. `docs/IOC_MONITORING.md` sets the PV names and the default alarm thresholds; the site prefix `$(P)` is set by the IOC. Repository placement and implementation approach are not part of this work; they belong to the separate work M19 in the Backlog.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-20, owner acceptance of this plan in session
Implementation Authorization: 2026-12-20, owner authorization of this plan in session
Superseded Plan Artifacts: none

The steps below are proposals; listing them does not authorize implementation.

1. Write `docs/IOC_MONITORING.md` with the download probe (endpoint, published probe file, expected content, interval, timeout, bounded transfer execution) and its observable results. It is closed when the document names the observable result of success, timeout, server error, and content mismatch.
2. Add to the same document the PVs, scheduling, stale-data behavior, startup, shutdown, and alarm recovery. It is closed when the document defines the status PVs, the last-success time, the consecutive-failure count, and the alarm behavior for each result of step 1 and for a stale result.
3. Add `docs/IOC_MONITORING.md` to `docs/SUMMARY.md`; change the last paragraph of `docs/MONITORING.md` and the last sentence of `docs/SERVICE.md` so that the IOC monitoring design points to it; and change the IOC row of `docs/GLOSSARY.md` to link it. It is closed when the document is reachable from `docs/SUMMARY.md`, the IOC row of `docs/GLOSSARY.md` links it, and neither `docs/MONITORING.md` nor `docs/SERVICE.md` says that the milestone record owns the IOC monitoring design.

Progress on 2026-12-20, step 1: `docs/IOC_MONITORING.md` is written with the probe settings, the probe execution, and the observable results of success, content mismatch, server error, timeout, and an unclassified failure. The exit status, output, work file, and timing of success, server error, and timeout were read by running the atftp 0.8.1 client from a client host against the service on the test server (one existing file, one missing file, one UDP port with no listener; the timeout case with a client timeout of 1 s, 2 s, and 3 s, which ended after 6 s, 12 s, and 18 s). The shipped download check (`tests/client.bash`) was run from the operator host with the approved bytes (success in 29 ms) and with a one-byte difference (comparison failure, exit status 1). The unclassified failure was not produced by a run.

Progress on 2026-12-20, steps 2 and 3: `docs/IOC_MONITORING.md` holds the status PVs, the default settings, the scheduling, the stale rule, startup and shutdown, the alarm rules, and 7 scenarios with their acceptance tests (8 after the rules added below). The PV record types and the alarm fields it names (`mbbi`, `bi`, `longin`, `ai`, `stringin`; `HIGH`, `HIHI`, `HSV`, `HHSV`, `HYST`, `OSV`, and the default of `UDFS`) were read in the EPICS base 7.0.10 reference. The new page is linked from `docs/SUMMARY.md`, `docs/MONITORING.md`, `docs/SERVICE.md`, and `docs/GLOSSARY.md`, and the relative links of those five files resolve. T1 ran afterwards and failed on three missing rules: how the ages advance and how often `Stale` is evaluated, what `ProbeReason` holds for a text longer than a `stringin` value, and what a restart finds after an exit without the orderly stop. The page now states them (an age update period of 1 s, a cut to 39 characters, a bound enforced by a separate process and a new work file name per probe) and has an eighth scenario. T1 ran again and passed; both results are in Verification Results.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Design review | Walk success, timeout, server error, content mismatch, stale data, shutdown, and recovery scenarios against the design. | `docs/IOC_MONITORING.md` | Every scenario defines PV values, alarm behavior, scheduling, and a later real-IOC acceptance test. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-20T08:36Z (2026-12-20 00:36 PST) | `docs/IOC_MONITORING.md` at commit b759101 | Fail | The 7 scenarios were walked against the document. Each defines PV values, alarm behavior, and a real-IOC acceptance test. Three rules are missing: how `ResultAge` and `SuccessAge` advance between probes and how often `Stale` is evaluated, so the Stale scenario has no scheduling; what `ProbeReason` holds when the server text is longer than the 40 characters of a `stringin` value; and what a restart finds after an exit of the IOC other than the orderly stop (a client process or a work file left behind). Implementation and real-IOC integration belong to separately assigned work. |
| T1 | 2026-12-21T01:11Z (2026-12-20 17:11 PST) | `docs/IOC_MONITORING.md` with the three rules added, in the commit that carries this row | Pass | The 8 scenarios (a scenario for the exit without the orderly stop was added) were walked against the document again; each has a trigger, PV values, alarm behavior, scheduling, and a real-IOC acceptance test, and no cell is empty. The age update period (1 s) gives the Stale scenario its scheduling; a `ProbeReason` longer than the 39 characters of a `stringin` value is cut and `ProbeResult` stays 2; the exit without the orderly stop is covered by a bound enforced outside the IOC and by a new work file name per probe. The `timeout` command ended its child at 4 s after its parent shell was killed with SIGKILL (observed with `sleep`, not with the atftp client). The real-IOC acceptance tests run in the separately assigned work. |

##### Closure Evidence

Completed 2026-12-25 by owner decision. Deliverable: `docs/IOC_MONITORING.md`, landed in commit b759101 and completed in commit e48aab4, which carries the second T1 result. Observed 2026-12-25T09:48:06Z (2026-12-25 01:48 PST) after `git fetch`: both commits are on `origin/master`, and the page is unchanged since e48aab4. The three completion criteria are met by its sections on the download probe, the observable results, the status PVs, the scheduling, the stale results, the startup and shutdown, and the alarm behavior. No IOC exists yet: the implementation and the 8 acceptance tests on a real IOC are the Backlog work M19.

#### M5 - Concurrent boot capacity plan

Origin: dae25fe / M5
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Define a measurement plan for simultaneous firmware or boot downloads.

##### Scope

Client count, approved file sizes, completion deadline, supported client options, simultaneous request launch, correctness, completion-time distribution, failures, retransmissions where observable, server/network resource usage, the options that bear on completion time, and the upload a PSC performs at the end of its boot.

Out of scope: Executing load tests or production-device acceptance; designing or building the server setting that turns uploads on and off (separate work, D21); treating MAXTHREAD as a throughput guarantee; equating Docker processes with physical-device acceptance.

##### Completion Criteria

- Required client count, file size, completion deadline, and acceptable failures are explicitly set.
- The planned procedure uses real atftp clients against the shipped server with bounded execution.
- The evidence specification includes resources, network, options, file identity, repeat count, completion times, failures, and content checks.
- The plan includes thread-limit overload, recovery, and separate production-device acceptance criteria.

##### Dependencies And Decisions

D2. Candidate load points are proposed, not an accepted capacity requirement: 10, 30, 80, 200, 360, 400, and 500 clients. They follow the device groups of the facility layout (planned positions, not installed counts), counting PSC and BLM network hosts. The counts come from the layout data, and the owner of that data confirmed them and the split by device type on 2026-12-14. The exact group sizes and device counts are kept in the owner's records and are not published here. The point 200 is not a device group; it narrows where a limit lies between 80 and 360. Each rack is counted once and in one group, so the groups do not overlap by construction; whether one physical device is listed in two racks was not checked.

D18, D19, D20, D21. D18 to D20 set the measurement conditions and D21 the scope of the upload. Work ordering: the baseline of one client per profile comes before the load points, so that the load results can be read against the time of one client alone. Observed 2026-12-14 by reading the boot content of the two device types and the atftpd 0.8.1 source; these are repository states and source, not what a server holds, and no device or server was run. BLM: static address; four files fetched in sequence (boot script, kernel image, device tree, ramdisk), about 11 MiB in all; the root file system then comes over NFS, which is not measured here. PSC: address by DHCP after a wait of up to 10 s; three files every boot (boot script, bitstream, firmware program), about 8 MiB in all; with firmware update on, two more files (boot image and environment), about 9 MiB in all. The owner states that the firmware update is also on in the field (2026-12-14), so the plan keeps both profiles. At the end of its boot a PSC uploads a small text file of register values, named by its own address and overwritten at each boot; the script prints a warning and goes on when the upload fails. The atftpd 0.8.1 source opens the file of a write request with `fopen(..., "w")`, which creates a missing file and empties an existing one, so the atftpd program itself has no restriction to pre-created files such as the devices' own server has; the shipped service refuses writes through its systemd policy and read-only published data (M1, M7), which was not run here. Not checked: whether the files read are those deployed, and how often the firmware update is on in the field.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-14, owner acceptance of this plan in session
Implementation Authorization: 2026-12-14, owner authorization of this plan in session
Superseded Plan Artifacts: none

1. Write `docs/CAPACITY_PLAN.md` with the requirement: the load points (D2), the profiles (BLM only, PSC with firmware update off, PSC with firmware update on, and a mix at a BLM-to-PSC ratio and a PSC update setting that the plan states together with where the counts come from), the files and sizes observed above, the client options (block size 1468, as observed in M11), the completion definition (D19), and the pass rule (D20). Closes with the review of T1.
2. In it, specify the scenarios, each with inputs, environment, observation, and expected result: calibration of the load generator (one address with many ports against many addresses, at small counts); the baseline of one client per profile; download load at 10, 30, 80, 200, 360, 400, and 500 clients with the thread limit at or above the count (D18); simultaneous against staggered start; PSC upload off on the shipped server, and upload on only after the setting of step 5 exists, so until then the off state is the only one that runs (D21); overload with more clients than the set limit, and recovery after it; and a variation of the options that bear on time (the retry timeout, the block size, and the spread of start times) around the point where the 60 s pass line is first missed, to find what shortens it. Closes with the reviews of T1, T2, and T4.
3. Specify the evidence, kept as files named by the run: per client the start time and end time to the millisecond, the time of each file, the result, the SHA-256, and any timeout, retry, or error text; for a PSC with uploads on, also the SHA-256 of the file the server holds beside that of the file the client sent; per run the server log at verbosity 6, set through the role setting `TFTPD_VERBOSE` of M12 (the atftpd manual says that at 6 or higher the server logs the system load, the time between connections, and thread statistics such as files sent, files received, and aborts; the time of each client comes from the client records, and the shipped default of 100 is outside the manual's range of 0 to 7), a packet capture on the server, and the server CPU, memory, thread count, and network bytes; three runs per scenario. Every run that misses the 60 s pass line gets a written analysis of its cause from these records. Closes with the review of T1.
4. State the boundary: results from real atftp clients on virtual machines do not replace the device acceptance of M6; U-Boot under QEMU (M11) is used only at small counts. Closes with the review of T3.
5. List the follow-up work, to be added as register rows after acceptance: execution of the load tests; the server setting that turns uploads on and off, whose name and write restriction are not yet decided; and multicast, only when device and network support is established.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Plan review | Check workload, synchronization, bounded execution, file validation, and evidence definitions. | Measurement plan | Every load point has defined inputs and observable acceptance criteria. |
| T2 | Plan review | Walk overload and recovery scenarios against the proposed procedure. | Measurement plan | The procedure measures outcomes without assuming queue or retry behavior. |
| T3 | Plan review | Check the boundary between Docker results and actual-device acceptance. | Measurement plan | Later deployment tests have explicit prerequisites and completion criteria. |
| T4 | Plan review | Walk the PSC upload scenarios, on and off, against the boot script and the atftpd write handling. | Measurement plan, the PSC boot script, the atftpd source | Both states have inputs and observable outcomes, and the loss of the register dump when uploads are off is named. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-14T20:21Z | `docs/CAPACITY_PLAN.md` | Pass | Each of the 7 load points has inputs in the download scenario and the pass rule; all start together, runs end after 300 s, every file is checked by SHA-256, and the evidence section names the per-client and per-run records. Read, not run. |
| T2 | 2026-12-14T20:21Z | `docs/CAPACITY_PLAN.md` | Pass | The overload scenario records each client as completed, failed, or delayed without assuming a queue or a retry, and checks recovery with 80 clients that must meet the pass rule. Read, not run. |
| T3 | 2026-12-14T20:21Z | `docs/CAPACITY_PLAN.md` | Partial | The boundary section separates virtual-machine results from device acceptance and names the prerequisites: representative devices and their boot information. Met in part: the plan does not state the completion criteria of the device acceptance, which are set in M6 once G1 is complete. No capacity claim is made. |
| T4 | 2026-12-14T20:21Z | `docs/CAPACITY_PLAN.md`, the PSC boot script variant that uploads, the atftpd 0.8.1 source | Pass | The script uploads the register dump with `tftpput` after the FPGA load and just before the program start, and on failure prints a warning and goes on. The atftpd source opens the file of a write request with `fopen(..., "w")` in `tftpd_file.c`. The refusal by the shipped service is exercised by the upload checks of `tests/network.bash`. Both states have inputs and observations, and the loss of the register dump with uploads off is named. Read, not run. |

##### Closure Evidence

Completed 2026-12-14. Landed in commit 8236ada, which carries `docs/CAPACITY_PLAN.md` and the results of T1 to T4. Observed 2026-12-14T22:04:28Z after `git fetch`: `HEAD` and `origin/master` are both 8236ada (`git rev-parse HEAD '@{upstream}'`). The follow-up work of plan step 5 is registered as M13 (execution of the scenarios), M14 (the upload on and off setting), and M15 (multicast, conditional). Decision 2026-12-14: the last completion criterion is met when the plan sets production-device acceptance apart and names its prerequisites, so T3 stays Partial and the device-specific criteria are set in M6.

#### G1 - Representative device information and access

Origin: dae25fe / G1
Identity History: none
Status: Open

Condition: Obtain representative BLM and PSC board identities, U-Boot versions and environments, requested file paths and sizes, boot usage, device counts, timing requirements, publication ownership, and recovery procedures.

Responsible party: Device owners and operations staff.
Affected work: M6. Device-specific inputs also inform M3 and M5 without preventing their generic preparation.
Completion criterion: Required information is recorded and representative devices are available for acceptance tests.
Observed result: Not received.
Closure evidence: None.

#### M6 - U-Boot device acceptance

Origin: dae25fe / M6
Identity History: none
GitHub Issue: none
Status: Blocked

##### Summary

Verify download-only TFTP service with representative control devices running U-Boot.

##### Scope

Device-specific request paths, complete boot file sets, transfer options, content validation, boot, and previous-image recovery.

Out of scope: Treating atftp client tests or container results as actual-device acceptance; production concurrent-load execution.

##### Completion Criteria

- Record the board and U-Boot build for each tested device family.
- Observe complete image downloads and successful boot using the deployed file paths.
- Observe previous-image recovery and record transfer options and completion times against agreed criteria.

##### Dependencies And Decisions

G1; resume as Not started. Record requested work on 2026-10-10; device information and access remain external prerequisites.

##### Implementation Plan

Plan Status: draft
Plan Acceptance: none
Implementation Authorization: none
Superseded Plan Artifacts: none

1. Review device information and agree on device-specific acceptance criteria.
2. Test actual downloads, boot, and previous-image recovery on representative devices.
3. Record observed results and any remaining compatibility limits.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Device acceptance | Download complete images, validate content where supported, boot, and recover the previous image. | Representative BLM and PSC devices | Paths, content, boot, recovery, and timing meet agreed criteria. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | Not run | Representative BLM and PSC devices | Pending | Device information and access are required. |

##### Closure Evidence

None.

#### M7 - Service installation and configuration design

Origin: dae25fe / M7
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Define how the download-only TFTP service is installed and configured, by Make and by an Ansible role in this repository, so that the service is safe, performs predictably, stays reliable, and is easy to configure.

##### Scope

Design considerations and the settings that carry them:

- Safety: download-only operation, unprivileged service identity, systemd sandbox, read-only published data, root-owned program and data paths, firewalld admitting the complete TFTP exchange (the `TFTPD_PORT` UDP port and the server-selected transfer ports) from listed client networks only, SELinux state reported and not changed, refusal of a competing distribution TFTP server. TFTP has no authentication or encryption, so access control rests on network placement and integrity rests on the publication procedure.
- Performance: concurrent transfer limit (`MAXTHREAD`), retry and idle timeouts, multicast off by default (D3). Capacity is measured under M5, not assumed from settings.
- Reliability: socket activation with idle exit, installed-state checking by `service.check`, preflight before installation. Publication integrity and rollback are specified in M3.
- Ease of configuration: all site values in `configure/CONFIG_SITE.local`, one single-line `TFTPD_OPTIONS` ending with `TFTPD_DIR`, generic repository defaults (device directories `device1` and `device2` under `TFTPD_DIR`, D6).

Ansible role: from a cloned repository, installs through the Make rules and configures the host: one firewalld rule per client network that admits the complete TFTP exchange (the firewalld `tftp` service for the default port 69, rules that follow `TFTPD_PORT` otherwise), SELinux state report, preflight for a competing TFTP server and for the `TFTPD_PORT` UDP port, and the device directories under `TFTPD_DIR`. A nonempty client network list and a firewall zone are required; an empty list stops the installation. The role ends with `make service.check` (D4, D5).

Role task order:

1. Validate inputs: `TFTPD_CLIENT_NETWORKS` nonempty, `TFTPD_FIREWALL_ZONE` set, `TFTPD_PORT` numeric, paths absolute and without whitespace.
2. Preflight: the distribution TFTP units (`tftp.socket`, `tftp.service`) are inactive and not enabled, `/etc/xinetd.d/tftp` is absent, the `TFTPD_PORT` UDP port is free or listed for `atftpd.socket` by `systemctl list-sockets`, and firewalld is active. Port occupancy alone cannot separate the two servers: on a Rocky 10.2 container `tftp.socket` and `atftpd.socket` both started and both showed systemd as the holder.
3. Install the build packages from the installation procedure, then run the Make rules `service.setup` and `install`.
4. Create the `TFTPD_DEVICE_DIRS` directories under `TFTPD_DIR` and check owner and mode.
5. Add the firewalld rules (below) for each client network.
6. Report the SELinux mode and whether `TFTPD_DIR` carries a TFTP context.
7. Run `make service.check`.

Firewalld rules: with the default port 69, one rich rule per client network in `TFTPD_FIREWALL_ZONE` admits the firewalld `tftp` service from that network. With a non-default port, one rich rule per client network admits a role-defined firewalld service on `TFTPD_PORT` that carries a conntrack helper for that port. This is the design intent; whether the helper admits the server-selected transfer ports is verified by M8 T3.

Out of scope: publishing boot files and the publication procedure (M3), FIT signature verification, server redundancy, SELinux policy changes, Debian targets, device-specific acceptance (M6), capacity measurement (M5), recursive permission policy (M3), role implementation (M9), network acceptance (M8).

##### Completion Criteria

- Settings, defaults, and variable names are reviewed and accepted by the owner.
- The Make installation path passes its existing suites with the multicast default changed.
- The role design (settings, task order, preflight) is reviewed; implementation belongs to M9 and network acceptance to M8.
- Open verification items (a) and (c) in the Test Plan have observed results; item (b) belongs to M8.

##### Dependencies And Decisions

D3, D4, D5, D6, D7, D8. Whether device U-Boot requests use absolute paths that include a directory name is established by M6 through G1. Changing the multicast default changes the behavior of a reinstalled host.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-09, owner acceptance of this plan in session
Implementation Authorization: 2026-12-09, owner authorization of this plan in session
Superseded Plan Artifacts: none

The steps below are the accepted plan.

1. Define the settings for client networks, firewall zone, device directories, and the multicast option, and confirm their names with the owner.
2. Change the default options to disable multicast and add the option that enables it.
3. Specify the role task order, the preflight, and the firewalld rules for the default and a non-default `TFTPD_PORT`.
4. Verify the Make installation path and open items (a) and (c) on supported Rocky Linux containers.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Design review | Walk each safety, performance, reliability, and configuration consideration against its setting. | Design record | Every consideration names its setting and an observable check. |
| T2 | Integration | Run tests/service.bash and tests/installation.bash with the new multicast default, then read the `OPTIONS` assignment in the installed `/opt/atftp/atftpd.conf`. | Rocky 8.10 and 10.2 containers | Existing assertions pass; the `OPTIONS` assignment contains no `--mcast-*` option by default. |
| T3 | Open items | (a) Run `service.check` with the no-multicast options line. (c) Run `service.check` with additional systemd hardening. | Rocky 8.10 and 10.2 containers | Each item has an observed accept or reject result. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-11 | Design record against the repository at ab64ad2 | Pass | Walked the 18 considerations of Scope. Each names a setting and an observable check. Settings that exist in `configure/CONFIG_SITE`: `MAXTHREAD`, `RETRY_TIMEOUT`, `TFTPD_TIMEOUT`, `TFTPD_PORT`, `TFTPD_MULTICAST`, `TFTPD_DIR`, `USERID`, `GROUPID`, `INSTALL_PATH`, `TFTPD_OPTIONS`, and the `CONFIG_SITE.local` include; the unit template carries `User`, `Group`, `NoNewPrivileges`, `PrivateTmp`, `ProtectHome`, `ProtectSystem=strict`, and `ReadOnlyPaths`. Checks that exist and ran: `service.check` (identity, download-only policy, read-only mounts, options ending with `TFTPD_DIR`), `tests/service.bash`, `tests/installation.bash`, `tests/network.bash` (idle exit, upload refusal), M7 T2 and T3, and the M3 tests for publication. `TFTPD_CLIENT_NETWORKS`, `TFTPD_FIREWALL_ZONE`, and `TFTPD_DEVICE_DIRS` are named in D8 and have no code yet; their checks are M8 T1 to T5, which need hosts (G2) and have not run, and the non-default-port firewall mechanism is design intent that M8 T3 verifies. Capacity is left to M5. |
| T2 | 2026-12-09 | Rocky 8.10 and 10.2 privileged containers, real systemd, built from `.github/ci/Dockerfile` | Pass | Tree: ae848f6 plus the uncommitted `configure/CONFIG_SITE` and `docs/SERVICE.md` change. Per version: image build with `make install` and `make service.check` exit 0; `tests/service.bash` 34 `[PASS]`, 0 `[FAIL]`, final PASS line; `tests/installation.bash` 100 `[PASS]`, 0 `[FAIL]`, final PASS line; installed `/opt/atftp/atftpd.conf` reads `OPTIONS="--tftpd-timeout 300 --retry-timeout 5 --no-multicast --maxthread 100 --verbose=100 /srv/tftp"` after build and after both suites. Logs stay local under `work/tmp/`. |
| T3 | 2026-12-09 | Rocky 8.10 and 10.2 privileged containers, real systemd | Pass | Tree: ae848f6 plus the uncommitted `configure/CONFIG_SITE` and `docs/SERVICE.md` change. (a) Accepted on both versions: `make service.check` with the `--no-multicast` options line printed `PASS: installed service configuration`, at image build (`SYSTEMD_RELOAD=0`) and live. (c) Accepted on both versions: after a drop-in with `RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX`, `CapabilityBoundingSet=`, `LockPersonality=yes`, and `SystemCallArchitectures=native` and `systemctl daemon-reload`, `systemctl show` reported the drop-in path and `CapabilityBoundingSet=` empty, `LockPersonality=yes`, `SystemCallArchitectures=native`; `RestrictAddressFamilies` printed `AF_INET AF_INET6 AF_UNIX` on 10.2 and `[unprintable]` on 8.10, whose value was not read; live `make service.check` exited 0 and printed both PASS lines. The service was not started and no download ran under the drop-in. |

##### Closure Evidence

Completed 2026-12-11. The setting names, defaults, and role design were accepted on 2026-12-11 (D3 to D8). Deliverables: the multicast default and `TFTPD_MULTICAST` in `configure/CONFIG_SITE`, the row in `docs/SERVICE.md`, and the design in this record. The implementation landed in commit cd5fb79. Observed 2026-12-12T01:36:38Z after `git fetch`: `origin/master` is ab64ad2, which contains cd5fb79, and `configure/CONFIG_SITE` and `docs/SERVICE.md` show no difference between cd5fb79 and `origin/master` (`git branch -r --contains cd5fb79`, `git diff --stat cd5fb79 origin/master -- <paths>`). T1 to T3 passed; T1 compares the design with the repository at ab64ad2. Role implementation belongs to M9 and network acceptance to M8, which waits for M9. This record is committed after ab64ad2.

#### M9 - Ansible role implementation and container verification

Origin: dae25fe / M9
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Implement the Ansible role designed in M7 in this repository and verify, on a Rocky 8.10 container with real systemd, the parts that need neither a firewalld traffic path nor a separate client.

##### Scope

The role at `ansible/roles/atftp/`, following the M7 design and its task order: input validation, preflight, installation through the Make rules `service.setup` and `install`, device directories under `TFTPD_DIR`, firewalld rules per client network, SELinux state report, and `make service.check` as the last step. A Bash test script under `tests/` runs the role against the container and reads the results.

The firewalld tasks and the SELinux report are written here. Their behavior with a real client belongs to M8, and host-level behavior to G2.

Out of scope: starting the socket or adding boot enablement beyond what `make install` performs (D5), publishing boot files, Rocky 10.2 (D12), firewalld traffic and real client downloads (M8), device-specific acceptance (M6), capacity measurement (M5).

##### Completion Criteria

- The role exists at `ansible/roles/atftp/` and implements the seven steps of the M7 task order.
- On a Rocky 8.10 container without the service installed, the role installs it and `make service.check` prints `PASS: installed service configuration`.
- The device directories under `TFTPD_DIR` are `root:root 0755`, and after the role runs the socket is enabled by `make install` and not started.
- The role stops before any change when `tftp.socket` from the distribution package is active or enabled, and when the client network list is empty, the firewall zone is unset, or `TFTPD_PORT` is not numeric; each message names the setting.
- A second run of the role on the same container ends with `make service.check` passing and leaves the directories and firewalld rules unchanged.
- The firewalld rule check (T4) has an observed result or is recorded as moved to M8 with its reason.

##### Dependencies And Decisions

M7, D4, D5, D7, D8, D11, D12. Observed 2026-12-12: Ansible reaches the container through the `community.docker.docker` connection with Python 3.9, which the Rocky 8.10 image does not carry by default; firewalld runs inside the container. Under Python 3.9 the `dnf` and `firewalld` modules cannot import their libraries and `service_facts` omits socket units, so the role uses `dnf`, `firewall-cmd`, and `systemctl` commands.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-12, owner acceptance of this plan in session
Implementation Authorization: 2026-12-12, owner authorization of this plan in session
Superseded Plan Artifacts: none

The steps below are the accepted plan.

1. Establish the container and the connection: a Rocky 8.10 container with real systemd and no service installed, and an Ansible connection from this host to it. Closes with a successful `ansible -m ping` result.
2. Write `ansible/roles/atftp/` (defaults, input validation, preflight, installation, device directories, firewalld rules, SELinux report, final check). Closes with T1.
3. Write the Bash test script under `tests/` that builds the container, runs the role, and reads the results. Closes with T1 to T5 run through it.
4. Run T1 to T5, record the observed results, and record the checks that need a client in M8 and a host under G2.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run the role with valid inputs, then `make service.check`; read directory owner and mode and the socket state. | Rocky 8.10 privileged container, real systemd, service not installed | Check prints PASS; device directories under `TFTPD_DIR` are `root:root 0755`; socket enabled and not started. |
| T2 | Integration | Enable `tftp.socket` from the `tftp-server` package, then run the role. | Same container | The role stops before any change; `atftpd.socket` is not installed and the firewalld rules are unchanged. |
| T3 | Integration | Run the role three times: with an empty client network list, without a firewall zone, and with a non-numeric `TFTPD_PORT`. | Same container | Each run fails with the setting named in its message and changes nothing. |
| T4 | Integration | Run the role with two client networks, default port and a non-default `TFTPD_PORT`, then read the rules with `firewall-cmd`. | Same container with firewalld running | One rule per client network; with the non-default port the rule names the configured port. Moves to M8 when firewalld cannot run in the container. |
| T5 | Integration | Run the role a second time on the container of T1, then `make service.check`. | Same container | Check prints PASS; directories and firewalld rules equal those after the first run. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-12 | Rocky 8.10 privileged container, real systemd, image from `tests/role/Dockerfile` | Pass | Tree: 57c3511 plus the uncommitted role under `ansible/roles/atftp/` and `tests/role.bash`; the role fetched the repository at `master` on the target. `bash tests/role.bash`: 32 `[PASS]`, 0 `[FAIL]`, final PASS line; log stays local under `work/tmp/`. Role run exited 0; `make service.check` printed `PASS: installed service configuration`; `/srv/tftp` is `root:atftp` 755; `device1` and `device2` are `root:root` 755; `atftpd.socket` is enabled and inactive; installed options contain `--no-multicast`. |
| T2 | 2026-12-12 | Rocky 8.10 privileged container, real systemd, image from `tests/role/Dockerfile` | Pass | Tree: 57c3511 plus the uncommitted role under `ansible/roles/atftp/` and `tests/role.bash`; the role fetched the repository at `master` on the target. `bash tests/role.bash`: 32 `[PASS]`, 0 `[FAIL]`, final PASS line; log stays local under `work/tmp/`. With `tftp-server` installed and `tftp.socket` enabled, the role failed and its message names `tftp.socket`; afterwards no `atftpd.socket` unit, no checkout, and no firewalld rich rule existed. |
| T3 | 2026-12-12 | Rocky 8.10 privileged container, real systemd, image from `tests/role/Dockerfile` | Pass | Tree: 57c3511 plus the uncommitted role under `ansible/roles/atftp/` and `tests/role.bash`; the role fetched the repository at `master` on the target. `bash tests/role.bash`: 32 `[PASS]`, 0 `[FAIL]`, final PASS line; log stays local under `work/tmp/`. The three runs (empty client network list, no firewall zone, `TFTPD_PORT` `abc`) each failed with a message naming `TFTPD_CLIENT_NETWORKS`, `TFTPD_FIREWALL_ZONE`, and `TFTPD_PORT`; afterwards no checkout and no firewalld rich rule existed. |
| T4 | 2026-12-12 | Rocky 8.10 privileged container, real systemd, image from `tests/role/Dockerfile`, firewalld running | Pass | Tree: 57c3511 plus the uncommitted role under `ansible/roles/atftp/` and `tests/role.bash`; the role fetched the repository at `master` on the target. `bash tests/role.bash`: 32 `[PASS]`, 0 `[FAIL]`, final PASS line; log stays local under `work/tmp/`. Default port: the `public` zone lists two rich rules naming the `tftp` service, one per client network. `TFTPD_PORT` 6969: the permanent service `atftpd` lists `6969/udp`, two rich rules name `atftpd`, and none names `tftp`. Not observed: that the conntrack helper admits transfer ports; that belongs to M8 T3. |
| T5 | 2026-12-12 | Rocky 8.10 privileged container, real systemd, image from `tests/role/Dockerfile` | Pass | Tree: 57c3511 plus the uncommitted role under `ansible/roles/atftp/` and `tests/role.bash`; the role fetched the repository at `master` on the target. `bash tests/role.bash`: 32 `[PASS]`, 0 `[FAIL]`, final PASS line; log stays local under `work/tmp/`. The second run exited 0 and the `/srv/tftp` entries with their owner and mode, and the `public` zone rich rules, were identical before and after it. |

##### Closure Evidence

Completed 2026-12-12. Deliverables: the role at `ansible/roles/atftp/`, the container definition `tests/role/`, and the test `tests/role.bash`, landed in commit cdb3d25, which changes no file outside `ansible/`, `tests/`, and this record. Observed 2026-12-12T23:41:35Z after `git fetch`: `origin/master` is cdb3d25, and `ansible/` and `tests/` show no difference between cdb3d25 and `origin/master` (`git branch -r --contains cdb3d25`, `git diff --stat cdb3d25 origin/master -- ansible tests`). T1 to T5 passed on the tree recorded in each row, whose role and test files are the ones in cdb3d25. The role fetches `master` on the target, so each later run uses the pushed Make rules. The checks that need a client are in M8; SELinux and Rocky kernel behavior stay with G2.

#### G2 - Verification hosts and real client

Origin: dae25fe / G2
Identity History: none
Status: Complete

Condition: Provide a Rocky Linux 8.10 test host (a VM or a physical host) with firewalld and SELinux active, and a real TFTP client on a separate network path.

Responsible party: Owner (test host provisioning).
Affected work: M10; M8 no longer depends on this gate (D13).
Completion criterion: The host is reachable for installation with firewalld active, and the client reaches it across the firewalld zone.
Observed result: Two Rocky 8.10 virtual machines on one network were provided on 2026-12-12 (see M10); no real client has downloaded from them yet.
Closure evidence: Completed 2026-12-13 by owner decision D16. Observed 2026-12-13T08:36:07Z by ssh to both virtual machines: both report Rocky Linux release 8.10, kernel 4.18.0-553.el8_10.x86_64, and `getenforce` Enforcing; `firewall-cmd --state` prints `running` on the server virtual machine, where firewalld was installed because the base image has none (D14). Not established by this gate: a real client reaching the server across the firewalld zone, which M10 T2 verifies.

#### M8 - Ansible role network acceptance on containers

Origin: dae25fe / M8
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Verify the firewalld rules that the role from M9 creates, with real TFTP clients on separate Docker networks against a Rocky 8.10 server container.

##### Scope

One server container with the role applied, a client container on the first of two Docker networks, which is inside `TFTPD_CLIENT_NETWORKS`, and a client container on the second, which is outside it. The server container is attached to both networks. The client is the `atftp` program built by the same Make rules. The default port and a non-default `TFTPD_PORT` are both exercised.

Out of scope: the SELinux report and Rocky kernel behavior, which need a Rocky host (G2, D13), writing the role and its container checks (M9), starting the socket or adding boot enablement beyond what `make install` performs (D5), publishing boot files, Rocky 10.2 (D12), device-specific acceptance (M6), capacity measurement (M5).

##### Completion Criteria

- A client inside `TFTPD_CLIENT_NETWORKS` downloads a published file through the firewalld rule, and the downloaded file is byte-identical to the published file.
- A client outside `TFTPD_CLIENT_NETWORKS` does not receive the file.
- With a non-default `TFTPD_PORT`, the same two results hold, and whether the conntrack helper loads in the Docker host kernel is recorded.

##### Dependencies And Decisions

M9, D4, D5, D7, D8, D12, D13. On 2026-12-12 the owner chose container clients in place of a test host (D13); the host acceptance that remains is under G2.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-12, owner acceptance of this plan in session
Implementation Authorization: 2026-12-12, owner authorization of this plan in session
Superseded Plan Artifacts: none

1. Add the server container, the two Docker networks, and the two client containers to a test script under `tests/`. Closes with a successful container start and a recorded client address on each network.
2. Run T1 to T3 through that script against the role from M9.
3. Record the observed results, including the helper outcome, and leave host acceptance to G2.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Network integration | Publish a file under a device directory, apply the role with the client container's network as `TFTPD_CLIENT_NETWORKS`, and download the file with the `atftp` client. | Rocky 8.10 server container with firewalld running; client container on a separate Docker network | The downloaded file is byte-identical to the published file (`cmp`). |
| T2 | Network integration | Download the same file from a client container on a network that is not in `TFTPD_CLIENT_NETWORKS`; then stop firewalld on the server and download again, start firewalld, confirm the rules are restored, and download a third time. | Same server; client container on the second Docker network | Refused with firewalld running, received with firewalld stopped (byte-identical), refused again after firewalld starts. |
| T3 | Network integration | Set `TFTPD_PORT` to a non-default value, apply the role, and repeat T1 and the refusal of T2 (without the firewalld stop and start). | Same containers | The T1 download and the T2 refusal repeat on the configured port; the helper outcome is recorded. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-12 | Rocky 8.10 server container with firewalld running, listed client on its own Docker network | Pass | `bash tests/role-network.bash`: 18 `[PASS]`, 0 `[FAIL]`, final PASS line; log stays local under `work/tmp/`. Tree: 57c3511 plus the uncommitted role and test. The client containers received addresses 192.0.2.4 (listed) and 198.51.100.4 (unlisted). The listed client downloaded `device1/probe.txt` with the `atftp` built by the Make rules; 53 bytes, byte-identical by `cmp` to the fixture, whose SHA-256 is dab531fb7b895fb11378bbc067ed7fbff271eb4c29d83227ea03c0652cbfbb6a. |
| T2 | 2026-12-12 | Same server; client on a second Docker network outside `TFTPD_CLIENT_NETWORKS` | Pass | Same run as T1 (18 `[PASS]`, 0 `[FAIL]`), including the control. With firewalld running the unlisted client exited non-zero and received no file; with firewalld stopped on the same server it downloaded the file, byte-identical to the published file; after firewalld started again the rules were restored and the same client was refused. The refusal is attributed to firewalld. |
| T3 | 2026-12-12 | Server container with `TFTPD_PORT` 6969, same two client containers | Pass | Listed client downloaded the same file on port 6969, byte-identical by `cmp`; unlisted client received nothing. The firewalld stop and start control was run on the default port only. Helper outcome: firewalld lists the helper `atftpd` and the service `atftpd` (6969/udp, helper `atftpd`); `nf_conntrack_tftp` is loaded in the Docker host kernel (`/proc/modules`); the firewalld journal has no helper messages. |

##### Closure Evidence

Completed 2026-12-12. Deliverable: the test `tests/role-network.bash`, landed in commit cdb3d25 with the role it exercises. Observed 2026-12-12T23:41:35Z after `git fetch`: `origin/master` is cdb3d25, and `ansible/` and `tests/` show no difference between cdb3d25 and `origin/master` (`git diff --stat cdb3d25 origin/master -- ansible tests`). T1 to T3 passed in one run of 18 `[PASS]`, 0 `[FAIL]`, on the tree recorded in each row. Not established here: SELinux behavior and Rocky kernel behavior, which stay with G2, and concurrent-device capacity (M5).

#### M10 - Ansible role host acceptance on Rocky 8.10 virtual machines

Origin: dae25fe / M10
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Install the role on a Rocky 8.10 virtual machine with SELinux enforcing and firewalld active, and verify with real clients from two separate sources that the service sends a published file to a listed source, refuses an unlisted source, and keeps working after a reboot.

##### Scope

One server virtual machine and one client virtual machine on the virtual network of the provisioning host, and this host as a second client source. The client virtual machine is the listed source (its address as a single-address network) and this host is the unlisted source. The role runs from this host over SSH. The default port and a non-default `TFTPD_PORT` are both exercised, with the firewalld stop and start control of M8 T2 on the default port. The role's SELinux report is compared with `getenforce` and `ls -Zd`, the audit log is read for denials, and the server is rebooted once.

The base image has no firewalld, nftables, or iptables, so firewalld is installed and enabled on the server virtual machine before the role runs (D14).

Out of scope: making the role install firewalld, boot enablement beyond what `make install` performs (D5), Rocky 10.2 (D12), a physical or production host, U-Boot client behavior (M11), device-specific acceptance (M6), capacity measurement (M5).

##### Completion Criteria

- The role installs on the server virtual machine and `make service.check` prints `PASS: installed service configuration`; the role's reported SELinux mode and context of `TFTPD_DIR` equal `getenforce` and `ls -Zd` on the host.
- The listed client downloads a published file and the file is byte-identical; the unlisted source does not receive it; with firewalld stopped the unlisted source receives it; after firewalld starts it is refused again.
- With a non-default `TFTPD_PORT`, the same two results hold, and whether `nf_conntrack_tftp` loads in the Rocky kernel is recorded.
- With SELinux enforcing, the audit log shows no denial naming `atftpd` during the downloads; any denial is recorded as a finding.
- After a reboot, `atftpd.socket` is active, the firewalld rules persist, and the listed client downloads the file again.

##### Dependencies And Decisions

M9, M8, G2, D12, D14, D16. G2 is Complete (D16). Observed 2026-12-12 on the provided virtual machines: both run Rocky Linux 8.10 with kernel 4.18.0-553.el8_10 and SELinux Enforcing, on one network with one subnet; the base image has no firewalld, nftables, or iptables; firewalld was installed and enabled on the server virtual machine. Observed 2026-12-13: the base image has only the platform Python, and the Ansible release on this host needs Python 3.9 on the target, so `python3.9` was installed on the server virtual machine (the container image of M9 installs it the same way).

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-13, owner acceptance of this plan in session
Implementation Authorization: 2026-12-13, owner authorization of this plan in session
Superseded Plan Artifacts: none

1. Prepare the environment: firewalld on the server virtual machine (done 2026-12-12). Closes with `firewall-cmd --state` printing `running` on the server.
2. Add `tests/host.bash`, which takes the server address, the client virtual machine address, the SSH user, and this host's source address as arguments, runs the role over SSH, copies `/opt/atftp` from the server and `tests/client.bash` to the client virtual machine and to this host once the role has installed them, publishes the fixture, runs the downloads from each source, and reads the results. Addresses stay arguments and are never committed. Closes with a successful role run, a client run printing its usage on each source, and a recorded result for each check. Observed 2026-12-12: a client built on Rocky 8.10 runs on this host and prints its usage.
3. Run T1 to T5 through it, including the reboot of T5.
4. Record the observed results and the base-image facts.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run the role on the server, then `make service.check`; read directory owner and mode, socket state, firewalld rules, and the role's SELinux report against `getenforce` and `ls -Zd`. | Rocky 8.10 virtual machine, SELinux Enforcing, firewalld running | Check prints PASS; device directories `root:root 0755`; socket enabled and not started; one rule per client network; reported SELinux values equal the host's. |
| T2 | Network integration | Publish a file, start `atftpd.socket`, download from the listed client virtual machine and from the unlisted source; then stop firewalld, download from the unlisted source, start firewalld, confirm the rules, and download again. | Same server; client virtual machine and this host | Listed download byte-identical (`cmp`); unlisted refused with firewalld running, received with firewalld stopped, refused again after it starts. |
| T3 | Network integration | Set `TFTPD_PORT` to 6969, apply the role, and repeat the listed download and the unlisted refusal; read `lsmod` for `nf_conntrack_tftp`. | Same server and sources | Listed download on 6969 byte-identical; unlisted refused; the helper outcome is recorded. |
| T4 | Integration | Read the audit log for denials naming `atftpd` over the period of T2 and T3. | Same server, SELinux Enforcing | No denial naming `atftpd`; any denial is recorded with its message. |
| T5 | Integration | Reboot the server, then read the socket and firewalld rules and download from the listed client. | Same server | `atftpd.socket` active; rules unchanged; download byte-identical. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-13T09:46:15Z | Rocky 8.10 virtual machine, kernel 4.18.0-553.el8_10, SELinux Enforcing, firewalld running, interface in the public zone | Pass | Tree: f60c0eb plus the uncommitted `tests/host.bash` (third run of `tests/host.bash`, 47 `[PASS]`, 0 `[FAIL]`). Role run exit 0; `make service.check` printed `PASS: installed service configuration`; device directories `root:root 755`; socket enabled and inactive; one rich rule for the client address with service `tftp`; the role report `SELinux mode enabled enforcing` and the context `unconfined_u:object_r:var_t:s0 /srv/tftp` equal `getenforce` and `ls -Zd`. |
| T2 | 2026-12-13T09:46:15Z | Server and two sources: the client virtual machine (listed) and this host (unlisted) | Pass | Same run. The server sees this host at the `--source` address, which differs from the listed client address. Listed download byte-identical (53 bytes, `cmp`); this host refused; with firewalld stopped this host received the file; after firewalld started the rules were present and this host was refused again. |
| T3 | 2026-12-13T09:46:15Z | Same server and sources, `TFTPD_PORT` 6969 | Pass | Same run. Role run exit 0; listed download on 6969 byte-identical; this host refused. `nf_conntrack_tftp` was loaded (count 1) before the 6969 downloads and after them; the count was first read after the default-port downloads, so the run does not show which port loaded it. The log holds no firewalld helper message. After the port change the rich rule for service `tftp` stayed beside the rule for service `atftpd`. |
| T4 | 2026-12-13T09:46:15Z | Same server, SELinux Enforcing, auditd active | Pass | Same run. `ausearch -m avc,user_avc` from before the downloads printed `<no matches>`. The first run of the test (44 `[PASS]`) read no audit log: `ausearch` rejected its time format and the check passed on the error text; the test was corrected and the check now requires `no matches` or an AVC record. The second run (45 `[PASS]`) did not use its `--source` argument; the test now checks it. |
| T5 | 2026-12-13T09:46:15Z | Same server, rebooted once | Pass | Same run. After the reboot `atftpd.socket` and firewalld were active, the rich rules were identical to those before, the listed download on 6969 was byte-identical, and this host was refused. |

##### Closure Evidence

Completed 2026-12-13. Deliverable: the test `tests/host.bash`, landed in commit b977693 with this record. Observed 2026-12-13T10:07:39Z after `git fetch`: `origin/master` is b977693, and `tests/` and `ansible/` show no difference between b977693 and `origin/master` (`git branch -r --contains b977693`, `git diff --stat b977693 origin/master -- ansible tests`). T1 to T5 passed in one run of 47 `[PASS]`, 0 `[FAIL]`, on the tree recorded in each row; the earlier runs of the test (44 and 45 `[PASS]`) are not evidence, for the reasons in the T4 row. Observed in the run and not changed here: after a port change the rich rule for the service `tftp` remains beside the rule for `atftpd`; and the run does not show whether `nf_conntrack_tftp` was loaded for port 6969 or earlier. Not established here: concurrent-device capacity (M5) and U-Boot client behavior (M11). The virtual machines stay in use for M11, so the finished notice to their provider is sent when M11 ends.

#### M11 - U-Boot client emulation under QEMU

Origin: dae25fe / M11
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Run a generic U-Boot build under QEMU as the TFTP client of the service on the Rocky 8.10 server virtual machine, to observe the TFTP behavior of U-Boot itself against `atftpd` before representative devices are available.

##### Scope

A U-Boot build for a QEMU machine with no board-specific changes, started with QEMU user-mode networking so that the server sees this host as the source. The U-Boot `tftpboot` command downloads published files from the server; the loaded bytes are compared with the published file by size and hash. The download is repeated with this host omitted from and listed in `TFTPD_CLIENT_NETWORKS`, and with the default, a raised, and a reduced U-Boot block size, recording the transfer rate that U-Boot prints.

Out of scope: the board and U-Boot version of the representative devices, which replace the generic build when the owner provides them (D15); FIT signature verification, boot, and previous-image recovery (M6); a statement of device acceptance (the scope of M6 excludes client-only results); capacity measurement (M5); the server-side role (M9, M10).

##### Completion Criteria

- A U-Boot built from source boots under QEMU with a working network; the U-Boot version, the configuration, and the QEMU version are recorded.
- `tftpboot` of a published file from the server completes and the loaded bytes equal the published file.
- With this host not in `TFTPD_CLIENT_NETWORKS` the download fails and U-Boot reports a timeout; with it listed the download succeeds.
- The transfer rate that U-Boot prints for a larger file is recorded with the default, a raised, and a reduced block size, with any block size cap U-Boot reports; no pass threshold applies until the criteria of M6 are agreed.

##### Dependencies And Decisions

M10, D15, D17. Work ordering: the test targets the server virtual machine installed in M10. D17 fixes the first build to the x86 QEMU machine. Observed 2026-12-12: this host has the QEMU system emulator for x86_64 and a native compiler, and has no QEMU system emulator for aarch64, no cross compiler, and no U-Boot source. A first build on this host failed for the missing `swig`, `pyelftools`, and 32-bit `libgcc`, and no package is installed on this host, so the build runs in a container (step 1).

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-13, owner acceptance of this plan in session
Implementation Authorization: 2026-12-13, owner authorization of this plan in session
Method Revision: 2026-12-13, owner accepted the changes to T3 and T4 after the first run: T3 runs unlisted first because the role never removes rules; T4 records the rate U-Boot prints, not elapsed time read through the console, and adds a reduced block size.
Superseded Plan Artifacts: none

1. Fetch the public U-Boot source, select the QEMU x86 configuration, enable the network and hash commands (`tests/uboot-build/fragment.config`), and build in a container through `tests/uboot-build.bash`, so that no build package is installed on this host. Closes with the U-Boot version printed on the QEMU console.
2. Add `tests/uboot.bash`, which starts QEMU with the built image, feeds console commands through the serial port, and reads the output. The server address and image path are arguments. Closes with a recorded console transcript of a ping to the server.
3. Run T1 to T4 through it against the server of M10.
4. Record the observed results, and record the generic build as a pre-device check that does not replace M6.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Start the built U-Boot under QEMU with user-mode networking, read the version, and ping the server. | QEMU on this host, server virtual machine from M10 | The version prints and the ping is answered. |
| T2 | Network integration | With this host listed, run `tftpboot` for a published file and compare the loaded size and hash with the published file. | Same, role run with this host in `TFTPD_CLIENT_NETWORKS` | The download completes; size and hash equal the published file. |
| T3 | Network integration | Remove the rule of this host with `firewall-cmd`, run the role with only another address listed, and run `tftpboot`; then run the role with this host listed and run `tftpboot` twice. | Same server and QEMU client | The first run fails with a timeout and loads nothing; the second and third runs succeed. |
| T4 | Network integration | Publish a larger file and download it with the default, a raised (8192), and a reduced (512) `tftpblocksize`; record the rate U-Boot prints and any cap line. | Same | All downloads complete with equal size and hash; the rates and the cap line are recorded. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-13T10:32:53Z | QEMU client on this host, server virtual machine from M10 | Pass | Tree: a988f4b plus the uncommitted `tests/uboot.bash` (fourth run of `tests/uboot.bash`, 27 `[PASS]`, 0 `[FAIL]`; U-Boot v2026.10 built from `qemu-x86_defconfig` with `CMD_HASH` enabled and `BOOTDELAY` -1, in a Debian 13 container by hand, so the tested image was not produced by `tests/uboot-build.bash`; a later run of the script into a new directory produced a `.config` identical to that of the tested image and a `u-boot.rom` with a different SHA-256, the cause of which was not examined; QEMU 10.0.13 with user-mode networking and an e1000 device). The console printed `U-Boot 2026.10` and the server answered `ping` (`host is alive`). |
| T2 | 2026-12-13T10:32:53Z | Same, role run with this host in `TFTPD_CLIENT_NETWORKS` | Pass | Same run. `tftpboot` of `device1/probe.txt` printed `Bytes transferred = 53`; the SHA-256 of the loaded bytes, computed by U-Boot, equals that of the published file (`dab531fb…bb6a`). |
| T3 | 2026-12-13T10:32:53Z | Same server and QEMU client | Pass | Same run, in the order of the revised plan: the role first ran with only another address listed, and `tftpboot` loaded nothing and printed `Retry count exceeded` after about 57 s; then the role ran with this host listed and the download succeeded, and a repeated download succeeded. The original plan order (list, omit, list) could not run through the role, because the role adds rules and never removes the rule of a network dropped from the list (observed in the host acceptance run); the run removes the rule of this host with `firewall-cmd` before it starts. |
| T4 | 2026-12-13T10:32:53Z | Same, a 3 MiB file | Pass | Same run. All three downloads loaded 3145728 bytes with a SHA-256 equal to the published file. U-Boot printed 2.9 MiB/s with the default block size 1468; with `tftpblocksize` 8192 it printed `Capping tftp block size option to 1468 (was 8192)` and 2.9 MiB/s, because this build has no IP defragmentation; with 512 it printed 2.6 MiB/s. The rates are those U-Boot prints; the elapsed time read through the console was too coarse and is not recorded. Earlier runs of the test (25 `[PASS]`) are not evidence. |

##### Closure Evidence

Completed 2026-12-13. Deliverables: the test `tests/uboot.bash` and the build script `tests/uboot-build.bash` with `tests/uboot-build/`, landed in commit 859c968 together with the plan and results of this milestone. Observed 2026-12-13T22:55:18Z after `git fetch`: `HEAD` and `origin/master` are both 859c968 (`git rev-parse HEAD origin/master`). T1 to T4 passed in one run of 27 `[PASS]`, 0 `[FAIL]`, on the tree recorded in the T1 row; the earlier runs of the test (25 `[PASS]`) are not evidence. Observed and not changed here: this build of U-Boot has no IP defragmentation, so `tftpblocksize` 8192 is capped to 1468 and a raised block size has no effect on it; the tested image was built by hand and not by the script, and the script produced the same `.config` with a different `u-boot.rom` SHA-256, the cause of which was not examined. Not established here: behavior of the board and U-Boot version of the representative devices (D15, M6) and concurrent-device capacity (M5). The finished notice for the virtual machines of M10 and M11 has not been sent; later work may use them again.

#### M12 - Role settings for the thread limit, timeouts, and log verbosity

Origin: dae25fe / M12
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Let the Ansible role set the concurrent transfer limit, the two timeouts, and the log verbosity of the service, so that a server installed by the role can be run with the limit, timeouts, and log detail a measurement needs.

##### Scope

Four optional role settings (D22), their defaults, their input check, their write to the site configuration, and tests of the role with and without them.

Out of scope: changing the defaults of `configure/CONFIG_SITE`; changing the Make rules; the capacity measurement itself; the setting that turns uploads on and off.

##### Completion Criteria

- With none of the four settings given, the role installs the same configuration as before.
- With a value given, the `OPTIONS` line of the `atftpd.conf` that `make install` places in the install location (`INSTALL_LOCATION` of `configure/CONFIG_SITE`) carries it, as `--maxthread`, `--tftpd-timeout`, `--retry-timeout`, or `--verbose`.
- A value that is not an integer stops the role before any change, as the existing required settings do; the thread limit and the two timeouts must be at least 1, and the verbosity must be from 0 to 7, the range the atftpd manual gives. The range check skips a value equal to its default, so the default verbosity of 100 installs as before.
- The container tests of the role pass with the new settings in place.

##### Dependencies And Decisions

D22. Observed 2026-12-14 by reading the repository: no file under `ansible/` names the thread limit, a timeout, or the verbosity; `ansible/roles/atftp/tasks/install.yml` writes `TFTPD_PORT`, `TFTPD_MULTICAST`, and `TFTPD_DIR` to `CONFIG_SITE.local`; `configure/CONFIG_SITE` holds `TFTPD_TIMEOUT=300`, `RETRY_TIMEOUT=5`, `MAXTHREAD=100`, and `TFTPD_VERBOSE=100`; the atftpd manual gives the verbosity range as 0 to 7 and says the thread statistics appear at 6 or higher, so the default of 100 lies outside the documented range, and what atftpd does with it was not run. The comment in `ansible/roles/atftp/defaults/main.yml` that the role names match the Make settings does not hold for `TFTPD_DEVICE_DIRS` (it has no Make setting), `TFTPD_MAXTHREAD`, and `TFTPD_RETRY_TIMEOUT`, and is reworded in step 1. The capacity measurement measures each load point with the thread limit at or above the client count and varies the retry timeout, and it needs the server log at verbosity 6; the work that executes it is registered after that plan is accepted and depends on this row.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-14, owner acceptance of this plan in session
Implementation Authorization: 2026-12-14, owner authorization of this plan in session
Superseded Plan Artifacts: none

1. Add the four settings with their defaults to `ansible/roles/atftp/defaults/main.yml`, reword its comment on the names, and write them to `CONFIG_SITE.local` in `ansible/roles/atftp/tasks/install.yml` under the Make names of D22.
2. Add the integer check and the ranges of the completion criteria, with the exception for a value equal to its default, to the role's input check, before any change.
3. Extend the role container test with a run that sets non-default values and reads the `atftpd.conf` of the completion criteria, and a run with an invalid value that stops before any change.
4. Run the existing role container tests unchanged, and record the results.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run the role with none of the four settings and compare the `atftpd.conf` of the completion criteria with the one the role installed before this change. | Rocky 8.10 container with real systemd, as in the existing role tests | The `atftpd.conf` is the same. |
| T2 | Integration | Run the role with `TFTPD_MAXTHREAD`, `TFTPD_TIMEOUT`, `TFTPD_RETRY_TIMEOUT`, and `TFTPD_VERBOSE` (6) set to non-default values and read the `atftpd.conf` of the completion criteria. | Same | Its `OPTIONS` line carries the four values. |
| T3 | Integration | Run the role with a value that is not an integer, for each setting; with 0 for the thread limit and each timeout; and with 8 for the verbosity. | Same | The role stops before any change and names the setting. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-14T18:00:22Z | Rocky 8.10 container with real systemd, `tests/role.bash` | Pass | Tree: 94cc6a5 plus the uncommitted role and test changes of this milestone (52 `[PASS]`, 0 `[FAIL]`). The role at 94cc6a5 without the changes, run in a container the same day before the edit, installed `OPTIONS="--tftpd-timeout 300 --retry-timeout 5 --no-multicast --maxthread 100 --verbose=100 /srv/tftp"`; the run without the four settings installed the identical line. |
| T2 | 2026-12-14T18:00:22Z | Same | Pass | Same run. With `TFTPD_MAXTHREAD` 250, `TFTPD_TIMEOUT` 120, `TFTPD_RETRY_TIMEOUT` 3, `TFTPD_VERBOSE` 6 (and `TFTPD_PORT` 6969) the installed `atftpd.conf` held `OPTIONS="--tftpd-timeout 120 --retry-timeout 3 --no-multicast --maxthread 250 --verbose=6 /srv/tftp"`. Running the role again on that installed service with only `TFTPD_MAXTHREAD` changed to 300 exited zero and changed the line to `--maxthread 300`. |
| T3 | 2026-12-14T18:00:22Z | Same | Pass | Same run. A non-integer value for each of the four settings, 0 for the thread limit and each timeout, and 8 for the verbosity each failed the role with a message naming the setting; afterwards the container held no checkout and no firewalld rule. |

##### Closure Evidence

Completed 2026-12-14. Deliverables: the settings `TFTPD_MAXTHREAD`, `TFTPD_TIMEOUT`, `TFTPD_RETRY_TIMEOUT`, and `TFTPD_VERBOSE` in `ansible/roles/atftp/` (`defaults/main.yml`, `tasks/install.yml`, `tasks/validate.yml`) and the extended `tests/role.bash`, landed in commit 4658420 together with the plan acceptance and results of this milestone. Observed 2026-12-14T18:04:17Z after `git fetch`: `HEAD` and `origin/master` are both 4658420, and `git diff --name-only HEAD origin/master` lists no path. T1 to T3 passed in one run of 52 `[PASS]`, 0 `[FAIL]`, on the tree recorded in the T1 row; the earlier run of 50 `[PASS]` is not evidence. Reviewed before the commit by second-person passes on the plan and on the implementation and by one third-person pass, which also ran a reapply case in a separate container; that case is now part of `tests/role.bash`. Observed and not changed here: `docs/SERVICE.md` names the settings only by their Make names and the role settings have no usage document; the atftpd source (`tftpd.c`) cuts a verbosity above 7 to 7, so the shipped default of 100 acts as 7 (read from source, not run). Not established here: the settings on a virtual machine of the host acceptance (the test ran on a container only).

#### M13 - Boot capacity load test execution

Origin: dae25fe / M13
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Run the scenarios of `docs/CAPACITY_PLAN.md` with real atftp clients against the shipped server and keep the records of every run.

##### Scope

The client hosts and the load generator, the published stand-in files with their SHA-256, the runs of every scenario of the plan with three repeats, the per-client and per-run records of the evidence section, and a written analysis of every run that misses the 60 s pass line.

Out of scope: device acceptance (M6); changing the server or the role to pass the line; the server setting that turns uploads on and off (M14), so the upload scenario runs in its off state only; multicast (M15).

##### Completion Criteria

- Every scenario of the plan has been run 3 times, and the records of the evidence section exist for every run.
- The result of every load point against the pass rule is stated, with the first load point that misses the 60 s line, if any.
- Every run that misses the line has a written analysis of its cause from its records.

##### Dependencies And Decisions

D18, D19, D20, D21 set the measurement conditions, the completion rule, the pass rule, and the scope of the upload. The runs need client hosts and a load generator that this repository does not hold; where they come from is settled in the plan of this milestone.

Progress on 2026-12-15, plan steps 1 to 4, checked by running the real path from the operator host over SSH to a client host and the server:

- Two client virtual machines exist on the client network of the server, provided by the test virtual machine provider, and the server virtual machine and both client machines are kept for about a week from 2026-12-15, until the load tests end.
- The atftp 0.8.1 client that the server installs was copied to both client hosts. It needs only the C library, and its SHA-256 equals that of the server's copy.
- Nine stand-in files (4 for BLM, 5 for PSC) are published under `loadtest/` in the published root of the server, owned by root with mode 0644. Their SHA-256 list is in the untracked `work/loadtest/` directory of the operator host, and the server copies equal it.
- The load generator is `tests/loadgen.bash` (commit f2cf017). One client of each profile, 12 file fetches in all, ended with exit 0 and the SHA-256 of every file equal to the recorded value. Two clients on two hosts with a 1000 ms start window started 501 ms apart after the clock offsets of the client hosts (about 1.2 s and 1.5 s behind the operator host) were applied. The records of each run are in `work/loadtest/runs/`.
- Deviation from the plan: the two client hosts were added to the allowed sources of the server with two `firewall-cmd` rich rules of the form the role writes, not by applying the whole role again, which would repeat the build and the installation. The server admits TFTP only from listed sources by design, and the clients were dropped until they were listed.
- Plan step 4, checked on 2026-12-16 against the server log of the 12 staggered runs of T3: the log holds one first request (the boot script) per client, and these requests span 10 s in every run with the 10 s window and 59 to 60 s in every run with the 60 s window, at the one-second resolution of the log. Not done yet: a sample of the UDP receive buffer errors inside the namespaces of the client hosts, because the sampler of the client hosts reads the counters of the host's own namespace and not of the namespace in which the clients run. The server and client host samples (CPU, memory, atftpd threads, network bytes, and for the server the UDP receive buffer errors, once a second), the server log, and the server capture are recorded for every run of the third set of T2.
- The atftp client has no option for its source address, so the calibration gave each client its own source address by running it in its own network namespace with an ipvlan interface of the host's network card, and the other arrangement by one namespace and one address per client host (`tests/loadgen.bash` modes `ns-up`, `ns-down`, and the namespace options of `launch`). The addresses come from a separate private /26 subnet on the same network segment, because the test virtual machine provider found no free block of the needed size in the guests' own subnet. The server holds one address of the subnet, which does not survive a reboot.
- Deviation from the plan, calibration: the allowed sources of the server also hold that subnet through one `firewall-cmd` rich rule in the permanent configuration, and the server log level was set to 6 by editing the configuration file `/opt/atftp/atftpd.conf` (the original is kept beside it as `atftpd.conf.pre-calibration`), not through the role. Both stay for the later scenarios and are removed when the tests end. The temporary work directories that runs left on the client hosts are removed with them.
- Deviation from the plan, baseline and download load: on 2026-12-16 the test virtual machine provider resized the three guests, after runs at 80 and 200 clients on the server with 2 vCPU showed one-second CPU peaks up to 99% on the server, to 4 vCPU and 8 GiB for the server and 4 vCPU and 2 GiB for each client host. The server thread limit was set to 600 by editing `/opt/atftp/atftpd.conf`, so that it is above the client count of every load point as the plan requires, and the address of the subnet was added to the server again after its restart. The thread limit returns to 100 and the log level to its default when the tests end, from the saved original. The package tcpdump 4.9.3 was installed on the server for the capture and is removed with them.
- The baseline and the download load were run three times with 48 runs each. The first set (07:52 to 08:24 UTC) used `tests/loadgen.bash` with the blob hash 8d1b9c0 (commit 36ac437) and no capture. The second set (09:11 to 09:46 UTC) used the blob hash fd6c5b9 (commit 201a7d5), which adds the safeguards of commit 0f90e4c (address and row checks, cleanup after an early end, restricted characters in remote values, a lead time check, decimal reading of numbers) and the server capture; that capture lacks the last packets of every run (2 to 1574 packets, up to about 9% in the one-client runs); tcpdump was stopped right after the load in that set, and the third set, which waits first, lacks 0 to 2 packets per run. The third set (17:00 to 17:36 UTC), the evidence of T2, used the blob hash 327fe9b (commit a356e49), which waits before it stops the capture, waits for the end of the capture process, reads the packets at once, and samples the UDP receive buffer errors of the server in every run. The blob hash 1fb4989 of the next script (commit 9447937) differs from 327fe9b only in the block that stops the capture (it does not wait when there is no capture and keeps the process id when the stop fails). The first and the second set are kept for comparison, and the T2 result compares the times of the third set with those of the first set. None of the changes alters how times are taken.
- Deviation from the plan, T3: the thread limit of the server was set to 100 for the overload and recovery runs and back to 600 afterwards, by editing `/opt/atftp/atftpd.conf`; the file after the restore equals the copy saved before the change (`atftpd.conf.pre-overload`, beside it), which is removed when the tests end. The upload scenario needed a change of `tests/loadgen.bash` (the option `--upload yes`, which makes each PSC send a register file of 33 lines named by its client number after its last download, and records the answer of the server as `refused`, `accepted`, or `error` in one extra row); the staggered start and the overload runs used the blob hash 1fb4989 and the upload runs the blob hash 1ab81ee, which differs from 1fb4989 only in that option. One third-person pass by the session itself reviewed that change and found nothing above the floor.
- Not done yet, T3: the `error` answer of the new option, which no run produced, and the upload option together with one namespace per client (`each` mode), which no run used. Outside the scope of M13: the uploads in their on state, and with them the `accepted` answer; those runs need the setting of M14 and belong to M18. What the PSC names its file is decided with the setting of M14; how the file held by the server is compared with the file sent (the plan asks for the SHA-256 of both when uploads are on) is decided in the plan of M18.
- Six third-person passes reviewed the script and its results before the upload option was added: four delegated and two by the session itself. The first reviewed 8d1b9c0 and recomputed the first set from the raw records; the second and the third reviewed the fixes of commit 0f90e4c; the fourth reviewed the capture code of fd6c5b9 and the second set and found the missing packets; the fifth recomputed the third set with another tool and compared the recorded SHA-256 with the list of the published files; the sixth checked the script 1fb4989 and found nothing above the floor. The blob 327fe9b and the third set were checked by the fifth pass, and 1fb4989 only by the sixth, which ran it once with the capture on 80 clients and once without the capture on 40 clients.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-15, owner acceptance of this plan in session
Implementation Authorization: 2026-12-15, owner authorization of this plan in session
Superseded Plan Artifacts: none

1. Client hosts. Two virtual machines on the client network of the server, provided by the test virtual machine provider, run the clients. After the calibration, more hosts are requested only when one host cannot run a load point. The extra IPv4 addresses that the calibration scenario needs are chosen from candidates the provider confirms as unused by any guest or reservation, and are added by the operator over SSH before a run that needs them, because they do not survive a reboot. Verification: each host reaches the server, and before such a run each host holds the confirmed extra addresses on its interface.
2. Stand-in files. The published files have the names by role and the sizes of each profile. Their SHA-256 is recorded in the untracked `work/` directory of the operator host before the first run. Verification: the recorded SHA-256 equals that of the file in the published root of the server.
3. Load generator. A new Bash script under `tests/` runs real atftp clients on a client host, one process per client, and writes the records of the evidence section for each client. Its name is approved before it is written. Verification: one client of each profile downloads its stand-in files and the SHA-256 of each file equals the value recorded in step 2.
4. Start of a run. The operator host sends one common start time to every client host over SSH. Each client waits until that time before its first request. For the staggered start, the script spreads the client start times evenly over the window the scenario names. Every run records the clock difference between the client hosts and the operator host. Verification: the first request of each client in the server log falls within the spread the run records.
5. Records. At the end of a run the records of every client host and the server records of the evidence section are copied to the untracked `work/` directory of the operator host, under the run name of the plan. They are not committed. Verification: each run has every record the evidence section names.
6. Order. The calibration runs first and fixes the arrangement of the later scenarios. The baseline and the download load at the 7 load points follow, then the staggered start, the upload in its off state, the overload with recovery, and the option variation. Each run is made 3 times. Verification: every scenario of the plan has a run for each input it names, 3 times each, and each run has its records.
7. Results. For each load point the result against the pass rule is written into this detail, with no host names, addresses, or per-client records. Every run that misses the 60 s line gets its written analysis from its records. Verification: the completion criteria above are met.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run the calibration scenario of the plan. | Server and client hosts as in the plan | The arrangement for the later scenarios is chosen from the measured difference. |
| T2 | Integration | Run the baseline scenario and the download load scenario at every load point. | Same | Each run has its records, and the result against the pass rule is stated. |
| T3 | Integration | Run the staggered start, upload off, overload and recovery, and option variation scenarios, and write the analysis of every run that misses the 60 s pass line. | Same | Each run has its records, and every miss has its written analysis. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-16T04:52:14Z to 2026-12-16T04:57:47Z | The server virtual machine and two client virtual machines on one network segment, the atftp 0.8.1 client of the server, `tests/loadgen.bash`, log level 6, 3 repeats | Pass | 12 runs, PSC profile with the firmware update off, at 10 and 30 clients, one address per client host against one address per client, with 3 repeats each, started together. No failed client in any run. The slowest client took 0.41 to 0.50 s at 10 clients and 1.08 to 1.14 s at 30 clients. The two arrangements differ in the mean slowest time by 0.023 s at 10 clients and 0.014 s at 30 clients, and in the mean median by 0.014 s and 0.011 s. The spread of the 3 repeats of one arrangement is 0.014 to 0.060 s, and every difference is within the spread of each arrangement; the closest case is the median at 10 clients, 0.014 s against 0.014 s. The server log shows 2 source addresses in the first arrangement and as many as clients in the second, and a separate port for every transfer. The arrangement of one address per client host is used in the later scenarios. The records are in the untracked `work/loadtest/runs/calibration/`. |
| T2 | 2026-12-16T17:00:34Z to 2026-12-16T17:36:25Z (two earlier sets of the same 48 runs ran 2026-12-16T07:52:15Z to 08:24:41Z without the capture, and 09:11:40Z to 09:46:15Z with a capture that lacks its last packets) | The server virtual machine (4 vCPU, 8 GiB, thread limit 600, log level 6, tcpdump capture of the UDP traffic) and two client virtual machines (4 vCPU, 2 GiB each) on one network segment, the atftp 0.8.1 client of the server, `tests/loadgen.bash` with blob hash 327fe9b (commit a356e49), one namespace and address per client host, all clients of a run started together | Pass | 48 runs with 3 repeats each: the baseline of one client per profile (9 runs), the mixed profile at 10, 30, 80, 200, 360, 400, and 500 clients (21 runs), and each single profile at 80 and 400 clients (18 runs). No failed client in any run; every file of every client equals its recorded SHA-256, also when compared with the list of the published files. Every run has its client records, the server log, the samples of the server and the client hosts (with the UDP receive buffer errors of the server), and the capture of the server; the kernel dropped no packet of the capture, tcpdump left 0 to 2 packets per run unread, and the largest capture holds 6.5 million packets. The slowest client took 15.68 s at most (mixed profile at 500 clients), against the 60 s pass line, so no load point up to 500 clients misses the line. Slowest client, mixed profile, over the 3 repeats: 10 clients 0.37 to 0.40 s; 30: 0.81 to 1.05 s; 80: 1.94 to 2.04 s; 200: 5.14 to 9.26 s; 360: 10.72 to 12.43 s; 400: 9.19 to 13.47 s; 500: 13.73 to 15.68 s. One client alone: BLM 0.27 to 0.31 s, PSC with the firmware update off 0.21 to 0.22 s, PSC with the update on 0.25 to 0.31 s. Single profiles at 400 clients: BLM 10.93 to 12.89 s, PSC off 8.31 to 10.64 s, PSC on 10.62 to 13.92 s; at 80 clients 1.74 to 2.81 s. The server sent 1.82 GB in a mixed run at 200 clients, 3.66 GB at 400, and 4.59 GB at 500, and atftpd ran up to 501 threads, the main thread included, at 500 clients. The client retransmission timeout of 5 s was hit 0 times up to 80 clients and 6 times at 200 clients; in the 3 mixed runs together 449 times at 360 clients, 483 at 400, and 657 at 500, and 402 to 581 times in the 3 runs of each single profile at 400 clients; 3051 retries in all 48 runs, none on a first file. In each of the 48 runs the count of UDP receive buffer errors of the server rose by exactly the number of retries of that run; which socket overflowed is not determined. In the seconds with transfers, in the runs at 360 clients and more, the server CPU averaged 68 to 86% with 4 to 9 seconds above 90% per run. Compared with the first set (no capture, slowest overall 12.29 s), the slowest times are close at 10 to 80 clients (within about 0.1 s), overlap at 360 clients, and are higher at 200 clients (5.14 to 9.26 s against 4.28 to 4.54 s, with the 6 retries), at 400 clients (up to 13.47 s against 11.06 s), and at 500 clients (13.73 to 15.68 s against 11.41 to 12.29 s); the capture on the server may cause this and was not tested alone. The records are in the untracked `work/loadtest/runs/t2-capture2/`, and the earlier sets are in `t2/` and `t2-capture/` of the same directory. |
| T3 | 2026-12-16T18:55:10Z to 2026-12-16T19:10:10Z (staggered start), 19:33:01Z to 19:43:26Z (overload and recovery), 22:08:00Z to 22:12:21Z (upload off) | The server and client virtual machines of T2; the staggered start and the overload runs used `tests/loadgen.bash` with blob hash 1fb4989 (commit 9447937), the upload runs blob hash 1ab81ee; mixed profile, one namespace and address per client host, with the server capture; thread limit 600, and 100 in the overload runs | Pass | 30 runs, 3 repeats each: the staggered start (12 runs), the overload with recovery (12 runs), and the upload in its off state (6 runs). No failed client in any run; every downloaded file equals its recorded SHA-256, rows equal the planned rows, the kernel dropped no packet of the capture, and tcpdump left 0 or 1 packets per run unread. Pass rule met in all 30 runs; the slowest client took 17.75 s at most (overload, 400 clients). Staggered start, mixed profile, slowest and median client time from the first request of that client over the 3 repeats, with the retries and the largest thread count of atftpd in the server samples: 80 clients over 10 s, 0.29 to 0.32 s and 0.24 s, 0 retries, 3 to 4 threads; 80 over 60 s, 0.32 to 0.34 s and 0.23 s, 0 retries, 2 threads; 400 over 10 s, 1.97 to 4.64 s and 1.07 to 2.33 s, 0 retries, 64 to 100 threads; 400 over 60 s, 0.29 to 0.30 s and 0.23 to 0.24 s, 0 retries, 3 threads. The first requests of the clients, from the client records with the clock offsets applied, spread over 9.9 to 10.1 s and 59.2 to 59.9 s; the log of the server shows 10 s and 59 to 60 s at its resolution of one second. With all clients started together (T2) the slowest client took 1.94 to 2.04 s at 80 clients and 9.19 to 13.47 s at 400 clients with 483 retries. Overload and recovery, thread limit 100, mixed profile, clients started together: 200 clients, slowest 7.49 to 7.56 s, median 4.51 to 4.73 s, 100 retries in each run, 99 to 101 threads at most; 400 clients, slowest 17.23 to 17.75 s, median 9.84 to 10.16 s, 600 retries in each run, 101 threads at most. The server did not queue the clients beyond the limit: it logged `Maximum number of threads reached: 100`, and the client repeated the request after its 5 s retransmission timeout; at 400 clients, in each of the 3 runs, 100 clients took up to 5 s, 100 took 5 to 10 s, 100 took 10 to 15 s, and 100 took more than 15 s. In each of the 6 runs the retries equal the number of those log messages plus the rise of the UDP receive buffer errors of the server (200 clients: 68 + 32, 100 + 0, 100 + 0; 400 clients: 350 + 250, 360 + 240, 341 + 259); which socket overflowed is not determined. After each overload run the service was active with its main thread only and the memory available was at its usual level; the 80 clients that followed took 1.80 to 2.72 s at the slowest and 1.64 to 2.57 s at the median, with 0 retries and no stuck transfer. Upload in its off state, mixed profile, every PSC trying the write request after its last download (76 PSC of 80 clients, 380 of 400): all 228 write requests of the 80-client runs and all 1140 of the 400-client runs were refused with `Access violation`, none was accepted, and the server created no file (the server log holds as many refused write requests as were sent in the run checked, 380 of 380). The answer came after 5 to 6 ms (median) and at most 24 ms at 80 clients; at 400 clients the median was 18 to 37 ms and the largest 363 ms, 983 ms, and 5024 ms (3 requests of that run were repeated after the 5 s timeout). Each PSC ended its boot after the refusal; the downloads took 2.05 to 2.43 s at the slowest at 80 clients and 10.42 to 11.32 s at 400 clients, inside the range of T2 at 400 clients (9.19 to 13.47 s). The register dump a PSC sends at the end of its boot is lost while uploads are off. The option variation was not run: the plan applies it around the first load point that misses the 60 s line, and no run of T2 or T3 missed it, so no run has a written analysis of a miss. Uploads on were not run, because the setting that turns them on does not exist (M14). The rows of the upload requests share the file of the client records with the downloads, are marked by a file name that begins with `upload:`, and carry a non-zero exit status when refused, so they are left out of every count of failed clients and of client times above. The records are in the untracked `work/loadtest/runs/`. |

##### Closure Evidence

Completed 2026-12-16. Deliverables: the load generator `tests/loadgen.bash`, whose last change landed in commit 532733f, and the results of T1 to T3 in this record, landed in commit a9ca381 and before. Observed 2026-12-17T05:43:33Z after `git fetch`: `HEAD` and `origin/master` are both a9ca381 (`git rev-parse HEAD origin/master`). T1 to T3 passed. No load point up to 500 clients misses the 60 s pass line; the slowest client of all runs of T2 and T3 took 17.75 s, at 400 clients with the thread limit of 100.

Decisions 2026-12-16: the option variation counts as covered without a run, because the plan applies it only around a load point that misses the pass line and none did. The 12 calibration runs (T1) are accepted without a packet capture on the server and without the samples of the server CPU, memory, thread count, and network bytes, which the evidence section of the plan names for every run and which the load generator did not yet record; the choice of the arrangement rests on the client times and the server log of these runs, which exist. The runs with uploads on belong to M18.

Not established here: the behavior of real devices (M6); which UDP socket of the server overflowed in the runs with receive buffer errors; the UDP receive buffer errors inside the namespaces of the client hosts, which no run sampled; the `error` answer of the upload option, which no run produced; and the upload option together with one namespace per client (`each` mode), which no run used. State read on 2026-12-22 (2026-12-21 PST): the role runs of M16 set `/opt/atftp/atftpd.conf` back to the content of `atftpd.conf.pre-calibration` and `TFTPD_UPLOAD` to 0, and the address of the test subnet is no longer on the server; the other items of the list below were not removed. The finished notice sent to the test virtual machine provider on that date, with no further use stated, covers the server, one of the two client hosts of these runs, and the unlisted client machine of M16. It does not cover the second client host, which still holds the copied atftp client and its 3 `loadgen.*` directories; that host needs its own notice, after its files are copied. The list below is what the runs of M13 and M18 left; when a machine is used again, what is still on it is removed first. On the server: the settings in `/opt/atftp/atftpd.conf`, by restoring `atftpd.conf.pre-calibration` and then stopping `atftpd.service` when it is running, because the service reads the file only when it starts and the socket starts it again at the next request; the copies `atftpd.conf.pre-calibration` and `atftpd.conf.pre-overload`; the rich rules for the two client hosts and for the test subnet; the address of the test subnet; the package tcpdump; and the stand-in files under `loadtest/`. On the client hosts: the copied atftp client `/opt/atftp/bin/atftp`, and under `/var/tmp` the `loadgen.*` directories (6 on one host and 3 on the other on 2026-12-16) and the three `uploadtest*` entries on one host. The runs with uploads on (M18) added on the server: the setting `TFTPD_UPLOAD` 1 with the upload directory `upload` (the role settings, written to `configure/CONFIG_SITE.local` of the role checkout, which the role run of 2026-12-19 installed at the pushed `master`), the directory `upload` below the published root with the files the runs left in it, and the former role checkout, renamed `atftp-env.old-<timestamp>` beside the new one under `/opt/src`; all of them are removed with the test machines.

#### M14 - Upload on and off server setting

Origin: dae25fe / M14
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Add a server setting that turns the upload of a small file on and off, with the shipped service staying download-only by default.

##### Scope

The name of the setting, the restriction on what a write request may create or overwrite, the name a PSC gives its uploaded file, its place in the Make configuration and in the Ansible role, and tests of the off and the on state.

Out of scope: the capacity measurement (M13, and M18 with uploads on); device acceptance (M6); changing the default, which stays off.

##### Completion Criteria

- With the setting off, the service refuses a write request as it does today.
- With the setting on, a write request can create or overwrite only the files the restriction allows, and published boot files cannot be written.
- The name of the setting and the write restriction are fixed in the plan of this milestone and agree with the published-tree policy of M3, under which no file has a group or other write bit.

##### Dependencies And Decisions

D21 puts the upload a PSC performs at the end of its boot inside the measurement and keeps the on and off setting as separate work. M18 measures the uploads with this setting on.

Read from the atftpd 0.8.1 source (`tftpd_file.c`, not run): the program has no option that turns write requests off. It puts the published root before the requested name, refuses a name that contains `/../`, and opens the file with `fopen(filename, "w")`, which creates the file or empties an existing one and follows a symlink. It sets no limit on the size of a received file. What a write request can change is therefore decided only by what the service account may write.

Observed on 2026-12-17, before the change of this milestone: uploads are refused by two things together, the `ReadOnlyPaths` of the service unit for the published root, and the ownership of the tree, in which the service account can create no file. `bin/check-service.bash` rejects a unit that carries `ReadWritePaths`.

Decided on 2026-12-17 (D23 to D26):

- D23. Uploads go to one directory directly below the published root, owned by the service account with mode `0755`, and nowhere else. It must lie below the published root, because the program writes only there. This is an exception to D9 and D10 for that one directory and the files in it: they are not owned by `root`. No group or other write bit is added.
- D24. The settings are `TFTPD_UPLOAD` (0 or 1, default 0) and `TFTPD_UPLOAD_DIR` (a plain directory name, default `upload`), in the Make configuration and in the role under the same names.
- D25. A PSC sends its file as `<TFTPD_UPLOAD_DIR>/<name>`. The server cannot prescribe the name. The name a real PSC uses, by its own address according to `docs/CAPACITY_PLAN.md`, is confirmed with the device owners (G1) and does not block this milestone.
- D26. Known limits with uploads on, recorded and not removed here: every admitted client can fill the file system of the upload directory, can overwrite the file of another client, and can download any uploaded file, because the directory lies in the published root. A separate file system for the directory is not required by this milestone.

Not established before implementation: whether `ReadWritePaths` for one directory takes effect below a `ReadOnlyPaths` root in the systemd of Rocky 8.10 and of Rocky 10.2. T2 shows it for Rocky 8.10; if it does not hold there, the plan is revised before any further step. T6 shows it for Rocky 10.2 after the push; a failure there is handled as step 7 of the plan says.

Decision 2026-12-17: the checks run by hand use Rocky 8.10 only. The cases added to `tests/service.bash` also run in GitHub Actions on Rocky 8.10 and on Rocky 10.2, in the two workflows that already run that test at every push, and both runs must pass (T6). The role is not run on Rocky 10.2 here.

Not established by this milestone: the on state on a host with SELinux in enforcing mode. The containers of T1 to T6 run without SELinux, and the role only reports the SELinux state. The server virtual machine of M13 runs SELinux in enforcing mode, so the first upload of M18 on such a host shows whether the write is permitted; until then the on state on such a host is unverified.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-17, owner acceptance of this plan in session
Implementation Authorization: 2026-12-17, owner authorization of this plan in session
Superseded Plan Artifacts: none

1. Settings. `configure/CONFIG_SITE` gains `TFTPD_UPLOAD=0` and `TFTPD_UPLOAD_DIR=upload`. Verification: with the defaults, the generated `atftpd.conf` and both units equal those generated from commit bfed3c6 (T1).
2. Service unit. `site-template/systemd/atftpd.service.in` and the rule `conf.systemd0` of `configure/RULES_SYSTEMD`: with `TFTPD_UPLOAD=1` the generated unit carries one line `ReadWritePaths=<TFTPD_DIR>/<TFTPD_UPLOAD_DIR>`, and with 0 it carries none. `ReadOnlyPaths` for the published root and every other protection stay as they are. Verification: T1 and T2.
3. Directory. `service.setup` of `configure/RULES_INSTALL`: with `TFTPD_UPLOAD=1` it creates the upload directory, owned by the service user and group with mode `0755`, and refuses a path that is a symlink. With 0 it creates nothing and leaves an existing upload directory and its files unchanged; the unit without `ReadWritePaths` then refuses every write. Verification: T1 and T2.
4. Checks. `service.check` and `bin/check-service.bash`: with `TFTPD_UPLOAD=1` the installed and the live unit must carry exactly that one `ReadWritePaths` value, and the upload directory must have the ownership and mode of step 3. With 0 the present rule stays: any `ReadWritePaths` fails the check. `BindPaths`, `TemporaryFileSystem`, `RootDirectory`, and `RootImage` stay prohibited in both states. Verification: T4.
5. Role. `ansible/roles/atftp/`: `TFTPD_UPLOAD` and `TFTPD_UPLOAD_DIR` in `defaults/main.yml`; in `tasks/validate.yml` a value of 0 or 1, and a plain name of the form the device directories use that is not one of `TFTPD_DEVICE_DIRS`; in `tasks/install.yml` both written to `configure/CONFIG_SITE.local`. The role fetches the Make rules from the pushed `master` on the target, so its run with `TFTPD_UPLOAD` 1 works only after steps 1 to 4 are pushed. Verification: T5, run after that push.
6. Tests. `tests/service.bash`, which already checks that an upload is refused, gains the cases of T2 and T3, and `tests/role.bash` those of T5. For the on state `tests/service.bash` changes the installation through the Make rules only, with `TFTPD_UPLOAD=1` in `configure/CONFIG_SITE.local` and `make install`, never by editing an installed file, and it returns the installation to the default settings the same way before it ends. The workflows `rocky8.yml` and `rocky10.yml` already run `tests/service.bash` and need no change. Verification: the tests fail on a tree without steps 2 to 5 and pass with them, and T6.
7. Order. Steps 1 to 6 are made, the role change of step 5 included, and T1 to T4 pass on the working tree first; that change is then committed and pushed; T5 and T6 run after the push. A failure of T5 or T6 is corrected by a further change, and the checks it touches are run again. The documents of step 8 are changed and reviewed before the milestone closes, in that change or in a later one.
8. Documents. `docs/SERVICE.md`: the two settings and the service profile with the one permitted `ReadWritePaths`. `docs/PERMISSIONS.md`: the upload directory in the ownership table, the exception in the publication rules, the inspection commands with that directory left out of the ownership check, and the known limits above. `docs/ARCHITECTURE.md`: the sentences that say uploads are prohibited. `docs/VERIFICATION.md`: the row of `tests/service.bash`. Verification: a second-person pass on the changed pages.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Install with the default settings, send a write request for a new name and for a published file, and compare the generated `atftpd.conf` and units with those generated from commit bfed3c6, which holds none of the changes of steps 1 to 6. | Rocky 8.10 container with real systemd, `tests/service.bash`, real atftp client | Both requests are refused, no file is created or changed, and the generated files are the same. |
| T2 | Integration | Install with `TFTPD_UPLOAD=1`, send a file to the upload directory, send it again with other content, and download it. | Same | The file is stored whole and owned by the service account, the second request replaces it, and the downloaded bytes equal those sent last. |
| T3 | Integration | With `TFTPD_UPLOAD=1`, send a write request for a published boot file, for a new name outside the upload directory, and for a name that leaves the upload directory through `/../`. | Same | Each request is refused, the boot file is unchanged, and no file is created. |
| T4 | Integration | Run `service.check` with `TFTPD_UPLOAD` 0 and 1; then, with each value, add a `ReadWritePaths` line the setting does not allow and run it again. | Same | The check passes on the unchanged installation in both states and fails on each added line. |
| T5 | Integration | Run the role with `TFTPD_UPLOAD` 1 and a non-default `TFTPD_UPLOAD_DIR`; with a value other than 0 or 1; and with a directory name that is not plain or that equals a device directory. | Rocky 8.10 container with real systemd, `tests/role.bash`, after steps 1 to 4 are on the pushed `master`, from which the role fetches the Make rules | The first run installs the unit line and the directory of the settings and an upload to it succeeds; each other run stops before any change and names the setting. |
| T6 | Integration | Push the change and read the runs of the Rocky 8.10 and the Rocky 10.2 workflow, which run `tests/service.bash` with the cases of T1 to T3. | GitHub Actions, containers of Rocky 8.10 and Rocky 10.2 with real systemd | Both runs pass, and their logs show the new cases as run and passed. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-17T19:14:19Z, 2026-12-17T21:53:35Z | Rocky 8.10 container with real systemd (systemd 239-82.el8_10.21), image built from `.github/ci/Dockerfile` on the working tree above commit 6a003f0 | Pass | `tests/service.bash`, 60 of 60 checks in the run of 21:53:35Z: with the default settings a write request for a new name and for a published file is refused, no file is created, and the published bytes are unchanged. `make conf.properties conf.systemd` in a tree extracted from commit bfed3c6 and in the working tree gives the same bytes for `atftpd.conf`, `atftpd.bash`, `atftpd.service`, and `atftpd.socket` (`cmp`). |
| T2 | 2026-12-17T21:53:35Z | Same | Pass | Same run: with `TFTPD_UPLOAD=1` set in `configure/CONFIG_SITE.local` and `make install`, the unit carries `ReadWritePaths` for the upload directory alone, the directory is owned by the service account with mode `755`, a file sent to it is stored whole with mode `644` and that owner, a second request replaces it, and the download returns the bytes sent last. In that state `make service.check`, run by the test with the server running, passes and names the upload directory as the only writable path. `ReadWritePaths` for one directory takes effect below the `ReadOnlyPaths` root on this systemd. |
| T3 | 2026-12-17T19:14:19Z, 2026-12-17T21:53:35Z | Same | Pass | Same run: with uploads on, a write request for a published file, for a published file with mode `666`, for a new name outside the upload directory, and for a name that leaves the upload directory through `/../` is refused; the published bytes are unchanged and no file is created. After the return to the default settings a write request to the retained upload directory is refused and the stored file is unchanged. In the runs of 19:14:19Z on a tree without steps 2 to 4, without the template line, and without the creation of the directory, the test fails at an on-state check: at the check of the unit line on the first two trees and at the check of the directory on the third. |
| T4 | 2026-12-17T21:53:38Z, 2026-12-17T21:54:04Z, 2026-12-17T21:54:11Z | Same | Pass | Off state, at 21:53:38Z: `tests/installation.bash`, 100 of 100 checks, in which `make service.check` passes on the default installation and fails on a `ReadWritePaths` line in the installed unit and in a drop-in. On state, run by hand with `make service.check` at 21:54:04Z: it passes with the service idle and with the server running, and fails when the installed line names another path, when a second `ReadWritePaths` line is added, when a drop-in adds a second path, and when a drop-in adds `BindPaths`. It passes again after the return to the default settings with the upload directory retained. Run by hand at 21:54:11Z: a server started without the writable mount, through a drop-in that empties `ReadWritePaths` and is then removed, fails the check until the service is restarted; with the upload directory removed the check fails, and the service fails to start with status 226 (`NAMESPACE`) until `make service.setup` creates the directory again. |
| T5 | 2026-12-18T16:13:33Z to 2026-12-18T16:19:13Z (2026-12-18 08:13 to 08:19 PST) | Rocky 8.10 containers with real systemd, image `atftp-role-base:8.10` built from `tests/role`, ansible-core 2.19.11 with community.docker 4.7.0 on the operator host, `tests/role.bash` at commit 96b863a, which was also the pushed `master` | Pass | `tests/role.bash`, 64 of 64 checks, exit status 0. With `TFTPD_UPLOAD` 1 and `TFTPD_UPLOAD_DIR` `incoming` the run exits zero, the installed unit carries `ReadWritePaths=/srv/tftp/incoming`, the directory is `atftp:atftp` with mode `755`, and a file sent to `incoming/probe` by the installed client equals its source (`cmp`). With `TFTPD_UPLOAD` 2 the run fails and the message names `TFTPD_UPLOAD`; with `TFTPD_UPLOAD_DIR` `a/b`, `.hidden`, and `device1` each run fails and the message names `TFTPD_UPLOAD_DIR`; after these runs the container holds no checkout and no firewalld rule. |
| T6 | 2026-12-18T09:43:54Z (2026-12-18 01:43 PST), 2026-12-18T09:43:38Z (2026-12-18 01:43 PST) | GitHub Actions, containers of Rocky 8.10 and Rocky 10.2 with real systemd, on the push of commit 96b863a | Pass | Run 50268751495 of the Rocky 8.10 workflow and run 50268751478 of the Rocky 10.2 workflow both end with success. Each log shows `tests/service.bash` with 61 of 61 checks, among them the on-state cases of T2 and T3 by name, and `tests/installation.bash` with 100 of 100 checks. The check names equal those of a run on the operator host except for one: at commit 96b863a the check of the wait for systemd stands inside the loop and counts once for each time systemd is seen not yet ready, which gives 61 in these runs and 60 where the test starts later. A later change places that check after the loop, where it counts once in every run. |

##### Closure Evidence

Completed 2026-12-19 (2026-12-18 PST). Deliverables: the settings, the unit line, the upload directory, the checks, the role settings, and the tests of steps 1 to 6, landed in commit 74105cb; the readiness check of `tests/service.bash` placed after its wait loop, commit 98c8ac1; the documents of step 8, commit 1e6b5b5; and the results of T1 to T6 in this record, commits 96b863a and 078ba29. Observed 2026-12-19T02:01:50Z (2026-12-18 18:01 PST) after `git fetch`: `HEAD` and `origin/master` are both 1e6b5b5 (`git rev-parse HEAD origin/master`). T1 to T6 passed.

On the push of commit 1e6b5b5, run 50412696538 of the Rocky 8.10 workflow and run 50412696543 of the Rocky 10.2 workflow end with success, each with `tests/service.bash` at 61 of 61 checks and `tests/installation.bash` at 100 of 100, and run 50412696546 builds and deploys the operator manual with the changed pages. The statements of the changed pages about the restart after a change of `TFTPD_UPLOAD`, the ownership and modes, and the inspection commands were observed on a Rocky 8.10 container on 2026-12-18 at 16:42Z and 16:48Z (08:42 and 08:48 PST). The second-person passes on the changed pages ended with no finding that changes a reader's result.

Not established here: the on state on a host with SELinux in enforcing mode, which the first upload of M18 shows; the role on Rocky 10.2; a change of `TFTPD_UPLOAD_DIR` on a running server, which no run made; and the name a real PSC gives its file (D25, G1).

#### M18 - Boot capacity load test with uploads on

Origin: dae25fe / M18
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Run the PSC upload scenario of `docs/CAPACITY_PLAN.md` with uploads on, after the server setting of M14 exists.

##### Scope

The mixed profile at 80 and 400 clients with 3 repeats each, every PSC uploading its register file after its last download to a server that has uploads turned on by the setting of M14; the records of the evidence section of the plan for every run, with the SHA-256 of the file the server holds beside that of the file the client sent; the result against the pass rule; a written analysis of every run that misses the 60 s pass line; and the change of `tests/loadgen.bash` that the comparison of the uploaded files needs.

Out of scope: the setting itself and its write restriction (M14); the scenarios with uploads off (M13); device acceptance (M6).

##### Completion Criteria

- The 6 runs have been made with uploads on, and the records of the evidence section exist for every run.
- For every PSC of every run, it is stated whether the server holds the uploaded file whole with the SHA-256 of the file sent; a PSC without such a file counts as a failed client (D19).
- The result against the pass rule is stated for both client counts, with the time of a PSC ending at the end of its upload (D19), beside the result with uploads off of M13.
- Every run that misses the 60 s line has a written analysis of its cause from its records.

##### Dependencies And Decisions

Depends on M14, which provides the setting and decides the write restriction and the name of the uploaded file. D19, D20, and D21 set the completion rule, the pass rule, and the place of the upload in the measurement. Added by decision of 2026-12-16, because the scope of M13 holds the off state only.

The runs need a server and client hosts as in M13. The virtual machines of M13 are kept for about a week from 2026-12-15, until 2026-12-22T02:00:00Z (2026-12-21 18:00 PST); runs after that need hosts again.

Read on 2026-12-19 from `tests/loadgen.bash` at commit 6719452 (not run): with `--upload yes` a PSC sends its file to `<published directory>/register-dump-<index>.txt`, which the server of M14 refuses because the name lies outside the upload directory; the script records the SHA-256 of the file sent and the answer of the server, and no SHA-256 of the file the server holds; and the content of the file depends on the client index only, so a file left by an earlier run has the SHA-256 of the file of a later run.

Proposed with this draft on 2026-12-19; each stands when the plan is accepted:

- The setting is turned on on the server by a run of the role with `TFTPD_UPLOAD` 1, the path that T5 of M14 verified on a host without a checkout, with every other setting of the server as the M13 runs had it, given as role settings.
- A PSC sends its file as `<TFTPD_UPLOAD_DIR>/register-dump-<index>.txt`. The client index names the file, because with one address for each client host the addresses of the clients are not distinct.
- When the first upload on the server, which runs SELinux in enforcing mode, is refused, the work stops there and the refusal is reported with its records. No SELinux setting is changed under this plan.

The server of M13 was installed by the Ansible role. M13 then added the rich rules for the two client hosts and for the test subnet, and changed the settings in `atftpd.conf`, outside the role (see its record). A run of the role writes `atftpd.conf` again from the role settings.

Read on 2026-12-19 from `ansible/roles/atftp/tasks/` at commit 6719452 (not run): the role adds a rich rule that is missing, with `--permanent`, and removes none; when it adds one it reloads firewalld, which drops a rule that is not permanent; and it creates the device directories and changes no other entry below the published root. The record of M13 does not say whether the rich rules for the two client hosts are permanent.

Not established before the runs: by a run, that the role keeps the rich rules and the stand-in files that M13 added outside the role; and whether SELinux in enforcing mode permits the write. The role reports the SELinux mode and the context of the published root (`var_t` in the record of M10) and no domain of the server process. Step 1 reads the domain and the permanent rules before any other work, and T2 shows the rest.

Progress on 2026-12-19, step 1, read over SSH from the operator host at 2026-12-19T11:07Z (2026-12-19 03:07 PST), nothing changed except one download of a stand-in file from a client host (exit 0), which started the server process:

- SELinux is Enforcing. The program file `/opt/atftp/sbin/atftpd` has the type `bin_t` and the published root `var_t`. No `atftpd` process ran before the download. The process the download started runs in the domain `unconfined_service_t`, which is not a confined domain, and `ausearch -m avc -ts recent` found no AVC record.
- The permanent and the active rich rules are the same six rules in the zone `public` (interface `eth0`): the two client hosts, the test subnet, and two other sources, each as `service name="tftp" accept`, and one more rule for one of those two other sources with `service name="atftpd"`. All have the form the role writes except that one, which belongs to neither a client host nor the test subnet. The allowed sources of step 3 are the five sources of the `tftp` rules.
- The role checkout on the server is at commit e08ec2e (2026-12-12) with an untracked `configure/CONFIG_SITE.local` that holds `TFTPD_PORT=69`, `TFTPD_MULTICAST=0`, and `TFTPD_DIR=/srv/tftp` only; the two timeouts therefore have the Make defaults, 300 and 5.
- `atftpd.conf` holds `--tftpd-timeout 300 --retry-timeout 5 --no-multicast --maxthread 600 --verbose=6 /srv/tftp`. It differs from the checkout settings in no value other than the thread limit and the log level.
- Directly below the published root are `device1`, `device2`, and `loadtest`; `loadtest` holds the nine stand-in files (4 under `blm`, 5 under `psc`), owned by root with mode 0644. The file system of the published root has 17 GB free.

No condition of step 1 that stops the work was found.

Progress on 2026-12-19, steps 2 to 4:

- Step 2 is done in `tests/loadgen.bash` (blob hash d488706, not yet committed): the options `--upload-dir NAME` and `--server-root DIR`, the mode `uploads --dir DIR`, the run name in the first line of the file, and the file `<run>.server.uploads.tsv` that `launch` stores with `--server-ssh` and `--upload-dir`. `shellcheck` reports nothing. The mode `uploads` does not take a missing directory as an empty one: it stops with `Cannot read directory`.
- Step 3 was run from 2026-12-19T11:12Z (2026-12-19 03:12 PST), when no `atftpd` process ran. Deviation: the old role checkout was renamed beside the new one, not removed, because the rules of the operator host allow a removal outside the repository only on the approval of that deletion in the turn; it holds nothing the role needs and goes with the test machines. The role then ran from the operator host with `tests/role/playbook.yml` and these settings: `TFTPD_UPLOAD` 1, `TFTPD_UPLOAD_DIR` `upload`, thread limit 600, log level 6, timeouts 300 and 5, port 69, root `/srv/tftp`, zone `public`, the five allowed sources read in step 1 and the device directories `device1` and `device2`. It ended with `failed=0` (ok=34, changed=6, skipped=4) and added no rich rule and reloaded no firewall. `make sd_restart` ran after it. Read afterwards: the new checkout is at 494d9c4, the pushed `master`; `configure/CONFIG_SITE.local` holds the nine settings; `atftpd.conf` equals the one of step 1; the unit carries `ReadWritePaths=/srv/tftp/upload`; `make service.check` prints both PASS lines; `/srv/tftp/upload` is `atftp:atftp` with mode 0755 and the type `var_t`; the six rich rules are the same in the permanent and the active configuration; and the stand-in files are in place.
- Step 4 ran on 2026-12-19T11:13:53Z (2026-12-19 03:13 PST) with the arrangement of the M13 runs (two client hosts, one namespace and address per host, the server capture and samples) as the run `upload-mixed-10-rehearsal`. The upload rows are in T2 below. The AVC search of the server for the time since 03:00 PST found no record.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-19
Implementation Authorization: 2026-12-19
Superseded Plan Artifacts: none

1. Server state. Before any other step, read, without a change: the SELinux mode, the SELinux domain of the `atftpd` process, which one download of a stand-in file starts when the service is idle, and the context of its program file and of the published root; the permanent and the active rich rules, each in full, and the zone that holds them; the commit of the role checkout on the server (`/opt/src/atftp-env` by default) and the role settings in its `configure/CONFIG_SITE.local`; the settings of `atftpd.conf`; the directories directly below the published root; the stand-in files; and the free space of the file system that holds the published root. A server process in a confined domain is reported before step 2, and the work waits for a decision. The allowed sources of step 3 are the sources of the permanent rich rules that have the form the role writes (`source address`, `service name="tftp"`, `accept`), so that the role adds no rule and does not reload firewalld. A rich rule for a client host or for the test subnet that is not permanent or has another form is reported before step 3, and the work waits for a decision, because a role run that adds a rule reloads firewalld and drops every rule that is not permanent. The state read here is compared with the state after the role run of step 3.
2. Load generator. `tests/loadgen.bash` gains the option `--upload-dir NAME`: with it a PSC sends its file as `NAME/register-dump-<index>.txt`, and without it the name stays as it is, which the server refuses. The first line of the file carries the run name, so that the file of one run differs from that of every other run. A mode `uploads` prints the SHA-256 of every `register-dump-*.txt` in a given directory; `launch` with `--server-ssh` and `--upload-dir` runs it on the server after the run and stores the output as `<run>.server.uploads.tsv`, with the published root given by `--server-root`, default `/srv/tftp`. Verification: T1.
3. Setting. Remove the role checkout from the server, then run the role with `TFTPD_UPLOAD` 1 and with every other role setting at the value read in step 1: the port, the published root, and the two timeouts from `configure/CONFIG_SITE.local`; the firewall zone and the allowed sources from the rich rules; the device directories from the directories directly below the published root other than `loadtest`; and the thread limit and the log level from `atftpd.conf` as M13 left it, which its record gives as 600 and 6. A setting of `atftpd.conf` other than the thread limit and the log level that differs from `configure/CONFIG_SITE.local` is reported before the run, and the work waits for a decision. The role is run while no `atftpd` process runs on the server (the process ends after its idle timeout), and after the role run `make sd_restart` is run in the new checkout, as `docs/SERVICE.md` requires after a change of `TFTPD_UPLOAD`: `make install` does not restart a running server, which keeps its read-only mount until it ends. The checkout is removed because the role does not move an existing checkout to another commit (`update: false` in `tasks/install.yml`), and the checkout of M13 holds no rule for the upload setting; without it the role fetches the pushed `master`, builds it, and installs it. Nothing in the old checkout is needed after step 1: the role writes `configure/CONFIG_SITE.local` and the build again. Decision 2026-12-19: the old checkout is removed, not kept. Verification: the new checkout is at the pushed `master`, the installed unit carries `ReadWritePaths` for the upload directory, `make service.check` on the server passes and names the upload directory as the only writable path, the rich rules and the stand-in files read in step 1 are in place, and T2.
4. Rehearsal. One run of the mixed profile at 10 clients with `--upload yes --upload-dir upload`, on the arrangement of the M13 runs. It shows whether SELinux permits the write and whether every record of step 2 is produced. A refused upload stops the work as proposed above. Verification: T2.
5. Runs. The mixed profile at 80 and 400 clients, 3 repeats each, named `upload-mixed-<clients>-uploadon-<repeat>`, with the capture and the server samples as in the upload runs of M13. Verification: T3.
6. Result. A script apart from the load generator computes from the records of each run: for every PSC, whether its upload row says `accepted` and the server holds its file with the SHA-256 of the file sent; the failed clients, a PSC without such a file among them (D19); and the time of every client, that of a PSC from its first read request to the end of its upload. The result against the pass rule is written into this record beside that of the `uploadoff` runs of M13, with an analysis of every run that misses the 60 s line.
7. Documents. `docs/CAPACITY_PLAN.md`: the sentences that call the server setting separate work whose name is not yet decided, and the PSC upload scenario, name the setting of M14 and the upload directory. Verification: a second-person pass on the changed sentences.
8. After the runs. The server stays as the runs left it. The upload directory, its files, and the role settings of step 3 are added to the list of test settings in the Closure Evidence of M13 that is removed with the test machines.

Size: one read of the server state; one change of `tests/loadgen.bash`; T1 with one run in each state and one changed copy; one rehearsal run; 6 runs; no rerun of a run that has its records.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run `tests/loadgen.bash client` with `--upload yes --upload-dir upload` against a server installed with `TFTPD_UPLOAD=1`, then the `uploads` mode on its upload directory; run the same against a server with the default settings; and run a changed copy that sends to the published directory against the server with uploads on. | Rocky 8.10 container with real systemd, the installed server and client, mixed profile at 20 clients. The published files are the nine stand-in files of M13, copied from the untracked `work/loadtest/files` of the operator host into `loadtest/` of the published root, with `work/loadtest/standin.sha256` as the `--expected` list; where that directory is absent, files of any content under the names the profiles of `tests/loadgen.bash` use, with a list made by `sha256sum`. | With uploads on every PSC row says `accepted` and the `uploads` output holds, for every PSC, the SHA-256 of the file sent. With the default settings every PSC row says `refused` and the output is empty. The changed copy gives `refused` for every PSC, so the comparison fails. |
| T2 | Integration | After the role run of step 3, run `make service.check` on the server and one run of the mixed profile at 10 clients with uploads on. | The server virtual machine of M13 with SELinux in enforcing mode and the setting of M14 turned on, the client hosts and the arrangement of the M13 runs | The check passes, every download equals its published file, every PSC row says `accepted`, and `<run>.server.uploads.tsv` holds the SHA-256 of the file sent for every PSC. |
| T3 | Integration | Run the upload scenario of the plan with uploads on, at 80 and 400 clients of the mixed profile, 3 repeats each, and compare every uploaded file on the server with the file sent. | Same | Each run has its records, every PSC has its uploaded file whole on the server, the result against the pass rule is stated, and every miss has its written analysis. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-19T11:09Z to 11:11Z (2026-12-19 03:09 to 03:11 PST) | Rocky 8.10 privileged container with real systemd, image built from the tree of the upload setting (the server and client installed by `make install`), the nine stand-in files of M13 in `loadtest/` with `standin.sha256` as the expected list, `tests/loadgen.bash` with blob hash d488706 (the change of step 2, not yet committed), mixed profile at 20 clients (1 BLM, 19 PSC, 118 rows) | Pass | With the default settings (no `ReadWritePaths`) all 19 upload rows say `refused`. With `TFTPD_UPLOAD=1` set, `make install`, `make sd_restart`, and `make service.check` (PASS; the unit carries `ReadWritePaths=/srv/tftp/upload`) all 19 say `accepted`, and the `uploads` mode on the upload directory holds for each of the 19 PSC the SHA-256 of the file that PSC sent (19 of 19 equal). The changed copy, which sends to the published directory, gets `refused` for all 19 and 0 of 19 PSC satisfy the comparison. In every run all 99 download rows match the expected SHA-256 (no row with `match` other than `yes`) and the run names in the first line make the files of two runs differ (0 of 19 equal between the runs). Deviation from the expected result: with the default settings the upload directory does not exist, so `uploads` stops with `Cannot read directory`; the check of the empty output was made on an empty directory created for it, and the final comparison line of that state printed `0 of 0` because the driver read an empty list, while the 19 rows say `refused`. The log stays local under `work/tmp/`. |
| T2 | 2026-12-19T11:13:53Z to 11:14Z (2026-12-19 03:13 to 03:14 PST) | The server virtual machine of M13 (SELinux Enforcing, the process in the domain `unconfined_service_t`) with the setting turned on by the role run of step 3 at the pushed master 494d9c4, the two client hosts of M13, one namespace and address per client host, `tests/loadgen.bash` with blob hash d488706, run `upload-mixed-10-rehearsal` (mixed profile, 10 clients, `--upload yes --upload-dir upload`, capture and samples on) | Pass | `make service.check` on the server prints both PASS lines. The run has 58 rows (4 BLM rows and 54 PSC rows, each PSC with its upload row); all 49 download rows match the expected SHA-256 and all 9 upload rows say `accepted`; `upload-mixed-10-rehearsal.server.uploads.tsv` holds 9 lines, and the pair of name and SHA-256 equals the pair of the file sent for every one of the 9 PSC (0 differences from a comparison of the sorted lists). The longest download took 320 ms and the longest upload 3 ms. The capture of the server shows 132023 packets and 0 dropped by the kernel. The audit log of the server has no AVC record since 03:00 PST, so SELinux in enforcing mode permitted the write. The records stay local under `work/loadtest/runs/`. |
| T3 | 2026-12-19T11:16:18Z to 11:21Z (2026-12-19 03:16 to 03:21 PST) | The server virtual machine of M13 (4 vCPU, 8 GiB, thread limit 600, log level 6, SELinux Enforcing, `TFTPD_UPLOAD` 1 through the role run of step 3 at the pushed master 494d9c4, tcpdump capture of the UDP traffic) and the two client virtual machines, one namespace and address per client host, `tests/loadgen.bash` with blob hash d488706 (the change of step 2, not yet committed; tree 494d9c4), mixed profile, `--upload yes --upload-dir upload` | Pass | 6 runs `upload-mixed-<clients>-uploadon-<repeat>`, 3 repeats at 80 and at 400 clients. A script apart from the load generator (Perl, kept local under `work/tmp/`; it stops on a changed server hash and on a missing server file when it runs on changed copies of the rehearsal records) read the client rows of both hosts and the files the server holds. In all 6 runs no client failed: every download equals its expected SHA-256, the rows equal the planned rows, every PSC upload row says `accepted`, and the server holds, for each of the 76 PSC (80 clients) and 380 PSC (400 clients), a file whose SHA-256 equals that of the file the PSC sent. The pass rule is met: the slowest client, a PSC measured to the end of its upload, took 2.26, 2.02, and 2.45 s at 80 clients and 10.62, 11.19, and 10.57 s at 400 clients, against the pass line of 60 s; the medians are 2.06, 1.86, 2.23 s and 9.65, 9.15, 9.32 s. With uploads off (the 6 `uploadoff` runs of M13, from their records by the same method, downloads only) the slowest client took 2.43, 2.05, and 2.15 s at 80 clients and 11.32, 10.42, and 10.70 s at 400 clients, with medians 2.27, 1.81, 1.94 s and 8.54, 7.07, 8.05 s. The longest upload took 17, 36, and 19 ms at 80 clients and 487, 271, and 5069 ms at 400 clients; the cause of the 5069 ms is not examined. The largest thread count of `atftpd` in the server samples is 81 at 80 clients and 374, 383, and 220 at 400 clients, below the limit of 600, and the log holds no message of the thread limit. The UDP receive buffer errors of the server rose by 0 in each run at 80 clients and by 38, 162, and 221 at 400 clients. The capture shows 0 packets dropped by the kernel in every run. The audit log of the server holds no AVC record since 03:00 PST, and after the runs the upload directory holds 380 files, owned by `atftp:atftp` with mode 0644. The second and third run at 80 clients found, besides their own 76 files, the 304 files of the preceding 400-client run with other run names in their first line; the script reads only the names of the indexes of the run it judges. No run misses the 60 s line, so no written analysis is due. The records stay local under `work/loadtest/runs/m18/`. |

##### Closure Evidence

Completed 2026-12-19. Deliverables: the options `--upload-dir` and `--server-root` and the mode `uploads` of `tests/loadgen.bash`, the sentences of `docs/CAPACITY_PLAN.md` that name the upload setting and its write restriction, and the progress and the results of T1 to T3 in this record, all landed in commit 6020b7a. Observed 2026-12-19T20:10Z (2026-12-19 12:10 PST) after `git fetch`: `HEAD` and `origin/master` are both 6020b7a (`git rev-parse HEAD origin/master`), and the blob of `tests/loadgen.bash` at that commit is d488706, the blob that the runs of T1 to T3 used. T1 to T3 passed.

On the push of commit 6020b7a, run 50533839379 of the Rocky 8.10 workflow and run 50533839364 of the Rocky 10.2 workflow end with success, and run 50533839387 builds and deploys the operator manual. The second-person passes on the changed sentences of `docs/CAPACITY_PLAN.md` and on the progress and result text of this record, made before that commit, ended with no finding that changes a reader's result: the first pass found two defects in the entry point, which were corrected, and the repeat found none.

Result: with uploads on, no client failed in the 6 runs of T3, every PSC upload was accepted, and the server held a file with the SHA-256 of the file each PSC sent. The slowest client took 2.26, 2.02, and 2.45 s at 80 clients and 10.62, 11.19, and 10.57 s at 400 clients, against the pass line of 60 s, and no run came near it, so no written analysis is due. SELinux in enforcing mode permitted the write, with no AVC record.

Not established here: the cause of the longest upload, 5069 ms in the third run at 400 clients; the behavior of real devices (M6); the role on Rocky 10.2 with uploads on; and the `error` answer of the upload option and the `each` mode, which no run used. The test settings that these runs added to the machines are listed in the Closure Evidence of M13.

#### M15 - Multicast boot evaluation

Origin: dae25fe / M15
Identity History: none
GitHub Issue: none
Status: Conditional

##### Summary

Evaluate whether multicast boot is worth adding to the download service. It stays off by default (D3).

##### Scope

Whether the devices and the network support multicast boot, and the effect it would have on simultaneous boots.

Out of scope: any change to the shipped service while the condition below is not observed.

##### Completion Criteria

- The condition below has been observed, and a written evaluation states whether multicast boot is adopted.

##### Dependencies And Decisions

Condition: support for multicast boot in the devices and the network is established. Until it is observed, the row stays Conditional; an explicit decision may then defer or retire it.

##### Implementation Plan

Plan Status: draft
Plan Acceptance: none
Implementation Authorization: none
Superseded Plan Artifacts: none

To be written after the condition is observed.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Evaluation | Check device and network support for multicast boot. | Devices and network | Support is stated as present or absent. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | Not run | Devices and network | Pending | The condition is not observed. |

##### Closure Evidence

None.

#### G3 - Device addresses for the allowed sources

Origin: dae25fe / G3
Identity History: none
Status: Complete

Condition: The controls network owner names the record from which the addresses of the TFTP boot clients are taken at configuration time, and the device types and zones that form the boot set. Only the PSC and BLM device families boot from this service; the other controller families listed in the same records are not boot clients.

Responsible party: The controls network owner.
Affected work: M16. The device counts also bear on the load points and the mixed ratio of `docs/CAPACITY_PLAN.md`, which are not blocked by this gate.
Completion criterion: The record, the device types, and the zones are named, and the addresses of that record can be read when the allowed-source setting is configured for production.
Observed result: Open on 2026-12-15. The candidate records are the planned addresses of the network plan, the assigned addresses of the network registry, and the DHCP reservations generated from that registry. The device counts of the network records and of the facility layout data differ, and the difference is not explained. The facility layout data hold no device address.
On 2026-12-21 the controls network owner answered, and the answers are recorded here as stated. The record is the rows of the network registry whose status is `active`; the DHCP reservations are generated from it, and the network plan can run ahead of it. The PSC and BLM boot clients are the active rows whose host name matches the naming rule of the PSC family or of the BLM family; the network owner gave both rules by message on that date. The rules are not stored in any file yet; they are taken from the network owner again when M16 starts and are then kept in the site configuration. A row with another status is not taken. A new device family or host name prefix needs a change of the rule. The registry has no subnet, VLAN, or zone column; the network of an address is found in the network summary of the network plan. The device set is the best current set and is not final, because some devices are registered in the asset system and some are not. The network owner did not say whether this accounts for the difference in device counts noted above, so that difference stays unexplained. The counts are read again when the setting is written. The registry is read in place on the host that holds it and is not copied to another host. The addresses go into the site configuration when the setting is written, and not into this repository. Device types and zones other than PSC and BLM were not named by the network owner. On 2026-12-21 the owner of this register decided that PSC and BLM are the whole set (D27), so the confirmation of the network owner is not needed to close this gate. On 2026-12-21 the active PSC and BLM rows selected by the two rules were counted in place, with no address printed, and the count matches the one the network owner gave. Whether the allowed-source list holds single addresses or subnets is not decided.
Closure evidence: Completed 2026-12-21 by owner decision D27. The record, the host name selection of the PSC and BLM rows, and the in-place read access are given by the controls network owner (see the observed result). Observed 2026-12-21 by reading the registry in place: the active rows selected by the two rules were counted and no address was printed. No list of zones is named: the registry has no zone column, the network of an address is found in the network summary of the network plan, and D27 accepts the PSC and BLM rows as the whole set of device types and zones. Not established by this gate: the final device set and counts, which M16 reads again when the setting is written, the cause of the difference in device counts, and whether the list holds single addresses or subnets.

#### M16 - Allowed sources for the production devices

Origin: dae25fe / M16
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Configure the allowed sources of the server for the production boot clients, from the record that G3 names, so that every PSC and BLM boot client is admitted and no other source is.

##### Scope

The values of `TFTPD_CLIENT_NETWORKS` for the production server, taken from the named record at configuration time; the application of the role with them; the check that a listed device is served and an unlisted source is refused; and the option of `tests/host.bash` that takes the list from a file, with the read of the baseline, the two assertions of the zone rules, the option that names a client virtual machine as the unlisted source, and the check of the precondition on that source (D30, D32, D34, D35, D38).

The place of the upload directory inside a device directory, in the Make rules, the service check, and the role, is also in scope (D43).

Out of scope: any other change to the role, and a change to the firewall design (M7, M9); device acceptance with real devices (M6); the capacity measurement (M13), whose client hosts are listed for the test server only; a change of the role so that it removes the firewall rules of sources that are not in the list (M20).

##### Completion Criteria

- `TFTPD_CLIENT_NETWORKS` holds the address of every boot client of the named record and no other address.
- The firewall zone of the target host holds a rule of this service for each address of the list and for no other address.
- With the role applied, a listed source downloads a published file whole, and a source not listed is refused.
- The list is taken from the record at configuration time, not from earlier counts, and the commit or version of the record that was read is noted.
- `tests/host.bash` takes the list from a file, and a run without that option behaves as before (T3).
- `tests/host.bash` checks the rules of the zone against the list and a baseline (A1, A2), and each assertion is seen failing on a scratch copy of the script (M-1, M-2, C-1). The precondition check is seen ending a run as Incomplete on a server whose zone holds a rule of the tftp or of the atftpd service for the unlisted source (C-2, C-3).
- After the series the zone of the server virtual machine equals its state before the series (D39).

##### Dependencies And Decisions

Depends on G3, which became Complete on 2026-12-21 (D27); the row resumed as Not started. The host name rules that select the PSC and BLM rows are not stored in any file; at the start of this work they are requested from the controls network owner, together with the confirmation of the device set (D27), and are then kept in the site configuration. The list names single addresses. A subnet is listed only when the owner accepts that it also admits the other devices on that network, which is a security decision of the owner.

The target host is chosen when the role is applied, and the plan does not depend on which host it is (D28); T1 runs on that host and T2 on the virtual machines. The firewall part of the role is not changed: it only adds rules, so the zone is read and any rule of this service for an address not in the list is removed by hand (D29). Making the role remove such rules is the work M20.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-21, owner acceptance of this revised plan (D38 to D40) in session
Implementation Authorization: 2026-12-21, owner authorization of this revised plan in session
Superseded Plan Artifacts: The plan accepted and authorized on 2026-12-21 before the revision of D34 to D37, and the plan accepted and authorized on 2026-12-21 with D34 to D37 before the revision of D38 to D40.

1. Request from the controls network owner the host name rules of the PSC family and of the BLM family, and the confirmation of the device set (D27), with the number of PSC devices and of BLM devices that it expects. Done when both rules and both numbers are in hand, and the rules are in the site configuration, which is the set of files kept outside this repository (D31).
2. Read the active rows of the network registry in place and read-only, and select the PSC and BLM rows with the two rules. Write no address to this repository or to a report. Write two YAML variables files in the site configuration (D31): `atftp-production.yml` with `TFTPD_CLIENT_NETWORKS` (the list of single addresses), and `atftp-site.yml` with the overrides of D42 and `TFTPD_FIREWALL_ZONE`, whose value is the active zone that holds the interface the boot clients reach, read on the target host with `firewall-cmd --get-active-zones`. Done when both files exist, and the SHA-256 of the registry file, the read date, and the number of addresses, without the addresses, are noted in the Closure Evidence of this work.
3. On the target host, read the permanent rich rules of the zone `TFTPD_FIREWALL_ZONE` and remove by hand each rule of this service for an address not in the list (D29) with `firewall-cmd --permanent --zone=<zone> --remove-rich-rule=<rule>`, then run `firewall-cmd --reload`, so that the permanent configuration no longer holds the rule. Done when the zone holds no rule of this service for an address outside the list.
4. Write a minimal playbook in the site configuration (a play for the target host with `become: true` and the role `atftp`) and apply it from this host with `ANSIBLE_ROLES_PATH=<repository>/ansible/roles ansible-playbook <playbook> -i <target>, -u <user> --become -K -e @<site configuration>/atftp-production.yml -e @<site configuration>/atftp-site.yml` (D31). Both files are given: without the second one the role has no zone and no override of D42. On a target host that already has this service, two commands run there first: `sudo systemctl stop atftpd.socket atftpd.service`, because the check at the end of the role fails while a server from before the run is running, and `sudo git -C /opt/src/atftp-env pull --ff-only`, because the role keeps an existing checkout as it is. The role does not start the service: after the run, `sudo systemctl start atftpd.socket` starts it on the target host. Done when the run ends without failure and the socket is active.
5. Add to `tests/host.bash` the option `--networks-file <file>`, which adds the single addresses of the file to the list that the script builds from the client address (D30); the read of the baseline before the first role run; and the assertions A1 and A2 of the check design in the Test Plan (D32). Add the option `--unlisted-client <address>`, which names a client virtual machine as the unlisted source in place of this host (D34), the precondition check P1, which looks for the rules of the tftp and of the atftpd service (D35, D38), and the print of the SHA-256 of the script at its start (D35). This step is done: it is committed in `fc092be`, except the atftpd rules of P1 (D38) and the separate reading of the expected addresses of A1 and A2, which are committed in the commits that follow it. Three third-person passes reviewed the script in this step, each with nothing above the floor: the first for the change of `fc092be` (D36), the second for the atftpd rules of P1 (D40), and the third for the separate reading of the expected addresses, which D40 did not name because the change came later. Done when `bash -n` and ShellCheck pass on the script and a third-person pass of each change finds nothing above the floor (D36, D40).
6. Read the zone of the server, permanent and running, and keep the reading as its starting state (D39). The unlisted client virtual machine is a client virtual machine other than the listed one for which the starting reading holds a rule of the tftp service and a rule of the atftpd service; C-3 needs both. Run C-2 on the virtual machines; it changes no rule. Then remove the rule of the tftp service for the unlisted client virtual machine from the zone of the server, permanent and running, leave its atftpd rule, read the zone to confirm, and run C-3 (D37, D38). Then remove its atftpd rule the same way and read the zone to confirm (D37, D38). Run T3 and T2 with that client virtual machine as the unlisted source. When both pass, run M-1, M-2, and C-1 on scratch copies of the script, then T1 on the target host. After the last run on the virtual machines, which does not wait for T1 on the target host, and whenever the series is abandoned, restore the removed rules, remove every rule that is not in the starting reading, which are the rules that the runs added for the addresses of the file and for the listed client virtual machine and the rule that C-1 adds, and read the zone, permanent and running; the zone equals the starting state (D39). Done when the results of T1 to T3 are in Verification Results and those of M-1, M-2, C-1, C-2, and C-3 are in the Closure Evidence.
7. Let `TFTPD_UPLOAD_DIR` name a directory inside a device directory (D43): the name rule and the creation of a missing device directory as `root:root` `0755` in `configure/RULES_INSTALL`, the check of the owner of that directory in `service.check`, the path rule of `bin/check-service.bash`, the validation of the role, the cases of T4 and T5, and the pages `docs/SERVICE.md`, `docs/PERMISSIONS.md`, `docs/GLOSSARY.md`, and `docs/VERIFICATION.md`. The owner ordered this step and its simulation on 2026-12-22 (2026-12-21 PST). Done when T4 to T6 pass and a second-person pass of the pages finds nothing above the floor.

The server, the listed client, and the unlisted client virtual machine were extended to 2026-12-23T02:00:00Z (2026-12-22 18:00 PST), and the runs of step 6 on them ended before that time. A later run needs new virtual machines or a new start of these.

The runs of step 6 on the virtual machines were done on 2026-12-22 (2026-12-21 PST), and the zone was restored after them. T2, M-1, M-2, and C-1 each used their own file of documentation addresses, as many as the production list holds, and no address is in two files. The role never removes a rule (D29), so with one shared file the rules that T2 left would have satisfied A1 in M-1 and M-2, and the mutations would not have been seen.

Step 1 is done. The controls network owner sent both rules and both numbers again, read from the registry at 2026-12-22T05:34Z (2026-12-21 21:34 PST); D27 settles the device set. They are in `boot-client-selection.yml` of the site configuration (D45), and T1 is judged against those numbers.

Step 2 is done. The registry was read in place and read-only at 2026-12-22T05:36Z (2026-12-21 21:36 PST); its SHA-256 is `47a90f8da8db4e11dbfc5e470f3d80a99195d772df8b1fa03c203c2d69514a05`, the same as that of the read of the network owner. The numbers of selected PSC and BLM rows equal the numbers of step 1, and no address occurs twice. `atftp-production.yml` holds `TFTPD_CLIENT_NETWORKS`, and `atftp-site.yml` holds `TFTPD_FIREWALL_ZONE`, set to the only active zone that the owner read on the target host on 2026-12-22. The number of addresses is kept in the site configuration and not here, because this repository is public.

The target host was prepared by the owner on 2026-12-22, and the owner pasted the output of each read. It runs Rocky Linux 8.10 with firewalld active and SELinux disabled. It ran the TFTP server of the distribution, and the whole zone was open for the `tftp` service. The server package was removed; after that nothing listened on UDP port 69, and the zone listed no `tftp` service, permanent or running. Step 3 is done: the zone held no permanent rich rule, so there was none to remove.

The role needs three things of the target host that the plan does not name. Python 3.8 or later, because ansible-core 2.19 does not run its modules on the Python 3.6 of Rocky Linux 8.10; Python 3.9 is installed there. Access to GitHub through `sudo`, because the role runs through `sudo`, which can drop the proxy variables of the account; on the target host the direct access timed out, and the playbook passes the proxy of the site configuration to the role. A look at the packages that the role would upgrade, because the installation of the build packages can also upgrade `glibc` and `bash`; the owner installed these packages by hand on 2026-12-24, before the role run.

Step 4 is done. The owner applied `playbook.yml` of the site configuration, with the overrides of D42 in `atftp-site.yml`, to the target host between 2026-12-24T23:22Z and 23:56Z (15:22 and 15:56 PST) from another machine that reaches the host; the role came from a fresh clone at `913113b`. The run ended with no failed and no unreachable host. The PSC boot files were then copied from the published directory of the earlier server to `/srv/tftp/psc`, and the link `/srv/tftp/psc_boot.scr`, the name that the devices request, was made to the boot script that stores no register dump, as on the earlier server. The comparison with the earlier directory showed only the upload directory as a difference, and the inspection commands of `docs/PERMISSIONS.md` printed nothing. The socket was started and was active before 2026-12-25T00:12Z (2026-12-24 16:12 PST). The earlier directory stays as it is. The BLM directory is empty: no BLM boot file was in the earlier directory. The setup files of the PSC hold two boot scripts. The one that the DHCP configuration names stores no register dump; the other one stores it below `psc/`, which the service refuses. Which of the two the production devices run, and whether the dump is needed, is a question that was sent to the PSC owner; the answer is awaited. If a dump is stored, its owner has to change the path to that of D42; until then the dump is lost; in the simulation U-Boot printed a warning and the script went on.

The answer of the PSC owner about the register dump holds up nothing here. Uploads stay on (D42); if no dump is needed, the owner decides whether to turn them off.

Step 7 of the plan is done: T4 to T6 passed, and the last second-person pass of the pages, on 2026-12-22, found nothing above the floor. The plan accepted on 2026-12-21 (D34 to D37) was revised again (D38 to D40); the owner accepted the revision and authorized its implementation on 2026-12-21.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Read the registry again in place, select the active rows with the two rules, and compare the result with `TFTPD_CLIENT_NETWORKS` of the variables file and with the permanent rich rules of the zone (`firewall-cmd --permanent --zone=<zone> --list-rich-rules`). | The target host and the registry | Each address of the selected rows is in the list and has one rule of this service in the zone, and no other address has such a rule. The number of selected PSC rows and of BLM rows equals the numbers confirmed in step 1. When the registry changed after step 1, the numbers are asked for again before T1 is judged. |
| T2 | Integration | Run `tests/host.bash` with `--networks-file` and a file of as many single addresses as the production list, taken from the documentation address ranges. The script reads the baseline, which is the rules with `service name="tftp"` in the permanent configuration of the zone, before its first role run; rules left there by earlier tests stay. It applies the role with those addresses and the client virtual machine, prints the rules of the zone, asserts A1 and A2, downloads from the client virtual machine, and sends the request from the unlisted source, which is the unlisted client virtual machine named with `--unlisted-client` (D34, D37). | Rocky 8.10 virtual machines with firewalld and SELinux active, as in the host acceptance | The script passes, including P1, A1, and A2, so each role run ended within the play timeout of the script (1800 s). |
| T3 | Integration | Run `tests/host.bash` without `--networks-file` and with `--unlisted-client`. | Same | The script passes as in the host acceptance, with the unlisted source of D34. |
| T4 | Integration | Run `tests/service.bash` and `tests/installation.bash` on the changed tree. The service test installs with the upload directory inside a device directory that does not exist, uploads into it, and sends write requests to a boot file and to a new name in the device directory and to the earlier upload directory. The same service test on the tree before the change is the control. | Rocky 8.10 and 10.2 containers with systemd | Both tests pass; the upload is stored, the three other requests are refused, and `make service.check` passes. The control stops at the installation with the new directory. |
| T5 | Integration | Run `tests/role.bash`, which gives the role names of the upload directory that it must refuse and moves the upload directory of an installed service into a device directory. | Rocky 8.10 containers with systemd and firewalld | The test passes. |
| T6 | Integration | Install the server with the role, the playbook, and the overrides of the site configuration, and boot as many simulated PSC and BLM as the numbers of step 1 together; each runs the boot script of its setup files in U-Boot. | Containers on one host; U-Boot v2026.10 under QEMU x86, one source address for each device | Every device receives its published files whole, every PSC stores its dump under its own name in `psc/upload`, and an unlisted address receives nothing. |
| T7 | Integration | Install the server as recorded for the target host: the build packages by hand, the role from the published `master`, the boot files copied from an earlier directory, the link to the boot script without a dump, the inspection commands, and the start of the socket. Then boot as many simulated PSC and BLM as the numbers of step 1 together, in two rounds. Round 1 is the state as installed, with an empty BLM directory. Round 2 has the BLM files published and the link set to the boot script that stores a dump, with the path of D42. The owner ordered this run on 2026-12-25 (2026-12-24 PST). | Containers on one host; U-Boot v2026.10 under QEMU x86, one source address for each device | Round 1: every PSC receives its files whole, every BLM stops with a missing file, and nothing is uploaded. Round 2: every device receives its files whole and every PSC stores its dump. In both rounds an unlisted address receives nothing. |

Test contract. The objective is to show that the zone of the server virtual machine holds one rule of the service for each address of the list and for no address outside it, and that the role applies a list of the production size within the play timeout of the script. The environment precondition of the script is that the unlisted source has no rule of the tftp or of the atftpd service in the zone; a server that does not meet it makes the run Incomplete before the first role run (P1). The series stops when the script as changed in step 5, without a mutation, does not pass T3 and T2. T1 judges the list against the numbers of PSC and BLM devices confirmed in step 1, and the registry is read again for it.

Check design of the checks added to `tests/host.bash` (D32, D35). The addresses are discrete, so no decision boundary applies to the inputs. A1 and A2 read the rules of the tftp service only (D32); the atftpd rules that the second role run adds for the custom port are checked by the comparison of the zone with its starting state at the end of the series (D39), not by A1 or A2.

- P1. Claim: the run can show that an unlisted source is refused; this is the precondition of the existing check that the unlisted source does not receive the file. Input: the address of the unlisted source, given with `--unlisted-client` or `--source`. State read: the permanent and the running rich rules of the zone before the first role run, read by the script. Expected value: no rule with `service name="tftp"` or `service name="atftpd"` names that address in either; the source is the address given. A violation ends the run with the marker `[INCOMPLETE]`, a message that names the rule, and exit status 2, not as a failed check.

- A1. Claim: the zone holds a rule of the service for each address of the list (Completion Criteria, second item). Input: the file of single addresses taken from the documentation ranges, in the production count, and the client virtual machine. State read: the rules of the zone that the script prints after its first role run, set by that run. Expected value: each of those addresses occurs in exactly one rule with `service name="tftp"`; the source is the input file, which the script reads separately from the list that it applies the role with, so that an error in building that list is seen.
- A2. Claim: the zone holds no rule of the service for any other address (same criterion). Input: the baseline, read by the script from the permanent configuration of the zone before its first role run; it is not empty on a virtual machine that earlier tests used. State read: the same printed rules. Expected value: the rules with `service name="tftp"` for the other addresses are exactly the baseline rules for those addresses; the source is the baseline read before the run. The baseline comes from the permanent configuration and the printed rules from the running configuration; the reload that the role performs makes them equal.

Proof of the checks. C-2 and C-3 run first. The series of M-1, M-2, and C-1 starts after T3 and T2 pass on the script as changed in step 5, without a mutation, and each run records the SHA-256 of the script copy it used. The expected failing assertion is written here before the run.

- C-2. The script as changed in step 5, without a mutation, run with this host as the unlisted source on the server as it stands, whose zone holds a rule for this host from the earlier load tests. Expected result: P1 ends the run as Incomplete before the first role run. This is the known-positive control of P1 for the tftp rule. Its first run was on 2026-12-21T23:28:23Z (2026-12-21 15:28 PST) with the script of the earlier commit, SHA-256 beginning `fbed1a5a`: it ended as Incomplete with exit status 2 before the first role run, and the evidence is kept under `work/m16-evidence/`. It runs again after the change of step 5.
- C-3. The script as changed in step 5, without a mutation, run with the unlisted client virtual machine named, after its tftp rule was removed and its atftpd rule was left in the zone. Expected result: P1 ends the run as Incomplete before the first role run, because of the atftpd rule. This is the known-positive control of P1 for the atftpd rule.

- M-1. A scratch copy in which the option does not add the addresses of the file. Expected failing assertion: A1.
- M-2. A scratch copy in which the option leaves out the last address of the file. Expected failing assertion: A1, for that address only.
- C-1. A scratch copy that adds a `tftp` rule for an address outside the file and outside the baseline after the first role run and before the script reads the rules of the zone for its printout. The rule is added to the running configuration, without `--permanent`, with `firewall-cmd --zone=<zone> --add-rich-rule=<rule>`, so that the printout shows it. Expected failing assertion: A2.

Evidence. The raw outputs of every run, the file of addresses, the baseline, and the SHA-256 of `tests/host.bash` and of each scratch copy are kept under `work/` of the repository, which is not tracked. Verification Results and the Closure Evidence hold counts and SHA-256 values and no address.

Not covered: the option with a missing file, an empty file, or a malformed line is not checked; the role rejects a malformed address in its own validation. IPv6 and duplicate addresses were absent from the registry on 2026-12-21 and are not covered. A rule whose source is a network that contains the unlisted address is not found by P1.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-25T00:04:09Z (2026-12-24 16:04:09 PST), registry and list; zone rules read before 2026-12-25T00:03:32Z | The target host and the registry | Pass | The list built again from the registry equals the applied `atftp-production.yml`; the registry has the SHA-256 of step 2, both device numbers equal those of step 1, and no address occurs twice. `check-zone.pl` of the site configuration compared the permanent rich rules of the zone with the same list: every address has one rule, and no rule names another address (`EQUAL`, exit status 0). The session of the machine that applied the role ran that comparison and reported it; the SHA-256 of its script (begins `f15246d6`) and of its list equal those here, and that of the rules file begins `11f92320`. |
| T2 | 2026-12-22T04:00:13Z (2026-12-21 20:00:13 PST) to 04:04:44Z | Rocky 8.10 virtual machines with firewalld and SELinux active | Pass | 53 of 53 checks passed with a file of as many addresses as the production list holds, including P1, A1, and A2; exit status 0, so each role run ended within the play timeout. The unlisted source was the unlisted client virtual machine. The script SHA-256 begins `adb7592d`, the address file `9917b922`, and the log `7154c9e9`; they are kept under `work/m16-evidence/series/`. |
| T3 | 2026-12-21T20:29:07Z (2026-12-21 12:29 PST) to 20:29:26Z | Rocky 8.10 virtual machines with firewalld and SELinux active | Incomplete | First run, with this host as the unlisted source: 30 of 31 checks passed, including A1 and A2, and the run stopped at the check that the unlisted source does not receive the file. The baseline held a rule for this host, left by the earlier load tests, and the download of this host returned the file. The cause is a hypothesis from the baseline line and the download record; no control has established it. The checks after that point did not run. The script SHA-256 begins `b7ec2909` and the log SHA-256 begins `729e7a55`; both are kept under `work/m16-evidence/`. The plan was revised after it (D34 to D40). |
| T3 | 2026-12-22T03:58:27Z (2026-12-21 19:58:27 PST) to 04:00:12Z | Same | Pass | Second run, with the unlisted client virtual machine as the unlisted source: 53 of 53 checks passed, exit status 0. The script SHA-256 begins `adb7592d` and the log SHA-256 begins `adcac5fa`; the log is kept under `work/m16-evidence/series/`. |
| T4 | 2026-12-22T07:40Z (2026-12-21 23:40 PST) | Rocky 8.10 and 10.2 containers with systemd | Pass | Working tree on `2d13a19` with the change of the commit "Allow the upload directory inside a device directory". `tests/service.bash`: 76 of 76 checks on both releases. `tests/installation.bash`, run at 07:31Z and 07:32Z: 100 of 100 on both. The control stopped at the installation. Two earlier runs were stopped by faults of the new test steps, not of the service: a directory name with a dot, and on 10.2 more starts of the socket than systemd allows in 10 seconds; the steps were corrected. Logs are kept under `work/m16-evidence/uboot-sim/`. |
| T5 | 2026-12-22T07:39Z (2026-12-21 23:39 PST) | Rocky 8.10 containers with systemd and firewalld | Pass | 75 of 75 checks. The role fetched the rules of the same change from a local copy of the repository, before the commit. An earlier run stopped because the new step applied the role while the server was running, which `make service.check` refuses; the step now stops the service first. The log is kept under `work/m16-evidence/uboot-sim/`. |
| T6 | 2026-12-22T07:47:47Z (2026-12-21 23:47:47 PST) to 07:48:16Z | Containers on one host, U-Boot v2026.10 under QEMU x86 | Pass | 11 of 11 checks passed; no console showed a TFTP timeout or error. The role fetched the rules from the same local copy. The output SHA-256 begins `8d67a8bb`; the limits are in the Closure Evidence. |
| T7 | 2026-12-25T04:51:08Z (2026-12-24 20:51:08 PST), start of round 1; 04:54:13Z, start of round 2 | Containers on one host, U-Boot v2026.10 under QEMU x86; the role and the Make rules at `913113b` | Pass | 23 of 23 checks passed, with no TFTP timeout in a console. From the server log, the last request of any device came 22 s after the first request in round 1 and 32 s in round 2. The output SHA-256 begins `dfc6a6cd`; the limits are in the Closure Evidence. A first run at 04:35:55Z passed round 1; in round 2 one device sent no request, because the console reader of the simulator missed a prompt that U-Boot had followed with a warning. The reader was corrected and both rounds were run again. |

##### Closure Evidence

Completed 2026-12-25 (2026-12-24 PST). The code of this work is on `origin/master`: `fc092be` (the checks of `tests/host.bash`) and `d52ac5f` (the upload directory inside a device directory); observed 2026-12-25T09:42:29Z (2026-12-25 01:42 PST) after `git fetch`, with `origin/master` at `913113b`. That commit holds the record as it was before the installation. The results of the installation, T1, and T7 land with the commit that carries this sentence. The first two completion criteria are shown by T1 on the target host. That a listed source downloads a file whole and an unlisted source is refused is shown by T2 and T3 on the virtual machines and by T6 and T7 in containers, not on the target host. There, a download of `psc_boot.scr` from the host itself equaled the published file, which shows the server and the link, not the firewall. An upload to `psc/upload` was not tried there.

The proof of the checks and the restore of the zone, all on 2026-12-22 (2026-12-21 PST), are recorded here. C-2 and C-3 ran the committed script (`3115652`, SHA-256 beginning `adb7592d`); M-1, M-2, and C-1 ran scratch copies of it, and each run printed the SHA-256 of its copy.

| Run | Observed At | Copy SHA-256 | Log SHA-256 | Result |
| --- | --- | --- | --- | --- |
| C-2 | 2026-12-22T03:58:01Z (2026-12-21 19:58:01 PST) | none | `9a1d1605` | As expected: P1 ended the run as Incomplete because of the tftp rule of this host, exit status 2, before the first role run; the zone was unchanged. |
| C-3 | 2026-12-22T03:58:14Z (2026-12-21 19:58:14 PST) | none | `b3b37327` | As expected: P1 ended the run as Incomplete because of the atftpd rule of the unlisted client, exit status 2, before the first role run. |
| M-1 | 2026-12-22T04:05:13Z (2026-12-21 20:05:13 PST) | `739a1b4f` | `71f08bb7` | As expected: A1 failed, for every address of the file; exit status 1. |
| M-2 | 2026-12-22T04:05:33Z (2026-12-21 20:05:33 PST) | `2bc6ef8a` | `3a3ed3e6` | As expected: A1 failed, for the last address of the file only; exit status 1. |
| C-1 | 2026-12-22T04:07:12Z (2026-12-21 20:07:12 PST) | `61b1d41f` | `9f0b92ff` | As expected: A1 passed and A2 failed; exit status 1. |

Zone (D39): the starting reading held 6 rich rules, the same in the permanent and the running configuration. After C-1 the running configuration held one rule more than the permanent one, the rule that C-1 adds. After the restore, read at 2026-12-22T04:10:33Z (2026-12-21 20:10:33 PST), both configurations equaled the starting reading.

The logs, address files, scratch copy differences, and zone readings are kept under `work/m16-evidence/series/`. Before the finished notice, these files of the three machines were copied to `work/m16-evidence/vm-final/` with equal SHA-256 values, together with the journals: the installed service under `/opt/atftp`, the published directory without the load test stand-in files, the temporary directories, the systemd and sysctl settings, and the two client test files. The two role checkouts under `/opt/src` of the server, with their `configure/CONFIG_SITE.local`, were not copied.

Limits of T6. It does not replace T1. The zone, the list of simulated source addresses, and the privilege change, which was off because the container has no `sudo`, were given for the run. The network was a bridge on one host, so its times say nothing about the devices. SELinux was not active. The steps that need the board (flash, FPGA, start of the program or the kernel) were taken out of the scripts, the PSC script was the one that stores a dump, with the path of D42; the BLM script was loaded at another address, because the usual one is reserved on x86. The kernel, device tree, and ramdisk of the BLM were stand-in files. An earlier run with the same number of devices, against a service installed without the role, first reported a file mismatch for some PSC; the console reader had split the printed hash over two lines. The retained consoles, judged again with the lines joined, showed equal files for every device, and the reader was corrected before T6. A run with the same number of devices and the upload directory `upload` passed at `2d13a19` before D43. The scripts and the output are kept under `work/m16-evidence/uboot-sim/`.

Limits of T7. The limits of T6 about the network, SELinux, the board steps, and the BLM files hold here too. The PSC boot scripts were the copies of the PSC setup files, with the board steps replaced; that the script on the target host has the same content was not compared, only its size. The device times that the simulator printed in the final run are not used: the corrected console reader was slow and noticed the end of a boot late. The scripts and the output are kept under `work/m16-evidence/installed-sim/`.

#### M20 - Role removal of firewall rules for sources not in the list

Origin: dae25fe / M20
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Make the role remove the firewall rules of the service for sources that are not in `TFTPD_CLIENT_NETWORKS`, so that a change of the list takes effect when the role runs again.

##### Scope

Before this work the role added one rich rule per listed address and never removed one (`ansible/roles/atftp/tasks/firewall.yml`). The change adds a step that reads the permanent rich rules of the zone `TFTPD_FIREWALL_ZONE`, selects those that accept this service (`tftp`, or `atftpd` on a port other than 69) for a source address that is not in the list, removes them, and reloads firewalld. The checks of the role in containers (M8) and on Rocky 8.10 virtual machines (M10) are extended with the removal.

Out of scope: rules of other services and of other zones; the way the list is built (M16); a change of the firewall design (M7, M9).

##### Completion Criteria

- After a run with a list shorter than the one before it, the zone holds no rule of this service for the removed address, and a request from that address is refused.
- The rules of the listed sources, and the rules of other services in the zone, are unchanged by the run.
- A second run with the same list changes no rule.

##### Dependencies And Decisions

Depends on D29, which kept this change out of M16, and on D46 and D47. No M or G dependency. Moved from the Backlog on 2026-12-25, see Assignment History. The work is to be done before the list of the production server is first changed after the first application in M16, because from then on a removed device stays admitted until its rule is removed by hand.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-25, owner acceptance in session, with both proposed points (D46, D47)
Implementation Authorization: 2026-12-25, owner authorization in session
Superseded Plan Artifacts: none

Facts read on 2026-12-25 in a Rocky Linux 8.10 container with firewalld 0.9.11:

- firewalld keeps the address of a rich rule as it was written. `192.0.2.10` and `192.0.2.10/32` are two rules, and a query for one spelling does not find the other.
- A rule is removed with exactly the text that `--list-rich-rules` prints.
- Rules of other forms can also accept the service: a rule with a log or a priority, a rule with `source NOT address`, a rule without a source, and a rule for UDP port 69. The role writes none of these.
- `tests/host.bash` asserts that the rules of other addresses equal the baseline (A2 of D32). The removal makes that assertion fail when the baseline holds such a rule.

1. In `ansible/roles/atftp/tasks/firewall.yml`, after the missing rules are added, read the permanent rich rules of the zone. Select the rules that have exactly the form the role writes, for the service of the configured port, and that are not one of the rules built from `TFTPD_CLIENT_NETWORKS`. Remove each with its printed text and name it in the output. The additions and the removals take effect in one reload at the end, so a listed address stays admitted during the run, also when only its spelling in the list changed. Closes with T1 and T2.
2. In `ansible/roles/atftp/tasks/preflight.yml`, stop before any change when the zone lists the service of the configured port or that port itself, or holds a rule of another form that accepts the service (D46). The permanent and the running configuration are both read. The message names the entry. The role does not remove such an entry, because it did not write it. Without this step a removed address stays admitted through that entry, and the first completion criterion does not hold. Closes with T3.
3. Extend `tests/role-network.bash` with the removal and the refusal, and `tests/role.bash` with the rules that must stay and the preflight cases. Closes with T1 to T3 and the two mutations.
4. Change A2 of `tests/host.bash`: after the role run no other address has a rule of the service. The run also removes the rules that earlier tests left on the server, so the zone is read before the run and restored after it, as in D39. Closes with T4.
5. State the removal in the comment of `TFTPD_CLIENT_NETWORKS` in `ansible/roles/atftp/defaults/main.yml`, and record the decision that replaces D29. After the push, tell the session that owns the site configuration (D45) that its manual removal is no longer needed. Closes with the review of the changed text.

Not part of the plan: a rule that exists only in the running configuration, which the next reload drops; and rules of the service of another port after `TFTPD_PORT` was changed, because no server listens there.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Network integration | In `tests/role-network.bash`, apply the role with the networks of both clients and download from each. Apply it again with one of them, and read the permanent and the running rich rules. Download from each client again. | Rocky 8.10 server container and two client containers on their own networks | Both clients download the file before the second run. After it, the zone holds only the rule of the listed network, the listed client still downloads, and the other client receives nothing. |
| T2 | Integration | In `tests/role.bash`, add to the zone a rule of another service, a rule that rejects the tftp service, and a rule for an address of the list in another spelling. Apply the role, read the rules, apply it again with the same list, and read them again. | Rocky 8.10 container with systemd and firewalld | The first two rules stay. The third is replaced by the spelling of the list. In the second run no firewall task reports a change, and the rules are equal. |
| T3 | Integration | In `tests/role.bash`, apply the role to a zone that lists the `tftp` service, to a zone that lists its port, and to a zone with each other form that accepts the service. | Same | Each run fails before any change, and the message names the entry. |
| T4 | Host acceptance | Run `tests/host.bash` on a server whose zone holds a rule of the service for an address outside the list. | Rocky 8.10 virtual machines with firewalld and SELinux active | The script passes with the changed A2, and the rule of the other address is gone. |

Size of the test: 4 checks, 2 mutations, and 1 run of each of the three scripts on the final code. The two mutations run on scratch copies of the role: without the removal step, T1 must fail at the refused download; with a selection that ignores the service name, T2 must fail at the rule of the other service.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-25T10:11:25Z (2026-12-25 02:11 PST) to 10:15:26Z | Rocky 8.10 server containers and two client containers on their own networks | Pass | `tests/role-network.bash`: 26 of 26 checks. Both clients downloaded with both networks listed. After the run with the shorter list the remaining client downloaded, the other received nothing, and the permanent and the running rules held only the remaining network. The log SHA-256 begins `f5af5e65`. |
| T2 | 2026-12-25T10:30:43Z (2026-12-25 02:30 PST) to 10:40:20Z | Rocky 8.10 containers with systemd and firewalld | Pass | `tests/role.bash`: 102 of 102 checks, T3 included. The rule of another service and the rule that rejects the tftp service stayed, the other spelling of a listed address was replaced, and the second run changed no rule. The log SHA-256 begins `59c29b94`. An earlier run at 10:00:28Z also passed, but its check of the entry in the T3 message could not fail for the service name; the check was corrected before this run. |
| T3 | Same run as T2 | Same | Pass | The role stopped for each of the 7 entries in the running zone (the service, its port, and 5 rules of other forms) and for the service in the permanent zone only. Each message for the 7 entries named the entry, and no checkout was made. |
| T4 | 2026-12-25T10:30:43Z (2026-12-25 02:30 PST) to 10:32:24Z | Two Rocky 8.10 virtual machines with firewalld and SELinux active | Pass | `tests/host.bash`: 50 of 50 checks, the reboot included. The zone held one rule for an address outside the list before the role run and none after it. No AVC record. The script SHA-256 begins `b61ea364` and the log `69b4b69e`. |

##### Closure Evidence

Completed 2026-12-25. The role and its tests landed in commit c0e0562. Observed 2026-12-25T20:22:03Z (2026-12-25 12:22 PST) after `git fetch`: `origin/master` is dfee14f, `ansible/` and `tests/` show no difference from c0e0562, and the Rocky 8.10, Rocky 10.2, and Operator manual workflows of dfee14f succeeded. The session that owns the site configuration was told on the same day that its manual removal of rules is no longer needed. The role has not run on the production host since this change; its zone equals the client list (T1 of M16).

| Mutation | Observed At | Result |
| --- | --- | --- |
| M-1, no rule is selected for removal | 2026-12-25T10:15:34Z (2026-12-25 02:15 PST) | As expected: `tests/role-network.bash` failed at the check that the client of the removed network does not receive the file; exit status 1. |
| M-2, the selection ignores the service name | 2026-12-25T10:20:13Z (2026-12-25 02:20 PST) | As expected: `tests/role.bash` failed at the check that the rule of another service stays; exit status 1. |

The role was not changed between these runs and those of T1 to T4. After M-1, M-2, and T1, only the check of T3 in `tests/role.bash` and comments of the other two scripts changed. The logs and the SHA-256 values of the tested files are kept under `work/m20-evidence/`.

Limits. Of the checks of T3, only the one that the message names the entry was seen failing, on a role whose message left the entry out. The role does not detect three other ways to open the service: a range of ports that includes the port, another service definition that includes the port, and a zone whose default target accepts everything.

#### M21 - Role stop before removals, dry run, and version check

Origin: dae25fe / M21
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Make a mistake in the client list stop the role instead of cutting a device off, let the operator see the changes before a run, and keep the role and the Make rules on the target at one version, so that the role can also run beside the roles of another repository.

##### Scope

The role `ansible/roles/atftp`: the setting `TFTPD_CLIENT_NETWORKS_REMOVED`, the stop before an unnamed removal, check mode, and the comparison of the checkout on the target with `atftp_repo_version`. The three test scripts of the role.

Out of scope: the operator playbook, the pin, and the inventory of `ansible-provision` (D50); a comparison of the list with a site registry, which belongs to the site configuration (D45); a report of build and install steps that change nothing.

##### Completion Criteria

- A run whose list lacks a source with a rule stops before any change and names the source, and the client keeps its access. With the source named as removed, the run removes the rule.
- A dry run on a host without the service and on an installed host exits zero, reports packages, settings, and rules, and changes nothing. A dry run stops where a run would stop.
- A checkout at another commit than the requested version stops the role before any change, and the message names both commits.

##### Dependencies And Decisions

Depends on M20, which is Complete, and on D48, D49, and D50. The setting name and the version check were worked out with the session of `ansible-provision` on 2026-12-25.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-25, owner direction in session for the stop, the dry run, and the use in both repositories
Implementation Authorization: 2026-12-25, owner direction in session
Superseded Plan Artifacts: none

1. In `defaults/main.yml` and `tasks/validate.yml`, add `TFTPD_CLIENT_NETWORKS_REMOVED` and refuse a source in both lists. Closes with T2.
2. In `tasks/preflight.yml`, compare the permanent rules of the role with both lists and stop at an unnamed source. `192.0.2.7` and `192.0.2.7/32` count as one source. Closes with T1.
3. In `tasks/preflight.yml`, compare the commit of an existing checkout with the requested version. Closes with T3.
4. Let every read run in check mode, and report packages, settings, directories, rules, and the steps that a dry run leaves out. Closes with T2.
5. Extend the three test scripts. `tests/host.bash` names the sources of the baseline as removed. Closes with T1 to T4 and the mutations.
6. After the push, send the commit to the sessions of `ansible-provision` and of the site configuration.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Network integration | In `tests/role-network.bash`, apply the role with a list that lacks a network with a rule, then with that network named as removed. Download from its client after each run. | Rocky 8.10 server container and client containers | The first run fails, names the network, and the client still downloads. After the second run the client receives nothing. |
| T2 | Integration | In `tests/role.bash`, run the role in check mode on a host without the service and on an installed host, with a source to add, one to remove, and a changed setting. Compare packages, accounts, files, units, and the zone before and after. | Rocky 8.10 containers with systemd and firewalld | The dry runs exit zero, name the changes, and change nothing. An unnamed removal fails the dry run, and a source in both lists fails the run. |
| T3 | Integration | In `tests/role.bash`, put the checkout at another published commit and apply the role. | Same | The run fails and names both commits; the commit of the checkout as the requested version is accepted. |
| T4 | Host acceptance | Run `tests/host.bash` on a server whose zone holds a rule for an address outside the list. | Rocky 8.10 virtual machines with firewalld and SELinux active | The script passes, and the rule of the other address is gone. |

Size of the test: 4 checks, 3 mutations on scratch copies of the role, and 1 run of each script on the final code. Without the stop, T1 must fail at the run that would remove an unnamed network. With the task that adds rules running in check mode, T2 must fail at the comparison of the zone. Without the comparison of commits, T3 must fail at the run with the other commit.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-25T21:31:54Z (2026-12-25 13:31 PST) to 21:35:34Z | Rocky 8.10 server containers and client containers | Pass | `tests/role-network.bash`: 29 of 29 checks. The run that would remove an unnamed network failed and named it, and its client still downloaded. With the network named as removed, its client received nothing and the other client still downloaded. The log SHA-256 begins `4652e201`. |
| T2 | 2026-12-25T21:31:54Z (2026-12-25 13:31 PST) to 21:42:57Z | Rocky 8.10 containers with systemd and firewalld | Pass | `tests/role.bash`: 124 of 124 checks, T3 included. The dry runs on a new and on an installed host exited zero, named the changes, and left packages, accounts, files, units, and the zone equal. The log SHA-256 begins `e6b62ef4`. An earlier run failed at the dry run on a new host, because a build step changed into a checkout that did not exist; the role was corrected before this run. The three scripts also passed before the messages of the version check were corrected in review; the results here are those of the final code. |
| T3 | Same run as T2 | Same | Pass | The run with the checkout at another published commit failed and named both commits. The short and the full form of the commit of the checkout were accepted in dry runs, an unknown version was named as such, and the commands of the message, run as printed, brought the checkout to the requested commit. |
| T4 | 2026-12-25T21:31:54Z (2026-12-25 13:31 PST) to 21:33:38Z | Two Rocky 8.10 virtual machines with firewalld and SELinux active | Pass | `tests/host.bash`: 50 of 50 checks, the reboot included, and the rule of the address outside the list was gone. The service was already installed there by the earlier run. Before that earlier run, on the new host over SSH and sudo, a run without the source named as removed failed, a dry run with it named exited zero, and neither changed the host. The script SHA-256 begins `bd8ada63` and the log `bde3abc6`. |

##### Closure Evidence

Completed 2026-12-26 (2026-12-25 PST). The role and its tests landed in commit 254a628. Observed 2026-12-26T01:10:53Z (2026-12-25 17:10 PST) after `git fetch`: `origin/master` is 93597fa, `ansible/` and `tests/` show no difference from 254a628, and the Rocky 8.10, Rocky 10.2, and Operator manual workflows of 93597fa succeeded. The sessions of `ansible-provision` and of the site configuration were told the commit on the same day. The role has not run on the production host since M16.

| Mutation | Observed At | Result |
| --- | --- | --- |
| M-1, the stop accepts an unnamed source | 2026-12-25T21:13:14Z (2026-12-25 13:13 PST) | As expected: `tests/role-network.bash` failed at the run that would remove an unnamed network; exit status 1. |
| M-2, the task that adds rules runs in check mode | 2026-12-25T21:17:54Z (2026-12-25 13:17 PST) | As expected: `tests/role.bash` failed at the check that the dry run changes nothing on the installed host; exit status 1. |
| M-3, the comparison of commits accepts any commit | 2026-12-25T21:20:41Z (2026-12-25 13:20 PST) | As expected: `tests/role.bash` failed at the run with the checkout at another commit; exit status 1. |

The role and the tests were the same in T1 to T4. The mutations ran before the messages of the version check and its checks were changed; the stop, the dry run, and the comparison of commits that they change are the same in the final role. The logs and the SHA-256 values of the tested files are kept under `work/m21-evidence/`.

Limits. A dry run needs firewalld, Python 3.8 or later, and access to the package repositories and to GitHub on the target. It does not show the output of the build. The use of the role together with roles of `ansible-provision` was only loaded with `--list-tasks`, not run. `192.0.2.7` and `192.0.2.7/32` count as one source; other spellings of one network do not.

#### M19 - EPICS IOC monitoring implementation

Origin: dae25fe / M19
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Build the monitoring IOC and its probe executor as specified in `docs/IOC_MONITORING.md`, run it against the real TFTP service, and run the acceptance tests of the design on a real IOC.

##### Scope

The IOC database with the 8 status PVs of the design; the probe executor, which runs the shipped atftp client under an execution bound enforced by a separate process, classifies the result, and compares the SHA-256 of the received file; the age update of the design; and the start and stop of the IOC. The repository placement and the implementation approach are decided in the plan of this work.

Out of scope: changes to the TFTP service; the capacity measurement (M5, M13); device acceptance (M6); changes to the design, which are made in `docs/IOC_MONITORING.md`.

##### Completion Criteria

- The IOC serves the status PVs with the record types, alarm fields, and default settings of the design.
- The executor runs the probe, classifies success, content mismatch, server error, timeout, and unclassified failure as the design states, and writes the results to the PVs.
- The 8 acceptance tests of the design (success, timeout, server error, content mismatch, stale, shutdown and restart, exit without the orderly stop, recovery) run against a real IOC and the real service, and each result is recorded.

##### Dependencies And Decisions

Depends on M4, which is Complete: the design is the specification of this work. Decision 2026-12-21 (2026-12-20 PST): the implementation is separate from M4 and was first recorded in the Backlog; it moved to the Milestone section on 2026-12-28, see Assignment History.

The IOC is kept in a directory of this repository (D51). The implementation approach is D52 and D53.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-28 (2026-12-27 PST), owner acceptance in session, with both proposed points (D52, D53)
Implementation Authorization: 2026-12-28 (2026-12-27 PST), owner authorization in session
Superseded Plan Artifacts: none

What the program is: the IOC is a client of the TFTP service, like a device. It is not part of the TFTP server and is not installed with it.

No compiled program (D52). A stock soft IOC of the EPICS environment loads a database, and a Bash executor runs the probes and writes the results with `caput`. A loopback IOC with the stock `softIoc` of EPICS base 7.0.10, run with `ioc-runner` in local mode, and results written with `caput`, showed on 2026-12-27 and 2026-12-28 (2026-12-27 PST):

- Standard records hold the result, the reason, the failure count with MINOR at 1 and MAJOR at 3, and the ages, without a build step.
- Access security refuses a client write to a status PV and accepts the writes of the executor, when the IOC checks the address of the client and not its name.
- `Stale` turns 1 with MAJOR while no result arrives. The six PVs that the design names keep their values with the severity INVALID, and the next result clears all of it in the same step.
- With a first result that is a failure, `LastSuccess` and `SuccessAge` stay INVALID while the other PVs are defined.
- The executor, started by the IOC, ended itself and its client after the IOC was killed.
- Not shown: a probe by a real executor in such an IOC; the results were written by hand.

The IOC runs on a host other than the TFTP server, because a download on the server itself passes no network and no firewall rule. The address of that host has to be in `TFTPD_CLIENT_NETWORKS`. Which host and which PV prefix are site values and are not kept in this repository (D53).

1. In `ioc/`, write the database with the 8 status PVs, the default settings, and the staging records that take one complete result; the access security file; and the startup file with the settings as macros, which `ioc-runner` can run. The draft of the trial is the base. Closes with T1 to T5 and T8.
2. In `ioc/`, write the executor in Bash: it checks its settings, runs the shipped atftp client under `timeout`, classifies the result in the order of the design, compares the SHA-256, removes old work files, and ends with the IOC. Closes with T1 to T4, T6, T7, and T9.
3. Write `tests/ioc.bash`, which starts the service in one container and the IOC in another, on a network with firewalld rules for the IOC address, and runs T1 to T9. Closes with the tests and the mutations.
4. Write the operator page `docs/IOC_OPERATION.md`: the client program on the IOC host, the probe file and its approved digest, the settings, start and stop, and the meaning of each alarm. Add it to `docs/SUMMARY.md` and correct the pages that say that the repository supplies no such IOC. Closes with a second-person pass.
5. The start on a production IOC host is separate and needs the site values and the order of the owner.

Not part of the plan: a second probe target, an archiver or alarm server configuration, and a CI workflow that needs the EPICS image.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run the IOC for 2 intervals and read the PVs. | A real IOC and the real service | `ProbeResult` 0, `Failures` 0, `Stale` 0, every severity NO_ALARM. |
| T2 | Integration | Add a firewall rule that drops UDP port 69 from the IOC host, read the PVs after 3 failed probes, then remove the rule. | Same | `ProbeResult` 3, `Failures` 3, MINOR at 1 and MAJOR at 3. |
| T3 | Integration | Rename the probe file on the server and read the PVs after 3 probes. | Same | `ProbeResult` 2, `ProbeReason` holds the server text cut to 39 characters, alarms as in T2. |
| T4 | Integration | Publish other bytes under the probe name and read the PVs after 3 probes. | Same | `ProbeResult` 1, alarms as in T2. |
| T5 | Integration | Suspend the executor, wait until `ResultAge` reaches the stale limit plus 2 age update periods, read the PVs, then resume it. | Same | `Stale` 1 with MAJOR, and the six PVs of the stale section INVALID with their last values. |
| T6 | Integration | Stop the IOC during a Timeout probe, check for leftovers, start it, and read the PVs at once. | Same | No client process and no work file remain after the stop; after the start the status PVs are undefined and INVALID until the first probe completes. |
| T7 | Integration | Start a Timeout probe and check that the parent process of the client is the process that enforces the execution bound. Kill the IOC, check that no client remains after the execution bound, start the IOC, read the PVs at once, and check after the second probe that the work directory holds no file older than the execution bound. | Same | The parent of the client is not the IOC, no client remains, the first probe starts at once, and no old work file remains. |
| T8 | Integration | Remove the fault of one of the scenarios above and read the PVs after one interval plus one probe duration. | Same | The first Success sets `Failures` to 0 and clears every severity, including after a stale state. |
| T9 | Integration | End the client of a running probe with a signal, and start the executor with settings that break a rule of the design (a relative path with `..`, an interval not longer than the execution bound, a digest of the wrong length). | Same | The ended probe gives `ProbeResult` 4 and counts as a failure. Each broken setting stops the executor before the first probe, and the message names the setting. |

Size of the test: 9 checks in one script, 3 mutations on scratch copies, and 1 run on the final code. Environment: two Rocky Linux 8.10 containers, the TFTP service installed by the role and the EPICS environment 1.5.0; shorter intervals than the defaults are used where a test only waits. The mutations: without the digest comparison, T4 must fail; with the client started without `timeout`, T7 must fail; without the write rule, a check of T1 that a client cannot write a status PV must fail.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-28T01:34:38Z (2026-12-27 17:34 PST) to 01:38:57Z | Two Rocky 8.10 containers on one network: the service installed by the role, with firewalld, and EPICS environment 1.5.0 | Pass | `tests/ioc.bash`: 106 of 106 checks for T1 to T9. The four values and the severities were as expected after 2 intervals, the record types are those of the design, no client on the IOC host could write a status PV, and a client on another host could not write a result. The log SHA-256 begins `51b02008`. |
| T2 | Same run as T1 | Same | Pass | `Timeout`, MINOR at the first and MAJOR at the third failure, `ProbeElapsed` within 1 s above 6 times the client timeout. |
| T3 | Same run as T1 | Same | Pass | `ServerError` with the reason `File not found`, MAJOR at the third failure. |
| T4 | Same run as T1 | Same | Pass | `ContentMismatch` for other bytes of the same size, MAJOR at the third failure. |
| T5 | Same run as T1 | Same | Pass | `Stale` 1 with MAJOR; the six PVs were INVALID, and `LastSuccess` kept its value. |
| T6 | Same run as T1 | Same | Pass | After a stop during a probe and after a stop between two probes no IOC, client, executor, waiting process, or work file was left. After the start `ProbeResult` and `Failures` were undefined and INVALID, and a client ran at once. |
| T7 | Same run as T1 | Same | Pass | The parent of the client was `timeout`. The IOC and the executor were killed; the client went on and was gone after the execution bound. The second probe after the restart left the work directory empty. |
| T8 | Same run as T1 | Same | Pass | After the timeouts, server errors, mismatches, stale state, and the ended client, the first Success set `Failures` to 0 and cleared the severities. |
| T9 | Same run as T1 | Same | Pass | The ended client gave `Unclassified` and counted as a failure. Each of 10 broken settings stopped the executor and was named. |

##### Closure Evidence

Completed 2026-12-28 (2026-12-27 PST). The IOC, its tests, and its operator page landed in commit b04236a. Observed 2026-12-28T02:03:18Z (2026-12-27 18:03 PST) after `git fetch`: `origin/master` is 0346afd, `ioc/`, `tests/`, and the pages of `docs/` other than this register show no difference from b04236a, and the Rocky 8.10, Rocky 10.2, and Operator manual workflows of 0346afd succeeded. Those workflows do not run `tests/ioc.bash`; the files of `ioc/` and `tests/ioc.bash` in that commit have the SHA-256 values of the run recorded above.

| Mutation | Observed At | Result |
| --- | --- | --- |
| M-1, the digest is not compared | 2026-12-28T00:41:58Z (2026-12-27 16:41 PST) | As expected: failed at the third mismatch of T4; exit status 1. |
| M-2, the client starts without `timeout` | 2026-12-28T00:45:06Z (2026-12-27 16:45 PST) | As expected: failed at the parent of the client in T7; exit status 1. |
| M-3, clients may write the status PVs | 2026-12-28T00:48:55Z (2026-12-27 16:48 PST) | As expected: failed at the write to `ProbeResult` in T1; exit status 1. |

The three mutations ran before the last correction of the executor, which ends the waiting process at a stop; the new check of T6 failed on the executor without that correction. The steps of `docs/IOC_OPERATION.md` were run as written on Debian 13 with EPICS environment 1.5.0 and `ioc-runner` in local mode, against the service in a container, with a Channel Access port of its own and loopback only; the first probe succeeded, a changed digest took effect after the restart, and the stop left no executor and no work file. The logs and the SHA-256 values of the tested files are kept under `work/m19-evidence/`.

Limits. The tests use an interval of 8 s, a client timeout of 1 s, a bound of 7 s, and a stale limit of 16 s; the defaults ran only for the first probe of the page. No IOC runs against the production host. A local user of the IOC host can write a result, because access is decided by the loopback address.

#### M22 - Repeatable mutation series and test coverage reporting

Origin: dae25fe / M22
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Keep the mutations that prove the container tests in the repository, so that they can run again when a test changes; make a test that stops early name the checks it did not reach; and state for every test when to run it.

##### Scope

- The 8 mutations of M19, M20, and M21, with their expected failures and one runner, in `tests/`.
- The report of planned checks that were not run, in `tests/lib.bash`, used by `tests/role.bash`, `tests/role-network.bash`, and `tests/ioc.bash`.
- `docs/VERIFICATION.md`: a row for every test script and, for each, when to run it.

Out of scope: the product code in `ansible/`, `ioc/`, `bin/`, and `configure/`; new checks of product behavior; the existing check names; the mutations and controls of M16, which need virtual machines; the not-run report in `tests/service.bash`, `tests/installation.bash`, `tests/host.bash`, and `tests/uboot.bash`; a CI workflow for the container tests.

##### Completion Criteria

- One command runs the unchanged tests and then the 8 mutations, and each mutation fails at its expected check.
- A row whose text is not found exactly once stops the series before any test runs.
- A run that stops early names every planned check that it did not complete; a complete run names none.
- `docs/VERIFICATION.md` has a row for each executable script in `tests/`, with the change that calls for it.

##### Dependencies And Decisions

The limits of the scope are D54. The premise was observed on 2026-12-28 (2026-12-27 PST) in commit 443450b:

- The runners of the three series are only under `work/`, which Git ignores.
- The text of 7 of the 8 changes is still in the current code, but both changes of M20 are out of date. M21 moved the selection of the rules to be removed from `tasks/firewall.yml` to `vars/main.yml`, so M-1 no longer applies. M-2 changes a pattern that M21 also uses for the stop before removals, so the role now stops before the check that M-2 is to prove.
- `tests/lib.bash` ends a script at the first failed check. The summary counts the checks that ran and does not name the others.
- The table of `docs/VERIFICATION.md` has no row for `tests/role.bash`, `tests/role-network.bash`, `tests/host.bash`, `tests/uboot.bash`, `tests/uboot-build.bash`, and `tests/loadgen.bash`, and no text on when to run a test.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-28 (2026-12-27 PST), owner acceptance in session, with both points for the owner (D54)
Implementation Authorization: 2026-12-28 (2026-12-27 PST), owner authorization in session
Superseded Plan Artifacts: none

1. In `tests/lib.bash`, add a list of planned checks and a function that marks one as completed. `finish` prints the planned count and each planned check that was not completed. A script that declares no list prints what it prints today. Closes with T2 and T4.
2. In the three container scripts, declare the planned checks, one per scenario, and mark each after its last assertion. The assertions and their order do not change. Closes with T1 and T2.
3. Add `tests/mutations.bash` in Bash with Perl for the replacement: a table of 8 rows (name, file, old text, new text, script, expected failing check) and the runner. A row is named for what it breaks, such as `ioc-digest`, and not for a work item. The runner first applies every row to a scratch copy under `work/tmp/` and stops when one does not apply, then runs the unchanged scripts, then the mutations one after the other, and compares the first failed check with the expected one. Names given as arguments select rows. The two rows of M20 get new changes in `vars/main.yml`, and their expected failures are derived again from the current code before the series. Closes with T1 and T3.
4. In `docs/VERIFICATION.md`, add the missing rows and the text on when to run each script; the mutation series runs when a test script or `tests/lib.bash` changes, not on a change of the product code. Closes with T5 and a second-person pass.
5. Run the second-person pass before the series, so that the series runs once on the final files.

Points decided by the owner (D54):

- The not-run report covers the three container scripts, which can be run and proven on this host. The other four scripts that use `tests/lib.bash` need a dedicated host or virtual machines and stay as they are.
- The mutations of M16 stay out, because each run needs the virtual machines.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run `tests/mutations.bash` once without arguments on the final files. | Docker containers on this host | The three unchanged scripts pass with no check named as not run; each of the 8 mutations fails first at its expected check. |
| T2 | Integration | Read the output of the mutation runs of T1. | Same | Each run that stopped early names the interrupted check and every later planned check, and no completed one. |
| T3 | Functional | On a scratch copy of the runner, change the old text of one row so that it is not in the file, and run it. | This host, no container | The runner stops before any test, names the row, and exits nonzero. |
| T4 | Integration | Read the Rocky 8.10 and Rocky 10.2 workflow runs of the pushed commit, which run `tests/service.bash` and `tests/installation.bash` with the changed `tests/lib.bash`. | GitHub Actions | Both workflows succeed, and the two scripts print no planned check. |
| T5 | Static | Compare the executable scripts in `tests/` with the rows of `docs/VERIFICATION.md`. | This host | Every script has one row, and every row names an existing script. |

Size of the test: 5 checks and one series of 11 runs, 3 unchanged and 8 mutated, on the final files. By the recorded run times the series takes about 50 minutes. Reruns allowed: a run made incomplete by the environment, a mutation whose expected failure was wrong and is corrected, and the series after a change of the test files.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-28T07:22:37Z (2026-12-27 23:22 PST) to 08:04:55Z | Rocky 8.10 containers on a Debian 13 host | Pass | `tests/mutations.bash`, one run of 42 minutes, exit status 0. The unchanged scripts passed with 125, 30, and 107 checks and every planned check completed; each of the 8 mutations failed first at its expected check. The SHA-256 of the result file begins `1eeff128`. |
| T2 | Same run as T1 | Same | Pass | In each of the 8 logs, the `[NOT COMPLETED]` lines name the planned check that holds the failed assertion and all later ones, and none that was completed. |
| T3 | 2026-12-28T07:21:28Z (2026-12-27 23:21 PST) | Debian 13 host, no container | Pass | With the old text of `role-unnamed-removal` changed, the runner named the row and its file and ended with exit status 2 before any test. An unknown row name also ended it with status 2. |
| T4 | 2026-12-28T09:18:06Z (2026-12-28 01:18 PST) | GitHub Actions, workflows Rocky8.10 and Rocky10.2 of 43508cd | Pass | Runs 52264276081 and 52264275982 succeeded. In each log, `tests/service.bash` and `tests/installation.bash` passed with 176 checks together, no check failed, and no planned check is printed. |
| T5 | 2026-12-28T08:05:10Z (2026-12-28 00:05 PST) | Debian 13 host | Pass | Each of the 12 test scripts has one row in each of the two tables, and every named script exists. |

##### Closure Evidence

Completed 2026-12-28. The tests, the runner, and the verification page landed in commit 6e1882b. Observed 2026-12-28T09:18:06Z (2026-12-28 01:18 PST) after `git fetch`: `origin/master` is 43508cd, which differs from 6e1882b only in this register, and the Rocky 8.10, Rocky 10.2, and Operator manual workflows of 43508cd succeeded.

The rows of the table in `tests/mutations.bash` replace the runners of M19, M20, and M21:

| Row | Earlier mutation | Expected first failure |
| --- | --- | --- |
| `role-removal` | M-1 of M20, new text | T4 client of the removed network does not receive the file |
| `role-other-service` | M-2 of M20, new text | T6 rule of another service stays |
| `role-unnamed-removal` | M-1 of M21 | T5 role run that would remove an unnamed network fails |
| `role-dry-run` | M-2 of M21 | T8 dry run changes nothing on the installed host |
| `role-commit` | M-3 of M21 | T9 run with a checkout at another commit fails |
| `ioc-digest` | M-1 of M19 | T4 third mismatch raises MAJOR |
| `ioc-bound` | M-2 of M19 | T7 the parent of the client is timeout |
| `ioc-write` | M-3 of M19 | T1 a client cannot write ProbeResult |

The logs, the result file, and the SHA-256 values of the tested files are kept under `work/m22-evidence/`. Each of the three container scripts has one check more than before, that every planned check is completed.

Limits. The series shows that these 8 checks can fail, not that every check of the scripts can.

#### M23 - Monitoring IOC beside other IOCs and on a faulty start

Origin: dae25fe / M23
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Make the monitoring IOC of M19 deliver its results when other IOCs run on the same host, and make it stop with an error, instead of running without its PVs, when one of its files is missing.

##### Scope

- `ioc/tftp-probe.bash`: the connection of the executor to the IOC that started it.
- `ioc/st.cmd.example` and `ioc/tftp-monitor.iocsh`: the stop at the first failed startup command.
- `tests/ioc.bash` and `tests/mutations.bash`: the checks of both, and the mutations that prove them.
- `docs/IOC_OPERATION.md`, `docs/IOC_MONITORING.md`, and `docs/VERIFICATION.md`: the text on both.

Out of scope: the PVs, the alarms, and the default settings; access from other clients to the PVs of a host with more than one IOC, which is a matter of the client search lists of the site; the start on a production IOC host.

##### Completion Criteria

- With another IOC on the same host and the same Channel Access port, started before or after the monitor, every probe result reaches the PVs.
- With a missing monitor directory, database, or access security file, the IOC process ends with a nonzero status.
- The other acceptance tests of M19 pass unchanged.

##### Dependencies And Decisions

No M, G, or D dependency. The start of the monitor on a production IOC host waits for this work.

Premise, observed on 2026-12-28 with the files of commit 4d10294:

- The executor searches for its records by UDP at the loopback address and the port of the server. When two IOCs share that port, the search can reach the other IOC only, and `caput` does not find the record. In a container without a network, with EPICS environment 1.5.0 and default addresses, the results of 3 probes were lost after another IOC started, and those of 5 probes when the other IOC ran first; `Stale` was 1 in both cases. Alone, no result was lost. The same was seen with `ioc-runner` in local mode on Debian 13. T1 to T9 of M19 ran with one IOC and could not show it.
- The IOC sets `RSRV_SERVER_PORT` to its own TCP port, and the executor inherits it. A copy of the executor that names `127.0.0.1` with this port in `EPICS_CA_NAME_SERVERS`, and searches nowhere else, lost no result in either order. Each case ran once, with a command that always fails in place of the atftp client.
- Without `on error break`, a missing database gives a running IOC without PVs, a missing access security file gives a process whose IOC is not initialized while the executor runs, and a wrong monitor directory gives a process without an IOC or an executor. With `on error break` in both startup files, each of the three ends with exit status 2 before the executor starts, and a start without a fault is not changed.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-28, owner acceptance in session
Implementation Authorization: 2026-12-28, owner authorization in session
Superseded Plan Artifacts: none

1. In `tests/ioc.bash`, add a planned check for another IOC on the host, in both start orders, and one for the three faulty starts. Run the script once on the unchanged `ioc/` and see the first new check fail. Closes with T1.
2. In `ioc/tftp-probe.bash`, connect to `127.0.0.1` at `RSRV_SERVER_PORT` through `EPICS_CA_NAME_SERVERS` with an empty search list. A missing or malformed `RSRV_SERVER_PORT` stops the executor before the first probe, and the message names it. Closes with T2.
3. In `ioc/st.cmd.example` and `ioc/tftp-monitor.iocsh`, add `on error break` before the first command. Closes with T3.
4. In `tests/mutations.bash`, add the rows `ioc-search`, which returns to the search at the common port, and `ioc-start-error`, which removes the stop from `ioc/tftp-monitor.iocsh`. Closes with T4.
5. In the three pages, state that the monitor can share a host with other IOCs, that a missing file stops the start and where to read it, and the new number of mutations. Closes with a second-person pass, which runs before T4.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run the extended `tests/ioc.bash` on a copy with the `ioc/` of commit 4d10294. | Two Rocky Linux 8.10 containers, the TFTP service installed by the role, EPICS environment 1.5.0 | The run fails first at the check that results arrive beside another IOC. |
| T2 | Integration | In `tests/ioc.bash`, start another IOC on the same port after the monitor and wait for 2 probes; then start the monitor while the other IOC runs and wait for 2 probes. | Same | After each wait `ProbeResult` is 0, `Stale` is 0, `ResultAge` is below the interval plus the bound, and the log holds no failed write. |
| T3 | Integration | In `tests/ioc.bash`, start the monitor with a wrong monitor directory, without the database, and without the access security file. | Same | Each process ends by itself with a nonzero status, and no executor runs. |
| T4 | Integration | Run `tests/mutations.bash` once for the 5 rows of `ioc.bash`. | Same | The unchanged script passes, with the checks of T1 to T9 of M19 among them; each row fails first at its expected check. |

Size of the test: 4 checks and 7 runs of `tests/ioc.bash`: 1 on the old files, 1 unchanged, and 5 mutations. By the recorded run times this takes about 30 minutes. The 5 rows of the role are not run, because neither the role, its tests, nor `tests/lib.bash` changes. Reruns allowed: a run made incomplete by the environment, a mutation whose expected failure was wrong and is corrected, and the runs after a change of the test files.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-28T10:08:17Z (2026-12-28 02:08 PST) to 10:12:53Z | Two Rocky 8.10 containers, the service installed by the role, EPICS environment 1.5.0 | Pass | With the `ioc/` of commit 4d10294, `tests/ioc.bash` failed first at `every result is written beside another IOC that started after the monitor`, after 87 passed checks. The log SHA-256 begins `9532f8a5`. |
| T2 | 2026-12-28T10:37:52Z (2026-12-28 02:37 PST) to 10:43:02Z | Same | Pass | `tests/ioc.bash`: 129 of 129 checks. In both start orders every result was written, `ProbeResult` and `Stale` were 0, and `ResultAge` stayed below 15 s. |
| T3 | Same run as T2 | Same | Pass | Without the directory, the database, and the access security file, each process ended with an error within 5 s, the output named the file, and no executor ran. |
| T4 | 2026-12-28T10:15:05Z (2026-12-28 02:15 PST) to 10:48:18Z, two runs | Same | Pass | `tests/mutations.bash`: the unchanged script passed in both runs, with the checks of T1 to T9 of M19 among them, and each of the 5 rows failed first at its expected check. See Closure Evidence for the rerun of one row. The SHA-256 values of the result files begin `70820a45` and `5716e82f`. |

##### Closure Evidence

Completed 2026-12-29 (2026-12-28 PST). The correction, its tests, and the pages landed in commit ad526c2. Observed 2026-12-29T03:47:41Z (2026-12-28 19:47 PST) after `git fetch`: `origin/master` is accb2c3, which differs from ad526c2 only in this register, and the Rocky 8.10, Rocky 10.2, and Operator manual workflows of accb2c3 succeeded. Those workflows do not run `tests/ioc.bash`; its version in ad526c2 is the one of the second series below.

`tests/ioc.bash` ran 10 times and not 7. The first run on the old files stopped at a defect of the test itself, which did not find the process of the monitor. In the first series the names of three new checks lacked the name of the missing file, so the runner did not accept `ioc-start-error`, although the check of the database failed. After the correction of these three names, the unchanged script and `ioc-start-error` ran again. The other four rows were not repeated: the two versions of `tests/ioc.bash` differ only in these three names, and none of the four runs reached them.

The steps of `docs/IOC_OPERATION.md` for a missing database and for a shared port were run with `ioc-runner` in local mode on Debian 13. Without the database, `start` reported a crash loop with exit status 1, and the log named the file. Beside an IOC that already held port 5064, the monitor took another TCP port, and its results arrived. The logs and the SHA-256 values of the tested files are kept under `work/m23-evidence/`.

Limits. The stop in `ioc/st.cmd.example` itself has no mutation; that both startup files need it was seen in a separate trial, in which each file alone let one or more of the three faulty starts continue. IOCs that serve only other addresses than the loopback address were not tested.

#### M24 - Network boot of virtual boards with U-Boot under QEMU

Origin: dae25fe / M24
Identity History: none
GitHub Issue: none
Status: Complete

##### Summary

Boot virtual Zynq-7000 boards, which run U-Boot on QEMU, by DHCP and TFTP from the service that the role installs, so that the service is checked with a boot loader as its client and without a device.

##### Scope

- A test script that builds the public U-Boot source at a fixed commit, makes a virtual flash for each unit, and boots the units against the service with firewalld and an upload directory.
- A boot script and a flash layout of the test's own: the download of an image and a program, an update of the flash that keeps the MAC address of the unit, an upload, and the boot from flash when the TFTP service does not answer.
- The mutations of its checks in `tests/mutations.bash`, and the text in `docs/VERIFICATION.md`.

Out of scope: the boot script, the U-Boot, and the firmware of any real device; device acceptance (M6); the capacity measurement (M13); the first stage loader and programmable logic of the chip; a CI workflow.

##### Completion Criteria

- One command builds U-Boot and boots the units, and each published file that a unit receives is equal to the published bytes.
- The upload of each unit is stored in the upload directory; with a path outside it, the server refuses the upload and the boot goes on.
- The updating script writes the published files to the virtual flash and keeps the MAC address of the unit, and the next boot writes nothing.
- Without an answer of the TFTP service, a unit starts the program from its flash.

##### Dependencies And Decisions

No M or G dependency. The test covers the updating script and 8 units (D55), and uses no software or settings of a real device (D56). This work does not replace M6.

The first version of this work used the U-Boot and the boot script of the PSC, which are not public. It passed its checks on 2026-12-30, and D56 replaces it before it was committed.

Premise, observed on 2026-12-30 in containers on a Debian 13 host: U-Boot `v2026.10`, built with `xilinx_zynq_virt_defconfig` in a Debian 13 container, ran on the `xilinx-zynq-a9` machine of QEMU 10.0.13 without a change of its source. It read its environment from the virtual flash, took its address and the script name by DHCP, ran the script, and wrote the flash. The upload command is part of the build only with the classic network stack of U-Boot.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-30, owner acceptance in session (D56)
Implementation Authorization: 2026-12-30, owner authorization in session
Superseded Plan Artifacts: the plan of the PSC version, which was not committed

1. In `tests/uboot-board/`, add the image of the build tools and QEMU, the configuration fragment, the initial flash environment, the boot script, and the tool that runs the units. Closes with T1.
2. Add `tests/uboot-board.bash`, which builds U-Boot, installs the service in a Rocky Linux 8.10 container by the role, publishes the files, and runs the scenarios with the planned checks of `tests/lib.bash`. Closes with T1 to T6.
3. Add three rows to `tests/mutations.bash`. Closes with T7.
4. Describe the test in `docs/VERIFICATION.md`. Closes with a second-person pass, which runs before T2 to T7.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Functional | Build U-Boot from a source that holds the commit of the test, and give a source that does not hold it. | Container on this host | The build succeeds with the upload command; the other source is refused and the message names the commit. |
| T2 | Integration | Boot 8 units together with the script that only reads. | Rocky Linux 8.10 container with the service installed by the role, firewalld, and uploads on; the units in a Debian 13 container | Each unit starts the program; the script, the image, and the program in its memory are equal to the published bytes, and its flash is unchanged. |
| T3 | Integration | Read the uploads of T2. Then boot one unit with a script whose upload path lies outside the upload directory. | Same | One file for each address of T2 in the upload directory; the other upload is refused, no file is created, and the program starts. |
| T4 | Integration | Boot one unit with the updating script from a blank flash, and let it boot twice. | Same | The flash holds the published image and program, both environments hold the MAC address of the unit and the published variable, and the second boot writes nothing and starts the program. |
| T5 | Integration | With the flash of T4, boot one unit after the socket and the service are stopped, and one while the firewall drops the requests. | Same | Each unit starts the program from its flash, within 60 s after the DHCP answer. |
| T6 | Integration | Boot one unit whose address is not in the client list. | Same | It receives no file and starts the program from its flash. |
| T7 | Integration | Run `tests/mutations.bash` with the three rows: other bytes in the published image, the upload path of T3 used in T2, and the update of the environment without the merge. | Same | The unchanged script passes; each row fails first at the comparison of T2, at the upload of T3, and at the MAC address of T4. |

Size of the test: 7 checks in one series of 4 runs with 8 units, 1 unchanged and 3 mutated, estimated at 20 minutes by the runs of the PSC version. Reruns allowed: a run made incomplete by the environment, a mutation whose expected failure was wrong and is corrected, and the series after a change of the test files.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-30T19:33:21Z (2026-12-30 11:33 PST) to 19:37:16Z | Containers on a Debian 13 host | Pass | U-Boot `v2026.10` was built with the upload command from an unchanged source, and a source without the commit was refused with a message that named it. |
| T2 | Same run as T1 | Rocky 8.10 container with the service installed by the role, firewalld, and uploads on; 8 units in a Debian 13 container with QEMU 10.0.13 | Pass | `tests/uboot-board.bash`: 79 of 79 checks for T1 to T6. Each of the 8 units started the program, the script, image, and program in its memory were equal to the published bytes, and no flash changed. The log SHA-256 begins `c4e585e6`. |
| T3 | Same run as T1 | Same | Pass | One upload for each of the 8 addresses. With the path outside the upload directory the server stored nothing, U-Boot reported the failed upload, and the program started. |
| T4 | Same run as T1 | Same, one unit from a blank flash | Pass | The flash held the published image and program, both environments held the MAC address of the unit and the published variable, and the second boot skipped both updates, wrote nothing, and started the program. |
| T5 | Same run as T1 | Same | Pass | With the service stopped the program started from flash within 1 s after the DHCP answer, and with the requests dropped by the firewall 33 s after it. |
| T6 | Same run as T1 | Same, a unit outside the client list | Pass | The unit received no file and started the program from its flash 33 s after the DHCP answer. |
| T7 | 2026-12-30T19:33:21Z (2026-12-30 11:33 PST) to 19:44:40Z | Same as T2 | Pass | `tests/mutations.bash` with the three rows: the unchanged script passed, and each row failed first at its expected check. The SHA-256 of the result file begins `2ecae9e3`. |

##### Closure Evidence

Completed 2026-12-30. The test, its test board, and the verification page landed in commit a0a708d. Observed 2026-12-30T21:46:11Z (2026-12-30 13:46 PST) after `git fetch`: `origin/master` is a6cab92, which differs from a0a708d only in this register, and the Rocky 8.10, Rocky 10.2, and Operator manual workflows of a6cab92 succeeded. Those workflows do not run `tests/uboot-board.bash`.

Before the series the script was run once with 2 units, and it passed. The series of T7 runs the unchanged script first, which is the run of T1 to T6. The logs and the SHA-256 values of the tested files are kept under `work/m24-evidence/generic/`.

Limits. U-Boot started from its file and not from the flash, and the first stage loader of a board is not emulated. The boot script and the flash layout are the test's own, so the test does not show that the boot script of a real device works. No real device has booted from this test or from the production host.

#### M25 - Debian 13 and Rocky Linux 10.3 support of the role and its tests

Origin: dae25fe / M25
Identity History: none
GitHub Issue: none
Status: In progress

##### Summary

Extend the role, the container tests, and the boot simulation from Rocky Linux 8.10 to Rocky Linux 10.3 and Debian 13, with the installation from the distribution package on Debian 13 and the installation from source on all three.

##### Scope

- The role on Rocky Linux 10.3: the source installation as on Rocky Linux 8.10.
- The role on Debian 13: a setting that selects the distribution package `atftpd` or the source installation. With the package, the role applies the same served directory, options, write protection, upload directory, and firewall rules as the source installation.
- The container tests of the role and the U-Boot boot test on each platform.
- The pages that state the supported platforms, and how to read the service log.

Out of scope: other distributions; a change of the atftp version of the distribution package; the production host, which stays on Rocky Linux 8.10; the monitoring IOC.

##### Completion Criteria

- On each platform and installation form, the role installs the service, a listed client downloads a published file, an unlisted client is refused, and an upload is stored only in the upload directory.
- The boot test passes against each of them.
- `service.check`, or a check of equal content for the package form, passes.

##### Dependencies And Decisions

No M or G dependency. D58 replaces D12, which limited the role verification to Rocky Linux 8.10. The points of the plan are D57.

Premise, observed on 2026-12-30 and 2026-12-31 in containers:

- The service installed from source on Rocky Linux 8.10 and 10.2 logs to the systemd journal without a setting. The container images hold no `rsyslog`, and the journal is kept in `/run/log/journal`, which a reboot empties.
- The Debian 13 package is atftp 0.8.0. It runs `/usr/sbin/in.tftpd` with `/etc/default/atftpd`, serves `/srv/tftp`, has multicast options and verbosity 5 by default, runs with a dynamic user, which makes systemd mount the file system read-only for it, and logs to the journal in `/var/log/journal`. It did not log a request for a missing file as an error.
- The newest Rocky Linux 10.3 image is 10.3, released on 2026-11-16; the repository moves from 10.2 to 10.3 before this work.
- The role installs packages with `dnf` only.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-31 (2026-12-30 PST), owner acceptance in session, with both points for the owner (D57)
Implementation Authorization: 2026-12-31 (2026-12-30 PST), owner authorization in session
Superseded Plan Artifacts: none

1. Separate the package and system steps of the role by distribution, and verify Rocky Linux 10.3. Closes with T1 and T4.
2. Add the source installation on Debian 13. Closes with T2 and T4.
3. Add the package installation on Debian 13, with a systemd drop-in for the account and the write protection. Closes with T3 and T4.
4. Let the container tests and the boot test take the platform as an argument. Closes with T1 to T4.
5. Update the pages. Closes with a second-person pass.

Points decided by the owner (D57):

- Firewall on Debian 13: firewalld, as on Rocky Linux, so that the role and its tests keep one form of rule.
- Order: the three steps can land one after the other, each with its tests.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run `tests/role.bash` and `tests/role-network.bash`. | Rocky Linux 8.10 and 10.3 containers | All planned checks pass on both. |
| T2 | Integration | Run the same with the source installation. | Debian 13 containers | All planned checks pass. |
| T3 | Integration | Run the same with the package installation. | Debian 13 containers | All planned checks pass, with the checks that need the source layout replaced by checks of equal content. |
| T4 | Integration | Run `tests/uboot-board.bash` against each platform and form. | Containers on this host | All planned checks pass on each of the four. |

Size of the test: 4 checks. By the recorded run times on Rocky Linux 8.10, the two role scripts and the boot test take about 20 minutes for one platform, so one round of four takes about 80 minutes.

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2027-01-01T00:05Z (2026-12-31 16:05 PST) to 00:45Z (16:45 PST) | Rocky 8.10 and 10.3 containers on a Debian 13 host | Pass | `tests/role.bash` 127 of 127 and `tests/role-network.bash` 30 of 30 checks on each platform. Logs: `step3/role-rocky-8.10.log`, `step3/role-rocky-10.3.log`, `step3/role-network-rocky-8.10.log`, `step3/role-network-rocky-10.3.log`. |
| T2 | 2026-12-31T23:46Z (15:46 PST) to 2027-01-01T00:02Z (2026-12-31 16:02 PST) | Debian 13 containers on a Debian 13 host | Pass | `tests/role.bash` 131 of 131 checks and `tests/role-network.bash` 30 of 30 with the source installation. A copy of the role that refused no package failed at `run with the atftpd package fails` (`step2/role-13-proof.log`). Logs: `step3/role-debian-13.log`, `step3/role-network-debian-13.log`. |
| T3 | 2026-12-31T23:27Z (15:27 PST) to 23:43Z (15:43 PST) | Debian 13 containers on a Debian 13 host | Pass | `tests/role.bash` 133 of 133 checks and `tests/role-network.bash` 30 of 30 with the package installation. Logs: `step3/role-13-package.log`, `step3/role-network-debian-13-package.log`. |
| T4 | 2026-12-31T23:43Z (15:43 PST) to 2027-01-01T00:45Z (2026-12-31 16:45 PST), between the other runs | Rocky 8.10, Rocky 10.3, and Debian 13 containers on a Debian 13 host | Pass | `tests/uboot-board.bash` 79 of 79 checks against each of the four: the two Rocky Linux releases and Debian 13 from source and from the package. Logs: `step3/uboot-board-rocky-8.10.log`, `step3/uboot-board-rocky-10.3.log`, `step3/uboot-board-debian-13.log`, `step3/uboot-board-debian-13-package.log`. |

##### Closure Evidence

This work is not closed. Step 1 is done: the package tasks, the package list, and the names of the distribution TFTP units of the role are separated by distribution family, and with that role T1 and the Rocky Linux part of T4 passed on Rocky Linux 8.10 and 10.3. Rocky Linux 10.3 needed no change of the role. The role gathers the minimum facts when a play does not: from 2026-12-31T05:12Z (2026-12-30 21:12 PST) a play with `gather_facts: false` installed the service on a Rocky Linux 8.10 container (`nofacts-8.10.log`). `tests/ioc.bash`, which uses the same role and test image, did not pass in the runs from 2026-12-31T06:07Z (2026-12-30 22:07 PST, `ioc-8.10.log`) and 06:37Z (22:37 PST): in each, 121 of 122 checks passed and `no executor runs after the start without the monitor directory` failed; one run between them passed all 129. The process list of the second failure shows that the check caught the executor of the IOC stopped before it, which was waiting for a `caput`: the test gave the stop a fixed 3 s and did not wait for the executor to end. This was a defect of the test, not of the role or of the faulty start. D59 removed the time limit for the executor to end after an orderly stop of the IOC. `docs/IOC_MONITORING.md` sets none, and `tests/ioc.bash` waits for that end after each stop, for at most 60 s. With these changes `tests/ioc.bash` passed 133 of 133 checks from 2026-12-31T06:50Z (2026-12-30 22:50 PST), and a copy with a process that does not end failed at `T6 the executor ends after a stop between two probes`. No file of `ioc/` is changed. The logs of the runs after the first failure are in `work/m25-evidence/ioc-cause/`. The logs of step 1 are kept under `work/m25-evidence/step1/`.

Step 1 is in commit dacdb9a, and the change of `tests/ioc.bash` and of `docs/IOC_MONITORING.md` in commit 6e61c22. Observed 2026-12-31T08:59:14Z (2026-12-31 00:59 PST) after `git fetch`: `origin/master` is 6e61c22, and the Rocky8.10, Rocky10.3, and Operator manual workflows of 6e61c22 succeeded.

With the changed `tests/ioc.bash`, each of the five rows of `tests/mutations.bash` that run it failed at its expected check, from 2026-12-31T07:34Z (2026-12-30 23:34 PST) to 07:59Z (23:59 PST). The other rows were not run after the change of the role and the test scripts; the whole series runs once after the last step.

Step 2 is done: the role installs the service from source on Debian 13, and T1, T2, and the source part of T4 passed with that role. The Make rules needed no change. The test logs that T1, T2, and T4 name are under `work/m25-evidence/`.

Step 3 is done: with `atftp_install_method` set to `package` the role installs the distribution package on Debian 13 and applies the same served directory, options, unit policy, upload directory, and firewall rules. The method of the Make rules is in commit 056f6e6. Step 4 is done by `ATFTP_PLATFORM`, which selects the platform of the container tests and the boot test. Three new checks of `tests/role.bash` have not been seen failing: the refusal of an unknown method, the refusal of the package method on a source installation, and the active socket after a rerun.

The pages of step 5 are updated. The Debian 13 commands of `docs/INSTALL.md`, both methods, and of the package recovery in `docs/UPDATE.md` and `docs/RECOVERY.md` ran in Debian 13 containers; the logs are under `work/m25-evidence/step5/`. The container images block the start of the socket during a package installation, so the effect of that start was not observed in these runs.

## Backlog

### Work

| ID | Work unit | Type | Status | Ready | Deps | Done when / Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| M17 | Many-client U-Boot emulation as a load generator | Milestone | Deferred | No | none | A trial shows that U-Boot clients, each with its own source address, run in the hundreds on one host and fetch files with the U-Boot TFTP command. [Detail](#m17---many-client-u-boot-emulation-as-a-load-generator). |

### Backlog Details

#### M17 - Many-client U-Boot emulation as a load generator

Origin: dae25fe / M17
Identity History: none
GitHub Issue: none
Status: Deferred

##### Summary

Find out whether lightweight emulated devices that run U-Boot can fetch files with the U-Boot TFTP command in the hundreds on one host, so that the server could be loaded with the client code of the devices instead of the atftp client.

##### Scope

A small trial of the U-Boot sandbox build (U-Boot as a Linux process) with one network namespace and one source address per client, and the reading of memory per process, distinct source addresses seen by the server, completed transfers, the slowest client time, and host CPU use at 10, 100, and 500 clients.

Out of scope: the capacity measurement with the atftp client (M13); device acceptance with real devices (M6); replacing the load generator of M13.

##### Completion Criteria

- One sandbox client, started in its own network namespace, downloads a published file and the SHA-256 equals the recorded value, with its own source address in the server log.
- The memory per process, the completed transfers, the distinct source addresses, the slowest client time, and the host CPU use are recorded at 10, 100, and 500 clients, with the statement whether the trial scales.

##### Dependencies And Decisions

Decision 2026-12-15: the capacity measurement continues with the atftp client on virtual machines as planned in M5 and M13; this work is recorded only and is not started. The differences between the atftp client and the device client are covered by M6.

Findings of a desk study on 2026-12-15, read from public sources and not measured: the sandbox build uses the same U-Boot TFTP code as a board (https://raw.githubusercontent.com/u-boot/u-boot/master/net/tftp.c); its raw-socket Ethernet driver needs root or the `CAP_NET_RAW` capability (https://docs.u-boot.org/en/latest/arch/sandbox/sandbox.html); a network namespace with a veth pair per client is the likely way to give each client its own source address, and creating namespaces needs root, which this host lacks; the built-in sandbox network driver only answers ARP and ping and cannot load a real server; QEMU microvm needs a rebuilt U-Boot and a process of about 100 to 300 MB per client (estimate); Renode runs in virtual time and has no documented way to reach hundreds of clients. Not confirmed: that a sandbox build runs without a console, which TFTP implementation the build uses, and the memory of one instance.

##### Implementation Plan

Plan Status: draft
Plan Acceptance: none
Implementation Authorization: none
Superseded Plan Artifacts: none

To be written when the work leaves the deferred state.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Integration | Run one sandbox client in its own network namespace against the server and compare the file with its recorded SHA-256. | A host where namespaces can be created, and the server | The file is whole and the server log shows the client's own source address. |
| T2 | Integration | Repeat at 10, 100, and 500 clients released together, and read the memory per process, distinct source addresses, completed transfers, slowest time, and host CPU use. | Same | The numbers show whether the trial scales to 500 clients. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | Not run | A host where namespaces can be created, and the server | Pending | The work is deferred. |
| T2 | Not run | Same | Pending | The work is deferred. |

##### Closure Evidence

None.
