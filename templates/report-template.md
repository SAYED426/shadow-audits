# <Protocol> — Security Review

| | |
|---|---|
| **Auditor** | Shadow Audits |
| **Date** | YYYY-MM-DD |
| **Commit** | `<sha>` |
| **Repository** | <url> |
| **Scope** | `src/...` |
| **Chain** | Ethereum / Base / Arbitrum / ... |
| **Language** | Solidity ^0.8.x |
| **Methodology** | Manual review, static analysis, Foundry PoCs |

## 1. Summary

Two or three sentences: what the protocol does, what was reviewed, and the headline result.

| Severity | Count |
|----------|------:|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 0 |
| Informational | 0 |
| **Total** | **0** |

## 2. Scope

Files in scope, with line counts if useful.

```
src/Foo.sol
src/Bar.sol
```

Out of scope: deployment scripts, third-party dependencies, off-chain components.

## 3. Architecture

Short walkthrough of the contracts, their trust boundaries, and the assets at risk. A diagram is welcome.

## 4. Threat model / assumptions

- Who can call what (roles, `onlyOwner`, permissionless paths).
- Trusted actors and what happens if they go rogue.
- External dependencies and their failure modes.

## 5. Findings

### [C-01] Title

| | |
|---|---|
| **Severity** | Critical |
| **Location** | `src/Foo.sol#L42-L58` |
| **Status** | Open |

**Description**

What the bug is, in plain language.

**Impact**

What an attacker gains, or what invariant breaks. Quantify where possible.

**Proof of concept**

```solidity
function test_C01() public { ... }
```

**Recommendation**

```diff
-    balance -= amount;
+    balance -= amount;
+    require(balance >= 0, "underflow");
```

---

### [H-01] Title

_(repeat the block above)_

## 6. Informational

Low-signal notes: naming, gas, missing events, NatSpec gaps.

## 7. Recommendations

Prioritised, non-finding suggestions for the team.

## 8. Disclaimer

This review reflects the code at the commit above and is not a guarantee of security. It does not cover off-chain infrastructure or code changed after the reviewed commit.
