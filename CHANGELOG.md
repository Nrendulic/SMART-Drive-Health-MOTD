# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

- 2.0.0-beta.1 is being tested on the `v2.0` branch.

## [1.0.0] - 2026-12-09

### Added

- `90-smart-health`: a SMART storage health report for the SSH login MOTD, with `PASS`/`SUSPECT`/`FAIL`/`STANDBY`/`TIMEOUT` labels.
- A 5-minute result cache in `/var/cache/smart-motd-status.txt`.
- NVMe detection: the ATA-only checks are skipped on NVMe devices.
- An installer, an uninstaller, install notes and the companion smartd/hdparm reference.
