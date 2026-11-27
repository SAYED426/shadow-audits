# Shadow Audits

Smart contract security research portfolio.

Each audit lives in two places: the **codebase** I reviewed (pinned to the commit I audited) and the **report** I produced. Reports are written by me; the codebases are forks/vendored snapshots of the original projects and are kept only for reproducibility.

## Audits

| # | Protocol | Chain | Date | Codebase | Report | Critical | High | Medium | Low | Info | Outcome |
|---|----------|-------|------|----------|--------|:--------:|:----:|:------:|:---:|:----:|---------|
| 1 | [Rova](https://github.com/dpm-labs/rova-contracts) | Base, Ethereum | 2025-02 | [codebases/rova](codebases/rova) | [reports/rova/report.md](reports/rova/report.md) | 0 | 0 | 2 | 0 | 0 | Invalid (2) |

**Outcome** is the contest result, not my severity call. Sherlock only publishes valid and duplicate findings in its final judging report, so a finding can be a real issue by my analysis and still be **invalid** under the contest's rules. Invalid findings stay listed — they are part of the work — but they are not confirmed vulnerabilities.

<!--
Add one row per audit, newest first. Keep the counts in sync with the report's findings summary.
Outcome: Valid / Invalid / Duplicate, with the count.

| 2 | [Protocol Name](https://protocol.xyz) | Ethereum | 2026-11-27 | [codebases/protocol-name](codebases/protocol-name) | [reports/protocol-name/report.md](reports/protocol-name/report.md) | 0 | 1 | 3 | 5 | 2 | Valid (1) |
-->

## Repository layout

```
.
├── codebases/                  # Audited source, one folder per protocol
│   └── <protocol>/
├── reports/                    # Written findings, one folder per protocol
│   └── <protocol>/
│       └── report.md
├── templates/
│   └── report-template.md      # Starting point for every new report
└── README.md
```

`codebases/<protocol>/` and `reports/<protocol>/` share the same folder name so an audit is always one directory lookup away in either direction.

## Adding an audit

1. Copy the audited repo into `codebases/<protocol>/` — the real folder, dropping only dependency submodules (`lib/`, `node_modules/`). Record the exact commit / tag you reviewed in `reports/<protocol>/report.md`.
2. Copy `templates/report-template.md` to `reports/<protocol>/report.md` and fill it in. Paste PoCs inline; don't add separate `.sol` files.
3. Add a row to the [Audits](#audits) table above.
4. If the repo ships an upstream `LICENSE`, keep it inside `codebases/<protocol>/`.

## Severity definitions

| Severity | Meaning |
|----------|---------|
| **Critical** | Direct loss of funds or protocol insolvency, exploitable by anyone without special conditions. |
| **High** | Loss of funds or broken core invariant under realistic conditions, or a privileged-action bypass. |
| **Medium** | Value loss / DoS / griefing with meaningful constraints, or a broken invariant with limited impact. |
| **Low** | Minor impact, edge-case correctness, or best-practice deviations with a plausible path to harm. |
| **Info** | Gas, readability, non-security observations, and hardening suggestions. |

## Disclaimer

Reports reflect a point-in-time review of the code at the stated commit. They are not a guarantee of security, not a formal audit engagement unless explicitly stated, and do not cover off-chain infrastructure, economic/oracle assumptions beyond what is written, or code changed after the reviewed commit.
