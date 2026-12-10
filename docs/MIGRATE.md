# Migrate an existing published tree

Inspect an existing published tree against the [publication rules](PERMISSIONS.md#publication-rules), correct each listed entry, and keep a record that restores every owner, mode, link target, and ACL.

## Prerequisites

- An [installed service](INSTALL.md).
- Sudo access on the server.
- The `acl` package, which provides `getfacl` and `setfacl`.
- A directory outside the published root, `<record_directory>`, that you can write to. It holds the record and any entry you move out of the tree.
- The default published root `/srv/tftp`. When the installation sets another `TFTPD_DIR`, use that value in every command.

## Migrate the tree

1. Record the owner, group, mode, and link target of every entry:

   ```bash
   sudo find /srv/tftp -printf '%m %u:%g %p -> %l\n' > <record_directory>/tree-before.txt
   ```

   The command prints nothing and exits with status 0.

2. Record the ACL of every entry:

   ```bash
   sudo getfacl -R -p /srv/tftp > <record_directory>/acl-before.txt
   ```

   The command prints nothing and exits with status 0.

3. Run the commands in [Inspect the published tree](PERMISSIONS.md#inspect-the-published-tree) and note every listed `<path>`. The commands change nothing.

4. Correct each listed entry with the matching command. Each command prints nothing and exits with status 0:

   a. To remove a group or other write bit:

      ```bash
      sudo chmod go-w <path>
      ```

   b. To hand an entry to `root`:

      ```bash
      sudo chown root:root <path>
      ```

   c. To remove an extended ACL:

      ```bash
      sudo setfacl -b <path>
      ```

   d. To take an entry whose name starts with a dot, or a broken symlink, out of the tree:

      ```bash
      sudo mv <path> <record_directory>/
      ```

   e. To replace an absolute symlink or a symlink that resolves outside the root with a relative one inside it:

      ```bash
      sudo ln -sfn <relative_target> <path>
      ```

      `<relative_target>` is the path of an existing file, relative to the directory that holds the symlink.

5. Run the commands in [Inspect the published tree](PERMISSIONS.md#inspect-the-published-tree) again. Every command prints nothing.

6. Optional: To undo a correction, read the entry in `tree-before.txt` and restore it:

   a. To restore the owner, group, and mode of `<path>` to `<owner>:<group>` and `<mode>`:

      ```bash
      sudo chown <owner>:<group> <path>
      sudo chmod <mode> <path>
      ```

   b. To put a moved entry back:

      ```bash
      sudo mv <record_directory>/<entry_name> /srv/tftp/
      ```

   c. To point a symlink at its recorded target `<old_target>`:

      ```bash
      sudo ln -sfn <old_target> <path>
      ```

   d. After every moved entry is back, restore every ACL from the record:

      ```bash
      sudo setfacl -P --restore=<record_directory>/acl-before.txt
      ```

   e. After a full undo of every correction, compare the tree with the record. The command prints nothing:

      ```bash
      sudo find /srv/tftp -printf '%m %u:%g %p -> %l\n' | diff - <record_directory>/tree-before.txt
      ```

## Verification

Step 5 shows the result of the migration: every inspection command prints nothing. Then download an approved file from a client host, from the repository root, as described in the [download check](VERIFICATION.md):

```bash
./tests/client.bash --host <server_ip> --remote <published_file> --expected <approved_file>
```

`<server_ip>` is the server address, `<published_file>` is the relative TFTP path of a published file, and `<approved_file>` is a local approved copy. The output is one line that reports the byte count and the SHA-256 digest of the downloaded content:

```text
[PASS] download content matches; bytes=<byte_count>; sha256=<digest>
```
