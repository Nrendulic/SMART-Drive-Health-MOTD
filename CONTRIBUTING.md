# Contributing

Issues and pull requests are welcome.

## Workflow

1. Branch from `main` for fixes to the stable release, or from `v2.0` for the version in testing.
2. Keep changes focused: one fix or feature per pull request.
3. Run `make lint` and `make test` before pushing. CI runs both.
4. Describe what you tested: distribution, drive types (SATA/SAS/NVMe/USB), and any `smartctl` output involved.

## Style

- Bash, 4-space indentation, `set -euo pipefail`.
- Quote every expansion. Prefer `[[ ]]` over `[ ]`.
- Give every `smartctl` call a `timeout`, because this script runs during SSH login.
- Settings go in the variables at the top of the script.
- When you change how a drive is classified, add a scenario to `tests/fixtures/` and a check to `tests/run-tests.sh`.
