# codebases/

Audited source code, one folder per protocol.

- Folder name must match the corresponding folder in [`../reports/`](../reports/).
- Vendor or fork the source; do not depend on an external checkout that can change under you.
- Record the audited commit/tag in the matching report's **Scope** section.
- Keep the upstream `LICENSE` intact.
- Strip build artifacts and secrets before committing (see `../.gitignore`).

Example:

```
codebases/
└── example-protocol/
    ├── src/
    ├── test/
    ├── foundry.toml
    └── LICENSE
```
