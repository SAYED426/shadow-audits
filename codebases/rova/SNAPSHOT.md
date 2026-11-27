# Audit snapshot — Rova

| | |
|---|---|
| **Upstream repo** | https://github.com/dpm-labs/rova-contracts |
| **Upstream commit** | `b6e0f7228a068dbdfceeca0fb4b8839e3566abb5` |
| **Contest** | Sherlock — Rova (Feb 2025) |
| **Vendored from** | `SAYED426/shadow-audit-2025-02-rova--sherlock` @ `cb537bf` (2025-02-13) |

## What is included

```
src/Launch.sol      876 LOC   in scope
src/Types.sol       134 LOC   in scope
script/Deploy.s.sol           deployment script
test/                         upstream suite + PoC_M1 / PoC_M2
foundry.toml                  solc 0.8.22, via_ir, optimizer
remappings.txt
foundry.lock                  dependency pins
README.md                     upstream protocol docs
```

## What is excluded

- `lib/` — Foundry dependencies (~28 MB). Restore with the pins in `foundry.lock`.
- `out/`, `cache/` — build artifacts.
- `submission/` — the original writeups live in [`../../reports/rova/findings/`](../../reports/rova/findings/).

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
