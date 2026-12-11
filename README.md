# SMART Drive Health MOTD

[![CI](https://github.com/Nrendulic/SMART-Drive-Health-MOTD/actions/workflows/ci.yml/badge.svg?branch=v2.0)](https://github.com/Nrendulic/SMART-Drive-Health-MOTD/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-2.0.0--beta.1-yellow.svg)
![Platform](https://img.shields.io/badge/platform-Ubuntu%20%7C%20Debian-orange.svg)

> [!NOTE]
> **This is the `v2.0` branch: 2.0.0-beta.1.** It fixes the known issues in 1.0.0 but hasn't been tested on every type of drive and storage controller yet, so results on some hardware may differ. The stable release is **1.0.0** on the [`main`](../../tree/main) branch. See [docs/v2-changes.md](docs/v2-changes.md) for what changed.

Shows the SMART health of every drive on a Linux server each time you log in over SSH. It works through the dynamic MOTD (`/etc/update-motd.d`), so a failing or suspicious disk is visible the moment you connect.

```text
SMART Storage Health (v2.0 beta)
Updated: 2026-12-09 08:14:02
------------------------------------------------------------
STORAGE DEVICE STATUS (SMART):
------------------------------------------------------------
DEVICE     MODEL                                STATUS    REASON
------------------------------------------------------------
sda        WDC WD10JPVX-22JC3T0                 PASS      ok
sdb        WDC WD5000LPCX-24VHAT0               SUSPECT   reallocated=3
sdc        ST9750422AS                          STANDBY   notWoken
sdf        ST4000DM004-2CV104                   FAIL      pendingSectors=8, offlineUncorrectable=8

NVME STORAGE (IF PRESENT):
------------------------------------------------------------
nvme0n1    PASS      ok

Summary: ALERT: 1 failed, 0 timeout, 1 suspect, 1 standby
```

## Versions

| Branch | Version | Status |
|---|---|---|
| [`main`](../../tree/main) | **1.0.0** | Stable: the version running in production |
| `v2.0` | **2.0.0-beta.1** | Beta: not yet tested on every type of drive and storage controller |

## Features

- **One label per drive:** `PASS`, `SUSPECT`, `FAIL`, `STANDBY` or `TIMEOUT`, plus the reason.
- **Checks the main health signals:**
  - the SMART health verdict;
  - ATA attributes 5, 187, 188, 197, 198 and 199;
  - the device error log;
  - the latest self-test result.
- **Reads `smartctl` exit codes as a bitmask.** Only bit 3 (the drive says it is failing) counts as `FAIL`.
- **Keeps unreadable drives visible.** A drive whose identify query fails stays in the report, and a device that can't be opened shows as `SUSPECT`.
- **Cached for 5 minutes.** Every `smartctl` call has a hard timeout.
- **NVMe drives:** get the health check; the ATA-only deep checks are skipped.
- **Sleeping disks:** woken with their own spin-up limits, or reported as `STANDBY`.

## Requirements

- Ubuntu or Debian with `pam_motd`, which is the default on Ubuntu Server.
- `smartmontools` (`sudo apt install smartmontools`).
- Bash 4+ and GNU coreutils.

## Installation

```bash
git clone -b v2.0 https://github.com/Nrendulic/SMART-Drive-Health-MOTD.git
cd SMART-Drive-Health-MOTD
sudo scripts/install-smart-motd.sh   # checks prerequisites, asks to confirm the beta, then runs it once
```

Or use `sudo make install && make check`. To install by hand, see [docs/install-notes.md](docs/install-notes.md).

## Configuration

Edit the variables at the top of `/etc/update-motd.d/90-smart-health`:

| Variable | Default | Meaning |
|---|---|---|
| `CACHE_AGE` | `300` | Seconds a cached result is reused |
| `WAKE_STANDBY_FOR_CHECK` | `1` | `1` wakes sleeping disks for a full check. `0` reports `STANDBY` |
| `HEALTH_TIMEOUT_SECONDS` | `8` | Time limit for the health query on an awake disk |
| `WAKE_TIMEOUT_SECONDS` | `20` | Time limit for the health query on a disk that had to spin up |
| `SLOW_HEALTH_MS` / `SLOW_WAKE_MS` | `4000` / `15000` | Slower responses than this are marked `SUSPECT` |
| `SMART_INFO_TIMEOUT_SECONDS` / `SMART_DETAIL_TIMEOUT_SECONDS` | `10` / `12` | Time limits for the identify, attribute and log queries |

If your disks spin down to save power (`hdparm -S`), consider setting `WAKE_STANDBY_FOR_CHECK=0`. Otherwise logins after the cache expires spin them back up.

## How a status is decided

| Status | When |
|---|---|
| `FAIL` | SMART health failing (exit-code bit 3 or the verdict line), pending (197) or offline-uncorrectable (198) sectors above 0, or the latest self-test failed |
| `SUSPECT` | Reallocated (5), reported-uncorrectable (187), command-timeout (188) or UDMA CRC (199) above 0, error-log entries, a slow response, no clear verdict, or the device could not be opened |
| `TIMEOUT` | The health query did not answer in time |
| `STANDBY` | The disk was asleep and `WAKE_STANDBY_FOR_CHECK=0` |
| `PASS` | None of the above |

The summary starts with `ALERT` when any drive is `FAIL`, `TIMEOUT` or `SUSPECT`. It shows a `WARNING` when no drive could be checked at all.

## Limitations

- Attributes 5, 187, 188 and 199 are lifetime counters. One old reallocated sector keeps a drive at `SUSPECT` for good.
- On NVMe drives only the health verdict is checked.
- Drives are checked one after another while you log in, whenever the cache has expired.
- Hardware RAID controllers (`-d megaraid,N`) are not listed.

## Uninstall

```bash
sudo make uninstall      # or: sudo scripts/uninstall-smart-motd.sh
```

## Repository layout

```text
src/90-smart-health                 the MOTD script (installed as /etc/update-motd.d/90-smart-health)
scripts/install-smart-motd.sh       installer
scripts/uninstall-smart-motd.sh     uninstaller
docs/install-notes.md               manual install and ordering notes
docs/smart-sentinel-reference.md    companion smartd and hdparm setup
docs/v2-changes.md                  what changed from 1.0.0 and why
tests/                              mock smartctl, drive fixtures and the test runner
Makefile                            install, uninstall, check, lint and test targets
```

## Development

```bash
make lint     # ShellCheck
make test     # runs against a mock smartctl: no root or real disks needed
```

See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
