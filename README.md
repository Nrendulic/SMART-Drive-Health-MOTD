# SMART Drive Health MOTD

[![CI](https://github.com/Nrendulic/SMART-Drive-Health-MOTD/actions/workflows/ci.yml/badge.svg)](https://github.com/Nrendulic/SMART-Drive-Health-MOTD/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-1.0.0-green.svg)
![Platform](https://img.shields.io/badge/platform-Ubuntu%20%7C%20Debian-orange.svg)

Shows the SMART health of every drive on a Linux server each time you log in over SSH. It works through the dynamic MOTD (`/etc/update-motd.d`), so a failing or suspicious disk is visible the moment you connect.

```text
SMART Storage Health
Updated: 2026-12-09 08:14:02
------------------------------------------------------------
STORAGE DEVICE STATUS (SMART):
------------------------------------------------------------
DEVICE     MODEL                                STATUS    REASON
------------------------------------------------------------
sda        WDC WD10JPVX-22JC3T0                 PASS      ok
sdb        WDC WD5000LPCX-24VHAT0               SUSPECT   reallocated=3
sdf        ST4000DM004-2CV104                   FAIL      pendingSectors=8, offlineUncorrectable=8

NVME STORAGE (IF PRESENT):
------------------------------------------------------------
nvme0n1    PASS      ok

Summary: ALERT: 1 failed, 0 timeout, 1 suspect, 0 standby
```

## Versions

| Branch | Version | Status |
|---|---|---|
| `main` | **1.0.0** | Stable: the version running in production |
| [`v2.0`](../../tree/v2.0) | **2.0.0-beta.1** | **Still in testing, but it should be fine.** It fixes the known issues listed below. It has been validated against simulated drive responses and is not yet proven on production hardware |

## Features

- **One label per drive:** `PASS`, `SUSPECT`, `FAIL`, `STANDBY` or `TIMEOUT`, plus the reason.
- **Checks the main health signals:**
  - the SMART health verdict;
  - ATA attributes 5, 187, 188, 197, 198 and 199;
  - the device error log;
  - the latest self-test result.
- **Cached for 5 minutes** (`/var/cache/smart-motd-status.txt`). Every `smartctl` call has a timeout.
- **NVMe drives:** get the health check; the ATA-only deep checks are skipped.
- **Sleeping disks:** can be woken for a full check, or reported as `STANDBY`.

## Requirements

- Ubuntu or Debian with `pam_motd`, which is the default on Ubuntu Server.
- `smartmontools` (`sudo apt install smartmontools`).
- Bash 4+ and GNU coreutils.

## Installation

Pick one of the three methods.

**make** (from the repository root):

```bash
sudo make install
make check          # confirms run-parts sees the script
```

**Original installer** (it writes the script to `/etc/update-motd.d` itself):

```bash
bash scripts/install-smart-motd.sh
```

**Manual:** see [docs/install-notes.md](docs/install-notes.md).

Then open a new SSH session, or run `sudo run-parts /etc/update-motd.d/`.

## Configuration

Edit the variables at the top of `/etc/update-motd.d/90-smart-health`:

| Variable | Default | Meaning |
|---|---|---|
| `CACHE_AGE` | `300` | Seconds a cached result is reused |
| `WAKE_STANDBY_FOR_CHECK` | `1` | `1` wakes sleeping disks for a full check. `0` reports `STANDBY` |
| `HEALTH_TIMEOUT_SECONDS` | `8` | Time limit for the health query |
| `SMART_INFO_TIMEOUT_SECONDS` | `10` | Time limit for the identify query |
| `SMART_DETAIL_TIMEOUT_SECONDS` | `12` | Time limit for the attribute, error-log and self-test queries |
| `SLOW_HEALTH_MS` | `4000` | Slower health responses than this are marked `SUSPECT` |

## How a status is decided

| Status | When |
|---|---|
| `FAIL` | SMART health failing (exit-code bit 3, or `FAILED` in the output), pending (197) or offline-uncorrectable (198) sectors above 0, or the latest self-test failed |
| `SUSPECT` | Reallocated (5), reported-uncorrectable (187), command-timeout (188) or UDMA CRC (199) above 0, error-log entries, a slow response, or no clear verdict |
| `TIMEOUT` | The health query did not answer in time |
| `STANDBY` | The disk was asleep and `WAKE_STANDBY_FOR_CHECK=0` |
| `PASS` | None of the above |

## Known issues in 1.0.0 (fixed on the `v2.0` branch)

- A drive whose `smartctl -i` query fails is left out of the report.
- Any output that contains "failed" counts as `FAIL`. That includes the `WHEN_FAILED` column header and "could not open" errors.
- A normal spin-up from standby can be reported as `SUSPECT`/`TIMEOUT`.
- If no drive could be checked, the summary still says all drives passed.
- Running the script without root fails instead of showing the cached result.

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
Makefile                            install, uninstall, check and lint targets
```

## Development

```bash
make lint     # ShellCheck, the same check CI runs
```

See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
