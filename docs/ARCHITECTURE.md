# TFTP service architecture

## Service and transfer model

Advanced TFTP serves files from a root-managed directory on Rocky Linux 8.10 and 10.3 and on Debian 13. systemd supplies the UDP socket and service identity. By default the service's read-only filesystem view prohibits uploads. The `TFTPD_UPLOAD` setting permits them into one directory.

## Source and provisioning flow

The source and configuration paths feed installation and socket activation:

```text
configure/RELEASE -> upstream v0.8.1 -> build -> /opt/atftp
configure/CONFIG_SITE -> templates -> configuration and systemd units
service.setup -> atftp account and /srv/tftp
atftpd.socket -> UDP request -> atftpd.service -> published file -> client
```

## Installed component locations

The default installation separates programs, unit definitions, and published data:

```text
/opt/atftp/                 programs and configuration
  bin/atftp                client
  sbin/atftpd              server
  atftpd.conf              server options
  atftpd.bash              systemd control wrapper
/etc/systemd/system/       service and socket units
/srv/tftp/                 published data
```

## UDP request and transfer

The default socket listens on all IPv4 interfaces at UDP port 69. TFTP transfers also use server-selected UDP transfer ports. Deployment network and firewall rules must permit the TFTP exchange; this repository does not alter host firewall rules.

## Socket and service responsibilities

`atftpd.socket` owns the listening endpoint and is enabled for boot. `atftpd.service` consumes the socket through standard input and runs with explicit `User` and `Group` settings. The server uses its inetd-compatible mode; `--daemon`, `--user`, `--group`, and `--port` are not included in the service options.

The service uses `NoNewPrivileges`, `ProtectSystem=strict`, `ReadOnlyPaths` for its TFTP directory, `ProtectHome`, and `PrivateTmp`. A writable file inside the TFTP directory remains read-only inside the service. With `TFTPD_UPLOAD=1` the unit also carries `ReadWritePaths` for the upload directory, the one place where the server can write; see the [upload directory exception](PERMISSIONS.md#upload-directory-exception-and-limits). Published symlinks must not point outside the intended data directory; the server is not a chroot environment.

Programs and configuration remain root-owned. Installation creates the service identity and data directory before installing units. Uninstall preserves published data and the service identity.

## Supported operating systems

| Concern | Rocky 8.10 | Rocky 10.3 | Debian 13 |
| --- | --- | --- | --- |
| Package tool | dnf | dnf | apt |
| Installation method | source | source | source or package |
| Service manager | systemd | systemd | systemd |
| Continuous integration (CI) base image | rockylinux/rockylinux:8.10 | rockylinux/rockylinux:10.3 | none |

With the package method the server is `/usr/sbin/in.tftpd` of the package `atftpd`, and the repository adds drop-ins to the units of the package instead of installing units of its own. `/opt/atftp` then holds the server options only.

## Configuration and template inputs

| File | Values |
| --- | --- |
| configure/RELEASE | Upstream URL, tag, and version |
| configure/CONFIG_SITE | Installation path, identity, endpoint, and TFTP options |
| configure/CONFIG_SYSTEMD | Derived unit filenames |
| configure/CONFIG_VARS | Derived source path and documentation URL |
| configure/*.local | Local overrides, excluded from Docker builds |

See [directory access](PERMISSIONS.md) for ownership and [monitoring boundaries](MONITORING.md) for interpreting runtime state. The [glossary](GLOSSARY.md) defines protocol and identity terms.
