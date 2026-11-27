# PoCs

Copies of the Foundry tests that prove the findings. They import from the vendored codebase (`../src/...`, `./LaunchTestBase.t.sol`), so run them from [`codebases/rova`](../../../codebases/rova):

```bash
cd codebases/rova
forge test --match-path test/Launch.PoC_M1_MaxTokenBypass.t.sol -vv
forge test --match-path test/Launch.PoC_M2_UserTokensAccounting.t.sol -vv
```

| File | Finding | Expected result |
|---|---|---|
| `Launch.PoC_M1_MaxTokenBypass.t.sol` | M-1 | Assertion fails — user holds 4000 tokens against a 3000 cap |
| `Launch.PoC_M2_UserTokensAccounting.t.sol` | M-2 | Test 1 passes asserting the buggy 2500e18 counter; test 2 reverts with panic `0x11` |
| `mocks/MockUSDC.sol` | M-1 | 6-decimal USDC-like token |
