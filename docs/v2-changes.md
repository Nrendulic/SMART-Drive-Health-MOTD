# What changed in v2.0 (beta)

> **Status:** 2.0.0-beta.1 is still in testing, but it should be fine. It passes the simulated-drive test suite (`make test`) and is not yet proven on production hardware. The stable release is **1.0.0** on the `main` branch.

The `v2.0` branch is a fork of the 1.0.0 release, and every difference is in the git history. To see the exact changes:

```bash
git diff v1.0.0 v2.0 -- src/ scripts/
```

| File | Change compared with 1.0.0 |
|---|---|
| `src/90-smart-health` | Bug fixes (see `CHANGELOG.md`), separate limits for disks waking from standby, `--kill-after` on every `smartctl` call, a root check, an atomic cache write, and a `(v2.0 beta)` MOTD header |
| `scripts/install-smart-motd.sh` | Rewritten: it copies `src/90-smart-health` instead of embedding a second copy of the script in a heredoc, checks the prerequisites, and asks for confirmation while 2.0 is in beta |
| `scripts/uninstall-smart-motd.sh` | The usage comment and the message shown when `pam_motd.so` is missing |
| `docs/smart-sentinel-reference.md` | Rewritten as general smartd/hdparm guidance, with no server-specific drive list |
| `tests/` | New: a mock `smartctl`, drive fixtures and `run-tests.sh` |

## Why each fix was needed

Every case below is a scenario in `tests/run-tests.sh`.

| Scenario | 1.0.0 result | 2.0 result |
|---|---|---|
| Healthy drive with a past-failed Old_age attribute (`WHEN_FAILED` column in `-H` output) | `FAIL` | `PASS` |
| USB bridge that cannot pass SMART through ("Read Device Identity failed") | `FAIL` | `SUSPECT smartUnavailable(rc=2)` |
| Identify query (`-i`) exits non-zero on a dying drive | the drive disappears from the report | listed and checked |
| A healthy 2.5" HDD spinning up from standby in 5 s | `SUSPECT slowWake` | `PASS` |
| No drives could be checked | `Summary: OK: all ... passed` | `Summary: WARNING: ...` |
