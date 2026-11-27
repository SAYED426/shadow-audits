# <Protocol> — Security Review

| | |
|---|---|
| **Target** | `<path/to/File.sol>` (`<n>` LOC) |
| **Commit** | `<sha>` |
| **Solc** | `<version>` |

<One paragraph: what the protocol is, what was reviewed, and the headline result. Note the contest outcome here if the findings were submitted.>

## Findings

| ID | Severity | Title | Location | Status |
|----|----------|-------|----------|--------|
| M-01 | Medium | <title> | `<file>#Lx-Ly` | Open |

---

### [M-01] <Title>

**Description**

<What the bug is. Quote the offending code with its real line numbers from the reviewed commit.>

**Impact**

<What an attacker gains or what invariant breaks. Quantify where possible.>

**Proof of concept**

`<test/Path.t.sol>`

```solidity
// Full, self-contained contract.
```

**Run**

```bash
cd codebases/<protocol>
forge install <deps pinned to the commit you used>
forge test --match-path <test/Path.t.sol> -vv
```

Expected: <the assertion that fails or the panic code, with the output block.>

**Recommendation**

```diff
- <buggy line>
+ <fixed line>
```
