# Install notes

> Run the commands below from the `src/` directory, where `90-smart-health` is.

## Requirements for `/etc/update-motd.d`

1. **The prefix is mandatory.** `90-` ensures it runs after `50-landscape-sysinfo`, `50-motd-news`, etc. A bare name like `smart-health` sorts unpredictably.

2. **Executable bit is mandatory.** PAM skips non-executable files in `/etc/update-motd.d/`. After copying:

   ```bash
   sudo chmod +x /etc/update-motd.d/90-smart-health
   ```

3. **Owned by root.** The script runs as root via PAM, but ownership matters for security:

   ```bash
   sudo chown root:root /etc/update-motd.d/90-smart-health
   ```

4. **No extension.** MOTD scripts conventionally have no `.sh` suffix. PAM does not filter by extension, but the convention keeps the directory consistent with Ubuntu defaults.

## Quick Install

```bash
sudo cp 90-smart-health /etc/update-motd.d/
sudo chown root:root /etc/update-motd.d/90-smart-health
sudo chmod +x /etc/update-motd.d/90-smart-health
```

## Verify

```bash
ls -la /etc/update-motd.d/
run-parts --test /etc/update-motd.d/
```

Confirm 90-smart-moto.d/ is near bottom: `90-smart-health` is correctly positioned. It executes after system headers (`00-`), help text (`10-`), and landscape/news (`50-`), but before update notifications (`90-updates-available`) and reboot warnings (`98-`)

e.g.

```text
run-parts --test /etc/update-motd.d/
/etc/update-motd.d//00-header
/etc/update-motd.d//10-help-text
/etc/update-motd.d//50-landscape-sysinfo
/etc/update-motd.d//50-motd-news
/etc/update-motd.d//85-fwupd
/etc/update-motd.d//90-smart-health
/etc/update-motd.d//90-updates-available
/etc/update-motd.d//91-contract-ua-esm-status
/etc/update-motd.d//91-release-upgrade
/etc/update-motd.d//92-unattended-upgrades
/etc/update-motd.d//95-hwe-eol
/etc/update-motd.d//97-overlayroot
/etc/update-motd.d//98-fsck-at-reboot
/etc/update-motd.d//98-reboot-required
```

Run a test:

```bash
sudo run-parts /etc/update-motd.d/
```
