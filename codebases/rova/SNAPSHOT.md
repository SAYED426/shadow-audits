# Audit snapshot — Rova

| | |
|---|---|
| **Upstream repo** | https://github.com/dpm-labs/rova-contracts |
| **Upstream commit** | `b6e0f7228a068dbdfceeca0fb4b8839e3566abb5` |
| **Contest** | Sherlock — Rova (Feb 2025) |
| **Source** | copy of `rova-contracts/` from `shadow-audit-2025-02-rova--sherlock` |

This is the real `rova-contracts` tree, not a curated subset. Only `lib/` (Foundry submodules, ~28 MB) is excluded — restore it with the pins below.

Everything else is present: `src/`, `test/` (including both PoC tests), `script/`, `out/` and `cache/` (build artifacts, on disk but ignored by git), and `.vscode/`.

The original `submission/` folder is not included — the writeups live in [`../../reports/rova/findings/`](../../reports/rova/findings/).

## Reproduce

```bash
cd codebases/rova

forge install foundry-rs/forge-std@3b20d60d14b343ee4f908cb8079495c07f5e8981
forge install OpenZeppelin/openzeppelin-contracts-upgradeable@3d5fa5c24c411112bab47bec25cfa9ad0af0e6e8
forge install OpenZeppelin/openzeppelin-foundry-upgrades@cbce1e00305e943aa1661d43f41e5ac72c662b07

# M-1: assertion fails, proving the cap bypass
forge test --match-path test/Launch.PoC_M1_MaxTokenBypass.t.sol -vv

# M-2: first test asserts the buggy 2500e18 value, second reverts with panic 0x11
forge test --match-path test/Launch.PoC_M2_UserTokensAccounting.t.sol -vv

# Regression check against the upstream suite
forge test --match-path test/Launch.UpdateParticipation.t.sol
```
