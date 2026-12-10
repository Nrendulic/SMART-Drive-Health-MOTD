# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [2.0.0-beta.1] - 2026-12-09

**Still in testing, but it should be fine.** It passes the simulated-drive test suite and is not yet proven on production hardware.

### Fixed

- A drive whose `smartctl -i` query failed was silently left out of the report, and the summary still said OK. Such drives are now always listed.
- `FAIL` was raised whenever the output contained "failed". That included the `WHEN_FAILED` column printed for marginal attributes on healthy drives, and error text such as "Read Device Identity failed". The verdict now comes from exit-code bit 3 and the verdict line only.
- A device that could not be opened was reported as `FAIL`. It is now `SUSPECT` with `smartUnavailable(rc=N)`.
- A normal spin-up from standby (5-10 s) was reported as `SUSPECT`/`TIMEOUT`. Disks that were asleep now use `WAKE_TIMEOUT_SECONDS=20` and `SLOW_WAKE_MS=15000`.
- If no drive could be checked, the summary said every drive passed. It now shows a `WARNING`.
- Running without root failed with a permission error. It now shows the cached result.

### Changed

- Every `smartctl` call uses `timeout --kill-after`.
- The cache is written through a temp file in the same directory and replaced with an atomic rename.
- The installer copies `src/90-smart-health` with `install -o root -g root -m 755` instead of embedding a second copy of the script, and asks for confirmation while 2.0 is in beta.
- The MOTD header now reads `SMART Storage Health (v2.0 beta)`.
- `docs/smart-sentinel-reference.md` is rewritten as general guidance.

### Added

- A simulated-drive test suite (`make test`) using a mock `smartctl`, run in CI.

### Removed

- The unused `standbyRc` variable.

## [1.0.0] - 2026-12-09

### Added

- `90-smart-health`: a SMART storage health report for the SSH login MOTD, with `PASS`/`SUSPECT`/`FAIL`/`STANDBY`/`TIMEOUT` labels.
- A 5-minute result cache in `/var/cache/smart-motd-status.txt`.
- NVMe detection: the ATA-only checks are skipped on NVMe devices.
- An installer, an uninstaller, install notes and the companion smartd/hdparm reference.
