# Install the TFTP service

Prepare a download-only Advanced TFTP service on Rocky Linux 8.10, Rocky Linux 10.3, or Debian 13.
Debian 13 offers two methods: the source installation of these steps, or the [package installation](#install-the-distribution-package-on-debian-13).
Run commands from the `atftp-env` repository root as the checkout owner. Make recipes use sudo internally.

## Prerequisites

- A supported host running systemd, with sudo access and package repository access.
- GitHub access for the upstream source checkout.
- An available listening address and UDP port; the default is all IPv4 interfaces on port 69.
- No other TFTP server on the host. On a Rocky Linux host with the distribution package `tftp-server`, stop and disable `tftp.socket` and `tftp.service`. On a Debian 13 host, stop and disable `tftpd-hpa.service`, and remove the package `atftpd` before a source installation, because it ships units of the same names.
- Approved client networks and firewall rules covering the complete TFTP exchange, including server-selected UDP transfer ports. When firewalld rules limit the client addresses, the zone itself must not list the `tftp` service, because that admits every source in the zone; `sudo firewall-cmd --zone=<zone> --list-services` shows the running list, and the same command with `--permanent` shows the list that the next reload or boot applies. Check both.
- On SELinux-enforcing hosts, an approved policy and contexts for the executable and published directory. Installation does not configure these.
- For initial installation, an environment checkout without an existing `atftp-src` directory. `make init` creates that upstream checkout.
- For an existing installation, use the [update procedure](UPDATE.md).

## Prepare and install the service

1. Install the build and service packages. Both commands of this step can also upgrade installed packages, such as `glibc` and `bash`; on a host that runs other services, review the `Upgrading` list before you confirm:

   ```bash
   sudo dnf install git make sudo tree which autoconf automake gcc gcc-c++ glibc-devel libtool flex binutils systemd
   ```

   Installation checks and tests use Bash 4.4 or later, coreutils, gawk, and diffutils:

   ```bash
   sudo dnf install bash /usr/bin/timeout gawk diffutils
   ```

   The command selects the timeout provider supplied by coreutils or coreutils-single.

   On Debian 13, install these packages instead:

   ```bash
   sudo apt-get update
   sudo apt-get install git ca-certificates make sudo tree debianutils autoconf automake gcc g++ libc6-dev
   sudo apt-get install libtool flex binutils systemd bash coreutils gawk diffutils
   ```

2. In `configure/CONFIG_SITE.local`, set site overrides before installation. Review the resolved variables in the [configuration reference](SERVICE.md). Keep programs and data on separate paths outside user home directories.

3. Prepare the service user and group, together with the published root:

   ```bash
   make service.setup
   ```

   Missing `atftp:atftp` accounts are created without a login shell. Existing accounts remain unchanged; user ID (UID) and group ID (GID) zero are rejected.

4. Review the prepared directory against [directory ownership and access](PERMISSIONS.md). The default published root is `/srv/tftp`, owned by `root:atftp`, mode `0755`. Preparation does not recursively change existing files. Keep programs and published data on separate paths.

5. Fetch the selected upstream source:

   ```bash
   make init
   ```

6. Build the selected source:

   ```bash
   make build
   ```

7. Install the programs, configuration, and units:

   ```bash
   make install
   ```

   Installation repeats account and directory preparation, installs root-owned programs under `/opt/atftp`, and enables the socket at boot. It does not start the socket. Any failure stops acceptance; correct the reported condition before proceeding.

## Install the distribution package on Debian 13

Serve with the package `atftpd` of Debian 13 under the site settings and unit policy of the source installation. These steps replace steps 1 and 5 through 7.

The package starts its socket when it is installed, with its own settings and not with yours: it serves `/srv/tftp` on all addresses. Admit no client in the firewall before step 4 of this section.

1. Install the server package and the tools of the installation:

   ```bash
   sudo apt-get update
   sudo apt-get install atftpd git ca-certificates make sudo tree debianutils systemd bash coreutils gawk diffutils
   ```

2. In `configure/CONFIG_SITE.local`, set the installation method beside your site overrides:

   ```text
   TFTPD_INSTALL_METHOD=package
   ```

3. Prepare the service user, group, and published root:

   ```bash
   make service.setup
   ```

   Then review the prepared directory as step 4 of [Prepare and install the service](#prepare-and-install-the-service) states.

4. Install the configuration and the unit drop-ins:

   ```bash
   make install
   ```

   Installation keeps the package and its files. It adds drop-ins to `atftpd.service` and `atftpd.socket` under `/etc/systemd/system`, writes `/opt/atftp/atftpd.conf`, and stops both units. The service does not read `/etc/default/atftpd`, which the package rewrites when it is configured again.

Continue with the verification below. The package has no `atftpd.bash` wrapper.

## Verification

Check installed state before starting the service:

```bash
make service.check
```

Require exit status zero and `PASS: installed service configuration`. The source and the package installation end with the same line. The [configuration reference](SERVICE.md) defines the installed and live properties checked.

The check does not start the socket or change service state. For initial installation, an enabled but stopped socket is expected. Installation checks do not establish client-network reachability or SELinux runtime access.

On a dedicated test system, follow the [verification procedures](VERIFICATION.md). Before admitting operational clients, complete [host acceptance](ACCEPTANCE.md) on the intended deployment.
