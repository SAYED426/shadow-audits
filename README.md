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

## Disclaimer

Reports reflect a point-in-time review of the code at the stated commit. They are not a guarantee of security, not a formal audit engagement unless explicitly stated, and do not cover off-chain infrastructure, economic/oracle assumptions beyond what is written, or code changed after the reviewed commit.
