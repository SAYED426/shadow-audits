# reports/

Written audit findings, one folder per protocol.

- Folder name must match the corresponding folder in [`../codebases/`](../codebases/).
- Main deliverable is `report.md`; start from [`../templates/report-template.md`](../templates/report-template.md).
- Record the contest outcome (valid / invalid / duplicate) in the report header and in the root README's **Outcome** column.
- PoCs live inline in `report.md` (full contract + run instructions) — no separate `.sol` files. Optional extras: `notes.md`, `diagrams/`.

Example:

```
reports/
└── example-protocol/
    ├── report.md
    └── poc/
        └── H-01.t.sol
```
