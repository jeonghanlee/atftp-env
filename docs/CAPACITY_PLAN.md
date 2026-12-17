# Boot capacity measurement plan

Specify how the capacity of the download service for simultaneous device boots is measured. The requirement, the scenarios, and the evidence were fixed before any run; the results of the runs are kept in the milestone record.

## Requirement

### Load points

A load point is the number of clients that start their boot sequence against one server at once. The points follow the device groups of the facility layout (planned positions), from one small group up to all devices; they are measurement points, not a promised capacity. The point 200 is not a device group; it narrows where a limit lies between 80 and 360. The exact group sizes and device counts are kept in the owner's records and are not published here.

| Clients | Covers |
| --- | --- |
| 10 | one small device group |
| 30 | one larger device group |
| 80 | several groups together |
| 200 | between 80 and 360 |
| 360 | all groups of the larger area, at the larger group size |
| 400 | all devices |
| 500 | an upper point above all devices |

### Client profiles

Each client fetches its files one after another; the server sees many clients at once. Sizes are rounded.

| Profile | Files fetched | Total size |
| --- | --- | --- |
| BLM | boot script, kernel image, device tree, ramdisk | about 11 MiB |
| PSC, firmware update off | boot script, bitstream, firmware program | about 8 MiB |
| PSC, firmware update on | the three files above, boot image, environment | about 9 MiB |

At the end of its boot a PSC uploads a small text file of register values, named by its own address and overwritten at each boot. The upload is measured when uploads are on; the server setting that turns them on and off is separate work, and the shipped service is download-only.

The device mix is mostly PSC with a few BLM. A mixed load at N clients has about 5 percent BLM rounded to a whole client and at least 1, for example 20 BLM among 400 clients, and the other clients are PSC with the firmware update on, the heavier case. The exact device counts are kept in the owner's records.

### Client options

The block size is 1468, as observed for the U-Boot client in the QEMU test. Every other option is the default of the atftp client used as load generator and is recorded per run.

### Completion and pass rule

A client is complete when every file of its boot sequence is fully received and the SHA-256 of each equals that of the published file. For a PSC with uploads on, the upload is the last step: the client is complete when the server holds the uploaded file whole and its SHA-256 equals that of the file the client sent. The time of a client runs from its first read request to the end of its last file. Kernel start, root file system mounting, and application start are not measured here.

A client that does not complete is failed. The pass rule is:

- Zero failed clients.
- Every test is repeated 3 times and all 3 meet the rule.
- The slowest client completes within 60 s, the pass line.

A run over 60 s fails the pass line and is analysed. A run over 300 s is beyond what is acceptable, and a different way must be found. The exact time of every client and the records that explain it are kept for every run. Whether the pass line can be met, and what shortens the time, are results of the measurement, not assumptions.

## Scenarios

Each scenario has inputs, environment, observation, and expected result. No scenario assumes how the server queues or retries clients beyond its thread limit; the outcomes are observed and recorded.

### Conditions common to all scenarios

- The server is a Rocky Linux 8.10 host installed through the Ansible role with the shipped defaults, except for the settings a scenario names. The thread limit (`TFTPD_MAXTHREAD`) is at or above the number of clients unless the scenario says otherwise, and the log verbosity (`TFTPD_VERBOSE`) is 6.
- The published files are stand-in files with the names by role and the sizes of the profile, each with a SHA-256 recorded before the run. No real device image is published.
- The clients are real atftp clients run by a load generator on separate hosts on the client network of the server. Every run states the number of client hosts and how many clients each runs.
- A run starts from an idle server and ends when every client has completed or failed, or after 300 s, whichever is first.

### Calibration of the load generator

- Inputs: 10 and 30 clients of the PSC profile with firmware update off, started together, in two arrangements: all clients on one host address with different source ports, and one client per host address.
- Environment: the server and clients above, with the arrangements built on the same client hosts.
- Observation: the server log shows each client as a separate source address and port in both arrangements; the time of every client; the spread of the 3 repeats of each arrangement.
- Expected result: the slowest time and the median time of the two arrangements differ by no more than the spread among the 3 repeats of one arrangement. The arrangement used in every later scenario is chosen from this result; when they differ, the one closer to one client per device address is used and the difference is recorded.

### Baseline of one client per profile

- Inputs: one client of each profile (BLM, PSC with firmware update off, PSC with firmware update on), 3 repeats each.
- Environment: as the common conditions, with no other client.
- Observation: the time of each file and the total time of the client.
- Expected result: every run completes with every SHA-256 equal. The totals are the times of one client alone, against which every load result is read.

### Download load at the load points

- Inputs: the mixed profile at each of the 7 load points, and each single profile (BLM, PSC with firmware update off, PSC with firmware update on) at 80 and 400 clients, to separate the effect of the file size. All clients start together. The thread limit is at or above the number of clients.
- Environment: as the common conditions, with the arrangement chosen by the calibration.
- Observation: the time of every client and of each file, the result and SHA-256 of every file, timeouts, retries, and error text, and the server records of the evidence section.
- Expected result: each run meets the pass rule. A run that does not is analysed from its records, and the first load point at which the pass line is missed is the point where the option variation below applies.

### Simultaneous against staggered start

- Inputs: the mixed profile at 80 and 400 clients, started together, and with the start times spread evenly over a window of 10 s and of 60 s.
- Environment: as above.
- Observation: the time of every client from its own first read request, and the number of transfers the server runs at once, read from the server thread count sampled over the run (evidence section).
- Expected result: the effect of the spread on the slowest client is recorded for each window. The pass rule applies to every run.

### PSC upload

- Inputs: the mixed profile at 80 and 400 clients with the PSC upload attempted by every PSC at the end of its boot, with uploads off on the shipped download-only server. The same runs with uploads on are made only after the server setting that turns uploads on exists.
- Environment: as above. With uploads off, the shipped server refuses the write request.
- Observation: the answer to the write request and its time, the boot going on after the refusal, and the time of every client; with uploads on, also the SHA-256 of every uploaded file.
- Expected result: with uploads off, each PSC completes after its last download and the refused upload is recorded with its time. With uploads on, the completion rule includes the upload. The register dump of a PSC is lost when uploads are off, and this is stated in the results.

### Overload and recovery

- Inputs: a thread limit of 100, the shipped default, and 200 and 400 clients of the mixed profile started together; then, after the last client of the overload run has ended, 80 clients of the mixed profile.
- Environment: as above.
- Observation: for every client, whether it completed, failed, or was delayed, and when; the number of transfers the server runs at once, read from the sampled server thread count; the server and system state after the overload run.
- Expected result: the outcome of the clients beyond the limit is recorded as observed, without assuming a queue or a retry. After the overload run the 80 clients meet the pass rule and the server holds no stuck transfer, which shows the recovery.

### Options that bear on completion time

- Inputs: around the first load point at which the pass line is missed, one option varied at a time, with the others at the common values: the retry timeout (1 s, the default of 5 s, and 10 s), the block size (512 and 1468), and the spread of start times of the scenario above.
- Environment: as above, at that load point.
- Observation: the slowest and the median time of each setting, and the retries read from the server log and the client records.
- Expected result: the setting that shortens the slowest time, if any, is named with its measured effect. A setting that does not help is recorded as well.

## Evidence

Every run is named `<scenario>-<profile>-<clients>-<setting>-<repeat>`, and every file below carries that name. The setting is the value the scenario varies in that run, for example `retry1`, `window60`, `limit100`, or `uploadoff`; it is `base` when the scenario varies nothing. Each scenario is run 3 times; a result stands only when its records for all 3 runs exist.

Per client:

- The start time and the end time, to the millisecond, and the time of each file.
- The result, the SHA-256 of every received file, and any timeout, retry, or error text.
- For a PSC with uploads on, the SHA-256 of the file the server holds beside that of the file the client sent.

Per run:

- The server log at verbosity 6, at which the atftpd manual says the server logs the system load, the time between connections, and thread statistics such as files sent, files received, and aborts. The time of each client comes from the client records, not from this log.
- A packet capture on the server.
- The server CPU, memory, thread count, and network bytes, sampled over the whole run.
- The settings of the server and the load generator: the thread limit, the timeouts, the block size, the number of client hosts and clients per host, and the start spread.

Every run that misses the 60 s pass line gets a written analysis of its cause from these records. The analysis names the slowest clients, the file and the step on which they spent the time, and the retries, timeouts, or server limits that explain it.

## Boundary

The results of real atftp clients on virtual machines show the capacity of the server and the network under a given load shape. They do not replace the acceptance of the devices: a device may use a different block size, retry behavior, or address wait, which these runs do not reproduce.

The U-Boot client emulation under QEMU is used only at small counts, to compare one emulated client with the real atftp client of the baseline. It is not used as a load generator: one emulated client needs a virtual machine of its own, and its refusal handling differs, for example a refused download ends with a retry error after about a minute.

Device acceptance needs access to representative devices of each type and their boot information, and it states its own completion criteria; it is separate work.

## Follow-up work

The following work is not part of this plan and is registered separately:

- Execution of the scenarios above, which needs the client hosts and a load generator.
- A server setting that turns uploads on and off. Its name and its write restriction are not yet decided, and it must be reconciled with the published-tree policy, under which no file has a group or other write bit.
- Multicast boot, evaluated only when device and network support is established.
