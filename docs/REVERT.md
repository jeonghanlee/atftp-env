# Roll back a published file

Point the entry name of a published file back at an earlier version that remains in its directory under the published root.

## Prerequisites

- A file published with the [publication procedure](PUBLISH.md), with the earlier version kept in `/srv/tftp/<directory>`.
- Sudo access on the server.
- A client host with a checkout of this repository for the [download check](VERIFICATION.md).
- The approved copy of the earlier version on the client host.
- The default published root `/srv/tftp`. When the installation sets another `TFTPD_DIR`, use that value in every command.

## Roll back the file

1. List the versions in the directory:

   ```bash
   ls /srv/tftp/<directory>
   ```

   Pick the earlier file name, `<name>-<version>`, from the output.

2. In `/srv/tftp/<directory>`, compare the earlier version with its recorded checksum:

   ```bash
   cd /srv/tftp/<directory> && sha256sum --check --ignore-missing SHA256SUMS
   ```

   The line for the earlier version ends with `OK`. Stop when it ends with `FAILED`.

3. Create a relative symlink to the earlier version under a temporary name. The command also replaces a `<name>.next` symlink that an interrupted run left behind:

   ```bash
   sudo ln -sfn <directory>/<name>-<version> /srv/tftp/<name>.next
   ```

   The command prints nothing and exits with status 0.

4. Rename the temporary symlink over the entry name. A transfer already in progress finishes with the version it started with, so the switch needs no maintenance stop:

   ```bash
   sudo mv -T /srv/tftp/<name>.next /srv/tftp/<name>
   ```

   The command prints nothing and exits with status 0.

## Verification

On the client host, from the repository root, download the entry name and compare it with the approved copy of the earlier version:

```bash
./tests/client.bash --host <server_ip> --remote <name> --expected <earlier_file>
```

`<server_ip>` is the server address and `<earlier_file>` is the local approved copy of the earlier version. The output is one line that reports the byte count and the SHA-256 digest of the downloaded content:

```text
[PASS] download content matches; bytes=<byte_count>; sha256=<digest>
```
