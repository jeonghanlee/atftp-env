# Directory ownership and access

The service reads published files using its configured user and group. Local filesystem permissions control that access; the systemd service supplies a read-only view of published data.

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

Preparing the service creates missing accounts and applies ownership and mode to the published root. Existing accounts remain unchanged. Preparation does not recursively repair published files or subdirectories.

## Publication and access boundaries

Root publishes files through the [operating procedure](USER_GUIDE.md). Replacing a file in place includes a maintenance stop and an approved recovery copy outside the published tree. Switching an entry symlink to another version with the [publication procedure](PUBLISH.md) needs no stop.

The service identity needs read access to each file and traversal access to its parent directories. The server does not run in a chroot environment, so the [publication rules](#publication-rules) limit what the tree can contain. Publish and roll back versioned files with the [publication procedure](PUBLISH.md) and the [rollback procedure](REVERT.md).

`ProtectSystem=strict` and `ReadOnlyPaths` prohibit TFTP writes to the published tree, including files that are writable on the host. These protections do not prevent a local publisher from changing host files.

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

To list entries that `root` does not own:

```bash
sudo find /srv/tftp -not -user root
```

To list entries with an extended ACL entry, which needs `getfacl` from the `acl` package:

```bash
sudo getfacl -R -s -p /srv/tftp
```

Replace `/srv/tftp` with the `TFTPD_DIR` value of the installation when it differs from the default.

## Checks

`service.check` verifies the published root's ownership and mode. It checks program ownership, installed and live service policy, and a running server's identity and read-only data mounts.

It does not recursively validate every published file, symlink, or access control list (ACL). Operators inspect descendants with the commands above and verify approved bytes through a real client download. The installed defaults stay `0755` for directories and `0644` for files.
