# Shadow Audits

Smart contract security research portfolio.

Each audit lives in two places: the **codebase** I reviewed (pinned to the commit I audited) and the **report** I produced. Reports are written by me; the codebases are forks/vendored snapshots of the original projects and are kept only for reproducibility.

## Audits

| # | Protocol | Chain | Date | Codebase | Report | Critical | High | Medium | Low | Info | Outcome |
|---|----------|-------|------|----------|--------|:--------:|:----:|:------:|:---:|:----:|---------|
| 1 | [Rova](https://github.com/dpm-labs/rova-contracts) | Base, Ethereum | 2025-02 | [codebases/rova](codebases/rova) | [reports/rova/report.md](reports/rova/report.md) | 0 | 0 | 2 | 0 | 0 | Valid (2) |
| 2 | [Vultisig](https://github.com/code-423n4/2024-06-vultisig) | Ethereum | 2024-06 | [codebases/2024-06-vultisig](codebases/2024-06-vultisig) | [reports/2024-06-vultisig/report.md](reports/2024-06-vultisig/report.md) | 0 | 1 | 1 | 0 | 0 | Confirmed by contest |

**Outcome** is the contest result, not my severity call. Only findings that held up under the contest rules are listed here — anything I found but judged invalid under those rules is left out rather than padded into the counts.

<!--
Add one row per audit, newest first.

- Date: YYYY-MM
- Severity counts: from the findings table in reports/<protocol>/report.md
- Outcome: the contest result, not the severity call — Valid (n), Duplicate (n)
- Folder name is the same under codebases/ and reports/

| 2 | [Protocol Name](https://github.com/org/repo) | Ethereum | 2026-11 | [codebases/protocol-name](codebases/protocol-name) | [reports/protocol-name/report.md](reports/protocol-name/report.md) | 0 | 0 | 1 | 0 | 0 | Valid (1) |
-->

## Repository layout

```
.
├── codebases/                  # Audited source, one folder per protocol
│   └── <protocol>/             # real repo, minus dependency submodules
├── reports/                    # Written findings, one folder per protocol
│   └── <protocol>/
│       ├── report.md           # target, commit, solc, findings, inline PoCs
│       └── findings/           # original writeups (optional)
├── templates/
│   └── report-template.md      # Starting point for every new report
└── README.md
```

`codebases/<protocol>/` and `reports/<protocol>/` share the same folder name so an audit is always one directory lookup away in either direction.

## Disclaimer

Reports reflect a point-in-time review of the code at the stated commit. They are not a guarantee of security, not a formal audit engagement unless explicitly stated, and do not cover off-chain infrastructure, economic/oracle assumptions beyond what is written, or code changed after the reviewed commit.
