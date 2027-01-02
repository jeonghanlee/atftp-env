# Terms and abbreviations

These terms describe the service, verification interfaces, and planned monitoring work.

| Term | Meaning |
| --- | --- |
| ACL | Access control list: additional filesystem access rules beyond owner, group, and mode bits. |
| CI | Continuous integration: automated build and verification jobs. |
| Device directory | A directory directly below the published root that holds the boot files of one device family, such as `device1`; the Ansible role creates those named in `TFTPD_DEVICE_DIRS`. |
| Drop-in | A systemd file in a `<unit>.d` directory that changes settings of a unit without replacing the unit file. |
| Entry symlink | A relative symlink in the published root whose name clients request and whose target is a versioned file. |
| EPICS | Experimental Physics and Industrial Control System. |
| GID | Group ID: the numeric identity of a Unix group. |
| Host acceptance | Verification on the intended deployment host and client network before operational admission. |
| HTTP | Hypertext Transfer Protocol; this repository supplies no HTTP status API. |
| Installation method | `source`, which builds `atftpd` from the upstream release, or `package`, which serves with the Debian package `atftpd`. |
| IOC | Input/Output Controller in EPICS; the monitoring IOC of this repository is specified in the [EPICS IOC monitoring design](IOC_MONITORING.md) and started with the [operating page](IOC_OPERATION.md). |
| Published root | The directory configured by `TFTPD_DIR` from which the server serves files. |
| PV | Process variable exposed by an EPICS control system. |
| Socket activation | systemd holds a listening socket and starts the associated service when a request arrives. |
| TFTP | Trivial File Transfer Protocol, used here for file downloads. |
| Transfer port | A server-selected UDP port used for a TFTP transfer after the initial request. |
| UDP | User Datagram Protocol, the transport used by TFTP. |
| UID | User ID: the numeric identity of a Unix user. |
| Upload directory | The one directory, directly below the published root or inside a device directory, named by `TFTPD_UPLOAD_DIR`, in which the server stores client uploads when `TFTPD_UPLOAD` is `1`. |
