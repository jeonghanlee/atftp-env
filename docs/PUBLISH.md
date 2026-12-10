# Publish a versioned file

Publish a file under a versioned name and point a fixed entry name at it, so clients always request one name while you switch the version behind it.

## Prerequisites

- An [installed service](INSTALL.md) with the socket active.
- Sudo access on the server.
- The `acl` package, which provides `getfacl` for the ACL inspection in step 9.
- The approved source file on the server.
- A client host with a checkout of this repository for the [download check](VERIFICATION.md).
- The default published root `/srv/tftp`. When the installation sets another `TFTPD_DIR`, use that value in every command.

## Publish the file

1. Create the directory that holds every version of the file, owned by `root`:

   ```bash
   sudo install -d -o root -g root -m 0755 /srv/tftp/<directory>
   ```

   `<directory>` is a directory name under the published root, for example one directory per file family. The command prints nothing and exits with status 0.

2. Compute the checksum of the approved source file:

   ```bash
   sha256sum <source_file>
   ```

   `<source_file>` is the path of the approved file. The first field of the output is `<checksum>`.

3. Copy the file into the directory under a versioned name:

   ```bash
   sudo install -o root -g root -m 0644 <source_file> /srv/tftp/<directory>/<name>-<version>
   ```

   `<name>` is the entry name that clients request, and `<version>` identifies this copy. The mode `0644` makes the copy readable by the service identity. The command prints nothing and exits with status 0.

4. Record the checksum next to the copy. Separate the checksum and the file name with two spaces:

   ```bash
   echo "<checksum>  <name>-<version>" | sudo tee -a /srv/tftp/<directory>/SHA256SUMS
   ```

   The command prints the line it appended.

5. In `/srv/tftp/<directory>`, compare the copy with its recorded checksum:

   ```bash
   cd /srv/tftp/<directory> && sha256sum --check --ignore-missing SHA256SUMS
   ```

   The line for the copy ends with `OK`. When it ends with `FAILED`, stop, copy the file again, and repeat this step before you create the symlink.

6. Optional: To keep a regular file that already has the entry name, for example a file published directly, move it out of the published root. Step 8 replaces the entry and does not keep the old file. To check the entry, run:

   ```bash
   ls -l /srv/tftp/<name>
   ```

   A line that starts with `-` shows a regular file. When the command reports that the entry does not exist, or the line starts with `l` (a symlink), skip the rest of this step. To move a regular file out, run:

   ```bash
   sudo mv /srv/tftp/<name> <retain_directory>/
   ```

   `<retain_directory>` is a directory outside the published root. The move prints nothing and exits with status 0.

7. Create a relative symlink to the copy under a temporary name in the published root. The command also replaces a `<name>.next` symlink that an interrupted run left behind:

   ```bash
   sudo ln -sfn <directory>/<name>-<version> /srv/tftp/<name>.next
   ```

   The command prints nothing and exits with status 0.

8. Rename the temporary symlink over the entry name. The rename replaces the entry in one step, and a transfer already in progress finishes with the version it started with, so the switch needs no maintenance stop:

   ```bash
   sudo mv -T /srv/tftp/<name>.next /srv/tftp/<name>
   ```

   The command prints nothing and exits with status 0.

9. Run the commands in [Inspect the published tree](PERMISSIONS.md#inspect-the-published-tree). Every command prints nothing.

## Verification

On the client host, from the repository root, download the entry name and compare it with the source file:

```bash
./tests/client.bash --host <server_ip> --remote <name> --expected <source_file>
```

`<server_ip>` is the server address and `<source_file>` is a local copy of the approved file. The output is one line that reports the byte count and the SHA-256 digest of the downloaded content:

```text
[PASS] download content matches; bytes=<byte_count>; sha256=<digest>
```

To return to an earlier version, follow the [rollback procedure](REVERT.md).
