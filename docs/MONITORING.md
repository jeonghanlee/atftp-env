# Service monitoring boundaries

The repository provides on-demand configuration checks and actual Trivial File Transfer Protocol (TFTP) downloads. A [monitoring IOC](IOC_OPERATION.md) runs such a download periodically; the installation of the service does not include it.

## Select the appropriate observation

| Observation | Interface | What it establishes | What it does not establish |
| --- | --- | --- | --- |
| Installed configuration | `make service.check` | Installed options, identity, ownership, effective units, endpoint, and boot enablement agree with site settings | Successful transfer from a client network |
| Running server policy | `make service.check` while the server runs | Actual executable, arguments, identity, socket endpoint, and read-only published-data mounts agree | Free disk space or transfer capacity |
| Unit state | `make sd_status` | Current systemd socket and service states | Correct downloaded contents |
| File availability | [Client download check](VERIFICATION.md#check-a-published-download), or periodically the [monitoring IOC](IOC_OPERATION.md) | The probe location can download the approved bytes | Health of every published file, internal process health, or simultaneous-device capacity |

## Read the service log

The server writes its messages through syslog, and the systemd journal holds them on Rocky Linux and Debian 13, for the source and the package installation. To read the messages of today, run:

```bash
sudo journalctl -u atftpd.service --since today
```

To follow new messages while a client downloads, run:

```bash
sudo journalctl -u atftpd.service -f
```

The journal survives a reboot only when the directory `/var/log/journal` exists. Without it the journal is kept in memory under `/run/log/journal`. To see which applies, run:

```bash
ls -d /var/log/journal
```

`TFTPD_VERBOSE` sets how much the server logs. A message appears only while the journal still holds it.

## Interpret socket activation state

An active `atftpd.socket` with an inactive `atftpd.service` is normal between requests. A download request can start the server, which exits after its configured idle timeout.

An active server alone does not establish successful downloads. Conversely, an inactive server alone does not establish an outage. Evaluate the socket state and use a real client download for transfer availability.

`sd_status` can return nonzero when one unit is inactive. Read both reported states. `service.check` is a configuration acceptance check; it is not a standalone availability alarm.

## Monitoring and capacity limits

TFTP uses User Datagram Protocol (UDP). The repository supplies no Hypertext Transfer Protocol (HTTP) status API. It supplies the files of an EPICS Input/Output Controller (IOC) that monitors the service from another host.

A periodic download probe needs an endpoint, approved file, expected contents, interval, timeout, and a defined response to failed or stale results. Disk capacity and other host-resource observations require separate checks.

`MAXTHREAD=100` limits concurrent server threads; it does not guarantee completion for 100 devices. Capacity depends on file sizes, client options, network conditions, server resources, and retransmissions.

The [EPICS IOC monitoring design](IOC_MONITORING.md) specifies the monitoring IOC, and the [operating page](IOC_OPERATION.md) starts it. The [milestone record](milestone-dae25fe.md) owns the simultaneous-boot measurement plan. Container functional verification does not establish production-device capacity.
