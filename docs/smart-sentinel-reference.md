# MyServer SMART Sentinel

Short reference for the SMART and HDD power-management setup on `myserver`.

## Installed Components

- SMART monitoring is handled by `smartmontools` / `smartd`.
- HDD power-management settings are handled by `hdparm`.
- `hdparm` is not a long-running service on this system.
- `/etc/hdparm.conf` is applied by udev when block devices are added.

Relevant udev rule:

```text
/lib/udev/rules.d/85-hdparm.rules
/usr/lib/udev/rules.d/85-hdparm.rules
```

Rule behavior:

```text
ACTION=="add", SUBSYSTEM=="block", KERNEL=="[sh]d[a-z]", RUN+="/lib/udev/hdparm"
```

Manual apply command:

```bash
sudo DEVNAME=/dev/sda /lib/udev/hdparm
sudo DEVNAME=/dev/sdb /lib/udev/hdparm
sudo DEVNAME=/dev/sdf /lib/udev/hdparm
```

## 2.5-inch HDD hdparm Policy

These drives were changed from aggressive laptop-style power management to a balanced policy.

Current target:

```text
APM level: 127
Standby timeout: 242 = 1 hour
```

Meaning:

```text
-B 127 = least aggressive APM value that still permits spin-down
-S 242 = spin down after 1 hour of true idle
```

Drives configured:

```text
/dev/disk/by-id/ata-WDC_WD10JPVX-22JC3T0_WD-WP92C97Y5948
/dev/disk/by-id/ata-WDC_WD5000LPCX-24VHAT0_WD-WWF1J40W5N07
/dev/disk/by-id/ata-ST9750422AS_7UZ2QKGN
```

Recommended `/etc/hdparm.conf` entries:

```conf
/dev/disk/by-id/ata-WDC_WD10JPVX-22JC3T0_WD-WP92C97Y5948 {
    apm = 127
    spindown_time = 242
}

/dev/disk/by-id/ata-WDC_WD5000LPCX-24VHAT0_WD-WWF1J40W5N07 {
    apm = 127
    spindown_time = 242
}

/dev/disk/by-id/ata-ST9750422AS_7UZ2QKGN {
    apm = 127
    spindown_time = 242
}
```

Verify:

```bash
for d in /dev/sda /dev/sdb /dev/sdf; do
  echo "===== $d ====="
  sudo hdparm -B "$d"
  sudo hdparm -C "$d"
  sudo smartctl -A "$d" | egrep 'Start_Stop_Count|Load_Cycle_Count|Power_On_Hours'
done
```

## smartd Configuration

Current monitoring style:

```conf
DEVICESCAN -a -o on -S on -W 4,45,55 -r 5! -r 187! -r 188! -r 197! -r 198! -s (S/../.././03|L/../(01|15)/./04) -m yourAlertEmail@example.com -M daily -M exec /usr/bin/mail
```

Important behavior:

```text
-a      = broad SMART monitoring
-o on   = enable automatic offline data collection where supported
-S on   = enable SMART attribute autosave
-W 4,45,55 = report temp changes of 4C, warn at 45C, critical at 55C
-s      = schedule SMART self-tests
-m      = alert recipient
-M daily = daily reminder behavior for persistent alerts
```

Self-test schedule:

```text
Short test: daily at 03:00
Long test: day 1 and day 15 of each month at 04:00
```

## Watched SMART Attributes

Important attributes being watched:

```text
5   Reallocated_Sector_Ct
187 Reported_Uncorrect
188 Command_Timeout
197 Current_Pending_Sector
198 Offline_Uncorrectable
```

Most important failure indicators:

```text
Current_Pending_Sector > 0
Offline_Uncorrectable > 0
Reallocated_Sector_Ct increasing
new SMART error-log entries
failed long self-test
SMART overall-health = FAILED
```

## smartctl Exit-Code Warning

Do not treat every non-zero `smartctl` exit code as drive failure.

`smartctl` exit codes are bitmasks.

Important bits:

```text
bit 3 / value 8  = SMART health says disk is failing
bit 6 / value 64 = device error log contains historical errors
```

Example:

```text
smartctlExitCode=64
```

This means historical device error-log records exist. It does not necessarily mean current SMART health is failed.

For login/MOTD health checks, only mark `FAIL` when SMART health itself fails:

```bash
sudo smartctl -q silent -H /dev/sdf
status=$?

if (( status & 8 )); then
  echo "FAIL"
else
  echo "PASS"
fi
```

## Current Drive Notes

- `/dev/sdf` currently reports SMART health `PASSED`.
- `/dev/sdf` has historical errors, so it should be watched but not treated as currently failed based on exit code `64` alone.
- The failing USB drive may correctly report failure, but verify by stable identity, not only `/dev/sdX` name.
- `/dev/sdX` names can change. Prefer `/dev/disk/by-id/...` for persistent config.

## Mail Testing

Test mail independently from SMART:

```bash
echo "test from myserver" | /usr/bin/mail -s "smartd mail test from myserver" yourAlertEmail@example.com
```

Check SMART/mail logs:

```bash
sudo journalctl -u smartd -u smartmontools --since "2 hours ago" --no-pager
sudo journalctl --since "2 hours ago" | grep -iE 'smartd|mail|postfix|exim|msmtp|ssmtp|sendmail|fail|error'
```

Use `-M test` temporarily in `smartd.conf` only when validating alert delivery, then remove it.
