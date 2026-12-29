# Run the TFTP monitoring IOC

Start an EPICS Input/Output Controller (IOC) that downloads one small file from the Trivial File Transfer Protocol (TFTP) service at a fixed interval and serves the outcome as process variables (PVs). The [monitoring design](IOC_MONITORING.md) defines the PVs, the results, and the alarms.

The IOC is a client of the service, like a device. Run it on a host other than the TFTP server: a download on the server itself passes no network and no firewall rule. The monitor needs no compiled IOC program; the stock `softIoc` of EPICS base loads its files from the `ioc` directory of this repository.

## Prerequisites

- EPICS base 7 with `softIoc` and `caput`, and `ioc-runner`, on the IOC host.
- A checkout of this repository on the IOC host, in a path that the account of the IOC can read.
- Bash 4.4 or later, coreutils, and findutils on the IOC host.
- The packages of [step 1 of the installation](INSTALL.md#prepare-and-install-the-service), to build the atftp client.
- The address of the IOC host among the client addresses that the server admits. With the Ansible role, this is `TFTPD_CLIENT_NETWORKS`.
- A small [published file](PUBLISH.md) for the probe, and an approved copy of it that does not come from the server.
- A Channel Access server of the IOC that also listens on the loopback address `127.0.0.1`. The IOC accepts results only from there. When `EPICS_CAS_INTF_ADDR_LIST` is set, it must contain `127.0.0.1`. Other IOCs can run on the same host and use the same Channel Access port.

## Set up and start the monitor

1. From the root of the checkout, build the atftp client:

   ```bash
   make init
   ```

   ```bash
   make build
   ```

   The client is `atftp-src/atftp`.

2. Compute the digest of the approved copy of the probe file:

   ```bash
   sha256sum <approved_file>
   ```

   The first field of the output is `<digest>`.

3. Create the directory of the IOC and copy the example startup file into it:

   ```bash
   mkdir <ioc_directory>
   ```

   ```bash
   install -m 0755 ioc/st.cmd.example <ioc_directory>/st.cmd
   ```

   `<ioc_directory>` is an absolute path outside the checkout. The name of the directory is the name of the IOC, `<ioc_name>`.

4. In `<ioc_directory>/st.cmd`, set the first line to the absolute path of `softIoc`, and set each value:

   | Setting | Value |
   | --- | --- |
   | `TFTP_MONITOR_DIR` | Absolute path of the `ioc` directory of the checkout |
   | `TFTP_MONITOR_PREFIX` | Prefix of every PV, with its separator |
   | `TFTP_PROBE_HOST` | Host name or IPv4 address of the TFTP server |
   | `TFTP_PROBE_FILE` | Path of the probe file below the published root, without a leading slash |
   | `TFTP_PROBE_SHA256` | `<digest>` |
   | `TFTP_PROBE_CLIENT` | Absolute path of the atftp client of step 1 |
   | `TFTP_PROBE_WORK_DIR` | Absolute path of a directory for the received files, which the monitor creates |

   To change a default, add a line of the same form before the last line of the file:

   | Setting | Default | Meaning |
   | --- | --- | --- |
   | `TFTP_PROBE_PORT` | 69 | UDP port of the server |
   | `TFTP_PROBE_INTERVAL` | 60 | Seconds between the starts of two probes; longer than the bound |
   | `TFTP_PROBE_CLIENT_TIMEOUT` | 2 | Seconds that the client waits for each reply |
   | `TFTP_PROBE_BOUND` | 20 | Seconds after which a probe is ended; longer than 6 times the client timeout |
   | `TFTP_PROBE_STALE_LIMIT` | 180 | Seconds without a result until `Stale`; longer than the interval plus the bound |

5. Write the configuration of the IOC:

   ```bash
   ioc-runner generate --local <ioc_directory>
   ```

6. Let the services of your account run without a login:

   ```bash
   loginctl enable-linger "$(id -un)"
   ```

   `ioc-runner` in local mode runs the IOC under your account. Without this setting the IOC stops after your last logout, and no alarm reports it: the PVs only disconnect.

7. Install the IOC, enable its start at boot, and start it:

   ```bash
   ioc-runner --local install <ioc_directory>/<ioc_name>.conf
   ```

   ```bash
   ioc-runner --local enable <ioc_name>
   ```

   ```bash
   ioc-runner --local start <ioc_name>
   ```

   The first probe starts at once. When a file of the monitor is missing, `ioc-runner` reports that the IOC is crash-looping, and the log of the IOC names the file after `Can't open`. Correct `TFTP_MONITOR_DIR` or the checkout, and restart the IOC.

To change a setting later, edit `st.cmd` and restart the IOC:

```bash
ioc-runner --local restart <ioc_name>
```

## Respond to an alarm

`Failures` raises MINOR at the first failed probe and MAJOR at the third in a row. An alarm ends with the next successful probe. Read `ProbeResult` to select the check:

| Observation | Meaning | Check |
| --- | --- | --- |
| `ProbeResult` is `Timeout` | The server did not answer. | On the server, the state of `atftpd.socket`. Between the hosts, the network and the firewall. In the firewall of the server, a rule for the address of the IOC host. |
| `ProbeResult` is `ServerError` | The server answered with the error in `ProbeReason`. | With `File not found`, the published probe file and its name. |
| `ProbeResult` is `ContentMismatch` | The file has other bytes than the approved copy. | The published file. After an approved change of the file, set `TFTP_PROBE_SHA256` to the digest of the new approved copy and restart the IOC. |
| `ProbeResult` is `Unclassified` | The client ended in an unexpected way. | The log of the IOC, which holds the exit status and the output of the client. |
| `Stale` is 1 | No probe completed within the stale limit. The other PVs keep their last values with the severity INVALID. | The log of the IOC. A setting that breaks a rule stops the probes, and the log names it. |

A successful probe does not show the health of other published files or the capacity for many devices. See the [monitoring boundaries](MONITORING.md).

## Stop the monitor

1. Stop the IOC:

   ```bash
   ioc-runner --local stop <ioc_name>
   ```

   The probe client ends with the IOC, and the PVs disconnect.

2. Optional: Remove the installed configuration. The directory of the IOC stays.

   ```bash
   ioc-runner --local remove <ioc_name>
   ```

## Verification

1. Read the log of the IOC:

   ```bash
   ioc-runner --local -n 25 log <ioc_name>
   ```

   The log holds `iocRun: All initialization complete` and no line that begins with `tftp-probe:`.

2. Require `Linger=yes`, so that the IOC outlives your login:

   ```bash
   loginctl show-user "$(id -un)" -p Linger
   ```

3. In a shell with the EPICS environment, read the result:

   ```bash
   caget <prefix>ProbeResult <prefix>Failures <prefix>Stale <prefix>LastSuccess
   ```

   Require `Success`, `0`, `Current`, and a time of the last interval.
