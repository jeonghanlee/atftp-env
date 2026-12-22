# Directory ownership and access

The service reads published files using its configured user and group. Local filesystem permissions control that access; the systemd service supplies a read-only view of published data. With `TFTPD_UPLOAD=1`, one upload directory in that view is writable.

## Installed ownership and modes

Defaults apply unless the retained site configuration overrides them.

| Object | Owner and group | Mode or requirement | Managed by |
| --- | --- | --- | --- |
| Service identity | User `atftp`, group `atftp` | Nonzero user ID (UID) and group ID (GID); missing users receive a non-login shell | `service.setup` |
| Program installation | `root:root` | No group or world write access; executable targets and parent directories must be protected | Installation and `service.check` |
| Server configuration | `root:root` | Generated `atftpd.conf`: `0644` | `conf_install` |
| Control wrapper | `root:root` | Generated `atftpd.bash`: `0755` | `conf_install` |
| Published root | `root:atftp` | Default `/srv/tftp`: `0755`; the root itself must not be a symlink | `service.setup` |
| Published file | `root:root` in the publication example | `0644`; readable by the service identity | Operator |
| Published subdirectory | Operator-managed | Traversable by the service identity; ownership and mode require operator inspection | Operator |
| Upload directory | `atftp:atftp` | Default `/srv/tftp/upload`: `0755`; created only with `TFTPD_UPLOAD=1`; must not be a symlink. `TFTPD_UPLOAD_DIR` can place it inside a device directory, which `root` owns and which must not be a symlink | `service.setup` |
| Uploaded file | `atftp:atftp` | `0644`; created or replaced by a client write request | Server |

Preparing the service creates missing accounts and applies ownership and mode to the published root. With `TFTPD_UPLOAD=1` it also creates the upload directory with the ownership and mode above. When the device directory that holds it is missing, preparation creates that directory as `root:root` with mode `0755`; an existing one stays unchanged. Existing accounts remain unchanged. Preparation does not recursively repair published files or subdirectories.

## Publication and access boundaries

Root publishes files through the [operating procedure](USER_GUIDE.md). Replacing a file in place includes a maintenance stop and an approved recovery copy outside the published tree. Switching an entry symlink to another version with the [publication procedure](PUBLISH.md) needs no stop.

The service identity needs read access to each file and traversal access to its parent directories. The server does not run in a chroot environment, so the [publication rules](#publication-rules) limit what the tree can contain. Publish and roll back versioned files with the [publication procedure](PUBLISH.md) and the [rollback procedure](REVERT.md).

`ProtectSystem=strict` and `ReadOnlyPaths` prohibit TFTP writes to the published tree, including files that are writable on the host. With `TFTPD_UPLOAD=1`, `ReadWritePaths` exempts the upload directory alone. These protections do not prevent a local publisher from changing host files.

Unix permissions do not authenticate TFTP clients. The default `0755` directory and `0644` file modes also allow other local users to read published files. Approved network access depends on deployment firewall policy.

## Publication rules

Operators with sudo privileges publish by copying files. No separate publisher account exists. The rules below apply to every entry under the published root.

| Rule | Reason |
| --- | --- |
| Files are `root:root` with mode `0644`; directories below the published root are `root:root` with mode `0755`. The published root stays `root:atftp` with mode `0755`. | The service identity reads through the other-read and other-execute bits. |
| No file or directory has a group or other write bit. | A writable tree lets local users change the bytes that clients receive. |
| Symlinks are relative and resolve inside the published root. | The server follows a symlink that points outside the root and returns its target. |
| No name starts with a dot. | The server returns files below a dot directory such as `.git`. |
| No file or directory has an extended ACL entry. | An ACL grants access without changing the owner and group modes that the other checks read; a read ACL let the server return a file with mode `0600`. |

## Upload directory exception and limits

With `TFTPD_UPLOAD=1`, the upload directory and the files in it are the one exception to the ownership rule: the service identity owns them. They carry no group or other write bit, and every other publication rule applies to them.

A client stores a file by sending a write request for `<TFTPD_UPLOAD_DIR>/<name>`. The server refuses a write request for every other path, including a published file with a write bit on the host and a name that leaves the upload directory through `/../`.

The upload directory lies inside the published root, and the server does not identify clients. Every client that the network policy admits can therefore:

- Fill the file system that holds the upload directory.
- Replace a file that another client stored.
- Download every stored file.

With `TFTPD_UPLOAD=0`, an existing upload directory and its files stay in place. A server started after that change refuses write requests to them; the [setting change](SERVICE.md#site-configuration-values) includes the restart.

## Inspect the published tree

Run these read-only commands before and after each publication. Each command lists violations, and a compliant tree prints nothing. The commands change no ownership, mode, or content, so run them on an existing tree before correcting anything by hand.

To list entries with a group or other write bit, excluding symlinks, whose mode is always `0777`:

```bash
sudo find /srv/tftp -not -type l -perm /022
```

To list entries whose name starts with a dot:

```bash
sudo find /srv/tftp -mindepth 1 -name '.*'
```

To list absolute symlinks:

```bash
sudo find /srv/tftp -type l -lname '/*'
```

To list symlinks that resolve outside the published root:

```bash
sudo find /srv/tftp -type l -exec sh -c 'case $(realpath "$1") in /srv/tftp/*) ;; *) echo "$1";; esac' sh {} \;
```

To list broken symlinks:

```bash
sudo find /srv/tftp -xtype l
```

To list entries that `root` does not own, on a tree without an upload directory:

```bash
sudo find /srv/tftp -not -user root
```

On a tree with an upload directory, the command above also lists that directory and its files, which the service identity owns; this includes a directory that stays in place after a change to `TFTPD_UPLOAD=0`. Use this command instead, to list entries outside the upload directory that `root` does not own:

```bash
sudo find /srv/tftp -path /srv/tftp/upload -prune -o -not -user root -print
```

To list entries with an extended ACL entry, which needs `getfacl` from the `acl` package:

```bash
sudo getfacl -R -s -p /srv/tftp
```

Replace `/srv/tftp` with the `TFTPD_DIR` value and `upload` with the `TFTPD_UPLOAD_DIR` value of the installation when they differ from the defaults.

## Checks

`service.check` verifies the published root's ownership and mode. It checks program ownership, installed and live service policy, and a running server's identity and read-only data mounts. With `TFTPD_UPLOAD=1` it also verifies that the directory that holds the upload directory is owned by `root` and is not a symlink, that the upload directory is not a symlink, that the service identity owns it with mode `0755`, and that a running server has it as its only writable data mount.

It does not recursively validate every published file, symlink, or access control list (ACL). Operators inspect descendants with the commands above and verify approved bytes through a real client download. The installed defaults stay `0755` for directories and `0644` for files.
