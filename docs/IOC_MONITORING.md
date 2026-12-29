# EPICS IOC monitoring design

This page specifies how an Experimental Physics and Industrial Control System (EPICS) Input/Output Controller (IOC) monitors the Trivial File Transfer Protocol (TFTP) service. The monitor performs an actual download over User Datagram Protocol (UDP) and validates the bytes it receives. The `ioc` directory of the repository holds the IOC that follows this design; the [operating page](IOC_OPERATION.md) starts it.

A successful probe shows that one client path can download one approved file with the expected content. It does not show disk capacity, internal process health, the health of other published files, or the capacity for simultaneous device boots. See [service monitoring boundaries](MONITORING.md) for those limits.

## Download probe

One probe is one execution of the shipped atftp client that requests the probe file from the configured endpoint and then validates the received file. The probe runs the same client that the [client download check](VERIFICATION.md#check-a-published-download) uses.

### Probe settings

| Setting | Meaning | Rule |
| --- | --- | --- |
| Endpoint | Server address and UDP port of the TFTP service | The port defaults to 69. |
| Probe file | Relative path of one published file | The path is relative and contains no `..`. |
| Expected content | SHA-256 digest of the approved bytes of the probe file | The digest comes from an independently approved copy, never from the server. |
| Interval | Time between the starts of two probes | The interval is longer than the execution bound, so probes do not overlap. |
| Client timeout | Seconds the client waits for each reply, passed as `--tftp-timeout` | The client makes 6 attempts, so it gives up after 6 times this value. |
| Execution bound | Seconds after which the probe executor ends the client | The bound is longer than 6 times the client timeout. |

The execution bound caps one probe whatever the client does. In the observed cases the client ended by itself within 6 times the client timeout.

### Probe execution

1. The executor runs the client as `atftp --tftp-timeout <client timeout> --get --remote-file <probe file> --local-file <work file> <host> <port>` under the execution bound.
2. The work file has a name that no earlier probe used, even in an earlier IOC run: the name includes the IOC process id and the start time of the probe. It lies in a directory that only the executor writes. After each probe, whatever the result, the executor removes the work file and every other file of a probe in that directory that is older than the execution bound, because no running client keeps a file that long.
3. When the client ends, the executor reads its exit status and its output.
4. Only when the exit status is 0, the executor computes the SHA-256 digest of the received bytes and compares it with the expected digest.
5. The executor classifies the result in the order of the table below: the comparison of step 4 decides between Success and Content mismatch, the exit status and output decide the failures, and any other outcome is an unclassified failure.

The client leaves a zero-byte work file after a failed transfer. The file size alone never shows success.

### Observable results

Each row lists what the executor sees. The atftp 0.8.1 client was run against the service on a test server for a download of an existing file, a download of a file that does not exist, and a request to a UDP port with no listener. Those runs give the exit status, the client output, and the work file of the success, server error, and timeout rows. The shipped download check ran once against the same service with the approved bytes and once with an expected file that differs by one byte; the second run gives the content mismatch row.

| Result | Exit status | Client output | Work file |
| --- | --- | --- | --- |
| Success | 0 | none | received bytes with the expected digest |
| Content mismatch | 0 | none | received bytes with another digest |
| Server error | 255 | `tftp: error received from server <File not found>` and `tftp: aborting` | zero bytes |
| Timeout | 255 | 6 lines `timeout: retrying ...`, then `tftp: aborting` | zero bytes |
| Unclassified failure | any other value, including 124 from the bound | anything else | any |

- **Success:** the transfer ends with exit status 0 and the digest of the received bytes equals the expected digest. The shipped download check took 29 ms for the 53-byte probe file.
- **Content mismatch:** the transfer ends with exit status 0 and the digests differ. The shipped download check produced it: it did not report a client failure, and it failed on the comparison with `download content differs from the expected file`. The probe never reports success on size or name.
- **Server error:** the server answers with an error message. The text between `<` and `>` is the server's reason and is recorded with the result. The `File not found` reason was observed; other reasons were not. The client ended within the same second.
- **Timeout:** the server sends no reply, so the client repeats the request and then gives up after 6 attempts. The client ended after 6 s, 12 s, and 18 s with a client timeout of 1 s, 2 s, and 3 s, always with 6 retry lines.
- **Unclassified failure:** any outcome that matches no row above, such as the executor ending the client at the execution bound (exit status 124), a client that cannot run, or an exit status other than 0 and 255. No run produced it; the row follows from the classification order.

A server error and a timeout both end with exit status 255. Only the client output tells them apart: a line `tftp: error received from server` marks a server error, and the retry lines without it mark a timeout.

### Limits of the probe

- The probe checks one file. A match does not show that any other published file is intact.
- A work file of zero bytes is not a separate result: the exit status decides before the content is read.
- With socket activation the server starts at the first request after an idle period. The first probe after idle includes that start-up time inside its observed time.

## Status process variables

A process variable (PV) is a named value that an IOC serves to its clients. Each name below is a suffix; the full name is the site prefix macro `$(P)` followed directly by the suffix. The IOC serves the PVs of one probe target; a second target needs a second prefix.

| PV suffix | Record type | Content |
| --- | --- | --- |
| `ProbeResult` | `mbbi` | Result of the last completed probe: 0 Success, 1 ContentMismatch, 2 ServerError, 3 Timeout, 4 Unclassified. |
| `ProbeReason` | `stringin` | The server's reason text of the last server error, cut to its first 39 characters, empty for every other result. |
| `ProbeElapsed` | `ai` | Seconds that the last completed probe took. |
| `Failures` | `longin` | Number of consecutive completed probes with a result other than Success. A Success sets it to 0. |
| `LastSuccess` | `stringin` | UTC time of the last Success in ISO 8601 form, such as `2026-12-20T08:16:00Z`. |
| `SuccessAge` | `ai` | Seconds since the last Success. |
| `ResultAge` | `ai` | Seconds since the last completed probe, or since IOC start before the first one completes. |
| `Stale` | `bi` | 0 Current, 1 Stale. The value is 1 when `ResultAge` exceeds the stale limit. |

The status PVs are read-only to clients. The executor connects to the IOC that started it, at the loopback address and the TCP port of that IOC, so another IOC on the host does not take its results. The probe executor writes the probe results: `ProbeResult`, `ProbeReason`, `ProbeElapsed`, `Failures`, and `LastSuccess`. The IOC computes `SuccessAge`, `ResultAge`, and `Stale` itself, from the completion time and the Success time that the executor records, and on its own clock whether or not the executor makes progress, as the Scheduling section states.

A `stringin` value is a 40-byte array, so it holds 39 characters and the terminating null. `LastSuccess` needs 20 characters and fits. A server reason longer than 39 characters is cut to its first 39 characters; the cut does not change `ProbeResult`.

## Default settings

The settings of the probe table have these defaults. Two more settings belong to the alarm rules below, and one to the age rule of the Scheduling section.

| Setting | Default | Rule it satisfies |
| --- | --- | --- |
| Interval | 60 s | Longer than the execution bound. |
| Client timeout | 2 s | The client gives up after 6 times this value, 12 s. |
| Execution bound | 20 s | Longer than 6 times the client timeout. |
| Stale limit | 180 s | 3 times the interval, and longer than the interval plus the execution bound (80 s). |
| Age update period | 1 s | Short against the stale limit, so `Stale` turns 1 at most 1 s after the limit is exceeded. |
| Failures for MINOR | 1 | Raises the `Failures` severity to MINOR. |
| Failures for MAJOR | 3 | Raises the `Failures` severity to MAJOR. |

The stale limit stays longer than the interval plus the execution bound, so a healthy monitor never reports Stale between two probes.

## Scheduling

1. The first probe starts as soon as the IOC finishes initialization.
2. Each later probe starts one interval after the start of the previous probe, not after its end. The probe duration does not shift the schedule.
3. At most one probe runs at a time. The execution bound is shorter than the interval, so the next start never finds a probe in flight.
4. Every completed probe, whatever its result, updates the probe result PVs in one step and records its completion time; a Success also records the Success time. The age update of item 5 then runs at once, so `ResultAge` is 0, `SuccessAge` is 0 after a Success, and `Stale` is evaluated in the same step.
5. Once per age update period, the IOC sets `ResultAge` to the seconds since the last completed probe, or since IOC start before the first one completes. It sets `SuccessAge` to the seconds since the last Success, and leaves it undefined before the first Success. It then evaluates `Stale`. The ages advance whether or not the executor makes progress. `Stale` turns 1 at most one age update period after `ResultAge` exceeds the stale limit.

With the defaults, the third consecutive Timeout result raises `Failures` to MAJOR 2 intervals plus one probe duration after the first failed probe starts: 2 × 60 s + 12 s = 132 s. A result that fails faster raises it earlier.

## Stale results

A result is stale when no probe has completed for longer than the stale limit. It happens when the executor stops making progress, for example when it is suspended or when a completed result is never delivered.

- `Stale` becomes 1 and raises a MAJOR alarm.
- The monitor sets the severity of `ProbeResult`, `ProbeReason`, `ProbeElapsed`, `Failures`, `LastSuccess`, and `SuccessAge` to INVALID. Their values stay as the last probe left them, and the severity tells the reader not to treat them as current.
- A stale result and a failed probe are different outcomes. A failed probe completes and counts in `Failures`; a stale result is the absence of any completed probe.
- The next completed probe, with any result, ends the stale state. The result then follows the alarm rules below.

## Startup and shutdown

- **Startup:** a startup command that fails, such as the load of a missing database, ends the IOC before the first probe. In a complete start, every status PV except `Stale` and `ResultAge` is undefined until the first probe completes. `LastSuccess` and `SuccessAge` stay undefined until the first Success, so with a service that is down from the start they stay undefined and INVALID while the other status PVs are defined. An undefined record has the severity INVALID, because the undefined-value severity of a record defaults to INVALID. `Stale` is 0, and `ResultAge` counts from IOC start, so a first probe that never completes turns `Stale` to 1 after the stale limit.
- **Shutdown:** the IOC serves no PVs afterwards, and within one second the executor ends a running client, removes the work file, and ends itself. A client of the PVs sees a disconnected channel, not a stale value. `Stale` describes only a running IOC.
- **Restart:** the IOC saves no value across a restart. `Failures` starts undefined and counts from the first completed probe.
- **Exit without the orderly stop:** a kill signal, a crash, or a power loss runs none of the shutdown steps, so a client or a work file can remain. The executor starts the client under a separate process that enforces the execution bound, for example the `timeout` command, so a client left behind ends within the execution bound after its start without the IOC. `tests/ioc.bash` kills the IOC and the executor while the atftp client runs: the client went on, and none was left after the execution bound. A work file left behind never reaches a probe, because each probe uses a new name, and it is removed by the cleanup of a later probe once it is older than the execution bound. The restart then follows the rules above.

## Alarm behavior and recovery

| PV | Condition | Severity |
| --- | --- | --- |
| `Failures` | 1 or 2 | MINOR |
| `Failures` | 3 or more | MAJOR |
| `Stale` | 1 | MAJOR |
| Every status PV except `Stale` and `ResultAge` | Undefined, or stale | INVALID |

- `ProbeResult`, `ProbeReason`, `ProbeElapsed`, `LastSuccess`, `SuccessAge`, and `ResultAge` raise no alarm of their own while their value is defined and current.
- Every result other than Success counts the same way in `Failures`, including a content mismatch.
- An alarm does not latch. The first Success sets `Failures` to 0 and clears the severity of every status PV in the same processing of the record chain, so recovery takes one completed probe.
- The failure thresholds belong to the `Failures` record (`HIGH`, `HSV`, `HIHI`, `HHSV`, and a `HYST` of 0). The `Stale` record raises its MAJOR alarm through `OSV`. The stale limit is the setting of the table above.

## Scenarios and acceptance tests

In every scenario the next probe starts one interval after the previous start, except after a restart, where the first probe starts at once. The acceptance tests run against a real IOC and the real service, and `tests/ioc.bash` runs them.

| Scenario | Trigger on the real service | PV values and alarm | Acceptance test |
| --- | --- | --- | --- |
| Success | The service is healthy and the probe file has the approved bytes. | `ProbeResult` 0, `ProbeReason` empty, `Failures` 0, `Stale` 0, every severity NO_ALARM. | Run the IOC for 2 intervals and read the PVs. |
| Timeout | A firewall rule on the server drops UDP port 69 from the IOC host. | `ProbeResult` 3, `ProbeElapsed` near 6 times the client timeout, `Failures` rises by 1 per probe, MINOR at 1 and MAJOR at 3. | Add the rule, read the PVs after 3 failed probes, then remove the rule. |
| Server error | The published probe file is removed or renamed. | `ProbeResult` 2, `ProbeReason` holds the server's text cut to 39 characters, `Failures` and alarms as for Timeout. | Rename the file on the server and read the PVs after 3 probes. |
| Content mismatch | The probe file is replaced by other bytes under the same name. | `ProbeResult` 1, `ProbeElapsed` is short, `Failures` and alarms as for Timeout. | Publish other bytes under the probe name and read the PVs after 3 probes. |
| Stale | The probe executor is suspended, so no probe completes. | `ResultAge` keeps rising, and so does `SuccessAge` once a Success has occurred. Once `ResultAge` exceeds the stale limit, `Stale` is 1 with MAJOR within 1 s, and the six PVs of the stale section are INVALID with their last values. | Suspend the executor, wait until `ResultAge` reaches the stale limit plus 2 age update periods (182 s), read the PVs, then resume it. |
| Shutdown and restart | The IOC is stopped while a probe runs, then started again. | No client process and no work file remain after the stop. After the start, the status PVs are undefined and INVALID until the first probe completes. | Stop the IOC during a Timeout probe, check for leftovers, start it, and read the PVs at once. |
| Exit without the orderly stop | The IOC process is ended with a kill signal while a probe runs, then started again. | A client may remain for at most the execution bound after its start, then ends by itself. After the start, the status PVs are undefined and INVALID until the first probe completes, and the first probe starts at once. | Start a Timeout probe and check that the parent process of the client is the process that enforces the execution bound, not the IOC. Kill the IOC, check that no client remains after the execution bound, start the IOC, read the PVs at once, and check after the second probe that the work directory holds no file older than the execution bound. |
| Recovery | The fault of one of the scenarios above is removed. | The first Success sets `Failures` to 0 and clears every severity, including after a stale state. | Remove the fault and read the PVs after one interval plus one probe duration. |
