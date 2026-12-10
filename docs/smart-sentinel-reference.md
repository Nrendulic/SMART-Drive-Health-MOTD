# smartd and hdparm companion setup

These are reference notes for the SMART monitoring and HDD power-management setup that the MOTD check runs alongside. The MOTD script shows drive health when you log in. `smartd` runs scheduled self-tests and emails alerts when nobody is logged in.

## Components

- SMART monitoring: `smartmontools` / `smartd`.
- HDD power management: `hdparm`. It is not a long-running service. `/etc/hdparm.conf` is applied by udev whenever a block device is added:

```text
/usr/lib/udev/rules.d/85-hdparm.rules
ACTION=="add", SUBSYSTEM=="block", KERNEL=="[sh]d[a-z]", RUN+="/lib/udev/hdparm"
```

To apply the settings to a drive without rebooting:

```bash
sudo DEVNAME=/dev/sda /lib/udev/hdparm
```

## 2.5-inch HDD power policy

Laptop-class 2.5" drives often ship with aggressive power management that parks the heads every few seconds. Moving them to a balanced policy cuts head-park wear:

```text
-B 127 = least aggressive APM level that still allows spin-down
-S 242 = spin down after 1 hour of idle
```

`/etc/hdparm.conf`: refer to each drive by its stable `/dev/disk/by-id/` name, never by `/dev/sdX`. `sdX` names can change between boots.

```conf
/dev/disk/by-id/ata-<MODEL>_<SERIAL> {
    apm = 127
    spindown_time = 242
}
```

Find the IDs with `ls -l /dev/disk/by-id/ | grep -v part`.

Verify:

```bash
for d in /dev/sda /dev/sdb; do
  echo "===== $d ====="
  sudo hdparm -B "$d"     # APM level
  sudo hdparm -C "$d"     # active/idle or standby
  sudo smartctl -A "$d" | grep -E 'Start_Stop_Count|Load_Cycle_Count|Power_On_Hours'
done
```

If disks spin down, consider `WAKE_STANDBY_FOR_CHECK=0` in the MOTD script. Then a login won't wake them.

## smartd configuration

`/etc/smartd.conf`:

```conf
DEVICESCAN -a -o on -S on -W 4,45,55 -r 5! -r 187! -r 188! -r 197! -r 198! -s (S/../.././03|L/../(01|15)/./04) -m you@example.com -M daily -M exec /usr/bin/mail
```

| Option | Meaning |
|---|---|
| `-a` | Monitor health, attributes, error log and self-test log |
| `-o on` | Enable automatic offline data collection |
| `-S on` | Enable attribute autosave |
| `-W 4,45,55` | Report temperature changes of 4 °C, warn at 45 °C, critical at 55 °C |
| `-r ID!` | Report changes to these attributes, and treat a change as critical |
| `-s (S/../.././03\|L/../(01\|15)/./04)` | Short self-test daily at 03:00; long self-test on the 1st and 15th at 04:00 |
| `-m` / `-M daily` | Alert recipient; repeat the email daily while a problem persists |

## The attributes that matter most

```text
5   Reallocated_Sector_Ct    rising = the drive is remapping bad sectors
187 Reported_Uncorrect       errors ECC could not recover
188 Command_Timeout          aborted commands (also caused by cables/power)
197 Current_Pending_Sector   unreadable sectors waiting to be remapped
198 Offline_Uncorrectable    sectors that failed during offline scans
```

The strongest signs of a failing drive:

- `Current_Pending_Sector > 0`
- `Offline_Uncorrectable > 0`
- `Reallocated_Sector_Ct` that keeps rising
- new entries in the error log
- a failed long self-test
- an overall SMART health of `FAILED`

## Reading smartctl exit codes

`smartctl` exit codes are a bitmask. A non-zero exit code does not mean the drive is failing.

```text
bit 1 (2)  = device could not be opened
bit 3 (8)  = SMART health says the disk is failing
bit 6 (64) = the device error log contains (possibly old) errors
```

For example, `smartctl` returning `64` means historical errors are logged, while current health may still be `PASSED`. Watch such a drive, but don't treat it as failed.

```bash
sudo smartctl -q silent -H /dev/sda
status=$?
if (( status & 8 )); then echo "FAIL"; else echo "PASS"; fi
```

## Testing email alerts

```bash
echo "test from $(hostname)" | /usr/bin/mail -s "smartd mail test from $(hostname)" you@example.com
sudo journalctl -u smartd -u smartmontools --since "2 hours ago" --no-pager
```

To check that alerts are delivered end to end, add `-M test` to the `smartd.conf` line temporarily, restart `smartd`, then remove it again.
