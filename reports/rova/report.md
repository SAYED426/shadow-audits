# Rova — Security Review

| | |
|---|---|
| **Auditor** | Shadow Audits |
| **Date** | February 2025 (Sherlock audit contest) |
| **Upstream commit** | [`b6e0f72`](https://github.com/dpm-labs/rova-contracts/tree/b6e0f7228a068dbdfceeca0fb4b8839e3566abb5) |
| **Repository** | [dpm-labs/rova-contracts](https://github.com/dpm-labs/rova-contracts) |
| **Scope** | `src/Launch.sol` (876 LOC), `src/Types.sol` (134 LOC) |
| **Chain** | Base, Ethereum |
| **Language** | Solidity 0.8.22 (`via_ir`, optimizer on) |
| **Methodology** | Manual review, threat modelling, Foundry PoCs |
| **Contest outcome** | Both findings submitted; neither was included in the final judging report (invalid under contest rules) |

## 1. Summary

Rova is a token-launch platform. The `Launch` contract runs one token sale per deployment, split into **launch groups** (FCFS sales or raffles), each with its own schedule, per-user allocation limits, and a set of whitelisted payment currencies. It custodies user payment tokens, tracks per-user token allocations, and later lets the team finalize winners, process refunds, and withdraw proceeds.

I reviewed `Launch.sol` and `Types.sol` at the contest commit. The core flows are signature-gated and well structured, but both participation-update branches mix **token units** with **currency units** when maintaining the per-user allocation counter. That single class of bug produced two Medium findings: a per-user cap bypass, and corrupted accounting that bricks cancellation/refund for affected users.

| Severity | Count |
|----------|------:|
| Critical | 0 |
| High | 0 |
| Medium | 2 |
| Low | 0 |
| Informational | 0 |
| **Total** | **2** |

> **Note on contest validity.** Both findings were submitted to the Sherlock contest but were **not included in the final judging report** — they were judged invalid under the contest rules. The severities above reflect my own assessment of the technical issue, not the judge's decision. See each finding's *Status* row for the outcome.

## 2. Scope

```
src/Launch.sol    876 lines
src/Types.sol     134 lines
```

Out of scope for this review: the Move implementation (`rova-movement-contracts/sources/rova_sale.move`), which was part of the broader contest scope but is not covered here; deployment scripts; OpenZeppelin dependencies; and the off-chain backend that issues participation signatures.

The audited snapshot is vendored in [`codebases/rova/`](../../codebases/rova/) — see [SNAPSHOT.md](../../codebases/rova/SNAPSHOT.md) for provenance and how to restore dependencies.

## 3. Architecture

`Launch` is an upgradeable contract (`Initializable`, `AccessControlEnumerableUpgradeable`, `PausableUpgradeable`, `ReentrancyGuardUpgradeable`).

**Roles**

| Role | Purpose |
|---|---|
| `DEFAULT_ADMIN_ROLE` | Grants roles, pauses/unpauses |
| `MANAGER_ROLE` | Creates launch groups, sets currencies and settings, drives status transitions |
| `SIGNER_ROLE` | Off-chain backend key that signs user requests (KYC/eligibility gate) |
| `OPERATOR_ROLE` | Batch operations: `finalizeWinners`, `batchRefund` |
| `WITHDRAWAL_ROLE` | Sets the withdrawal address and calls `withdraw` |

**State model**

- `_launchGroups` — set of launch group ids.
- `launchGroupSettings[id]` — schedule, `min`/`max` per-user token amounts, `maxTokenAllocation`, `finalizesAtParticipation`, status (`PENDING → ACTIVE → PAUSED/COMPLETED`).
- `_launchGroupCurrencies[groupId][currency]` — `tokenPriceBps` and `isEnabled`.
- `launchGroupParticipations[participationId]` — `{userId, tokenAmount, currencyAmount, currency, userAddress, isFinalized}`.
- `_userTokensByLaunchGroup[groupId]` — per-user running total of requested **tokens** (the allocation-limit counter).
- `_tokensSoldByLaunchGroup[groupId]` — finalized tokens sold (group cap).
- `_withdrawableAmountByCurrency[currency]` — finalized deposits available to withdraw.

**Lifecycle**

1. `participate` — validates request fields, signature, currency, schedule, group status; computes `currencyAmount = tokenPriceBps * tokenAmount / 10**tokenDecimals`; enforces `maxTokenAllocation`, `min/maxTokenAmountPerUser`, max participations per user; pulls payment tokens; increments `_userTokensByLaunchGroup`.
2. `updateParticipation` — for non-FCFS groups: increases (charge more) or decreases (refund the difference) a commitment, moving state from `prevLaunchParticipationId` to `newLaunchParticipationId`.
3. `cancelParticipation` — refunds a non-finalized participation and decrements the user's counter.
4. `finalizeWinners` — operator marks raffle participations final, moving their currency into `_withdrawableAmountByCurrency`.
5. `claimRefund` / `batchRefund` — return currency for non-finalized participations.
6. `withdraw` — withdrawal role moves finalized deposits to `withdrawalAddress`.

## 4. Threat model / assumptions

- **Trusted:** `DEFAULT_ADMIN`, `MANAGER`, `SIGNER`, `OPERATOR`, `WITHDRAWAL` roles, per the contest Q&A. A compromised signer can mint arbitrary participation approvals, so the interesting surface is the *logic* that consumes those approvals — not the gate itself.
- **Untrusted:** any user holding a valid signed request. Users control timing, currency choice among enabled currencies, token amount, and whether they update/cancel.
- **Assets at risk:** user payment tokens held by the contract, and the correctness of per-user / per-group allocation accounting that determines who gets tokens and who can be refunded.
- **Invariants expected to hold:**
  1. `_withdrawableAmountByCurrency[c]` equals the total finalized deposits in `c`; everything else in `c` is refundable.
  2. `_userTokensByLaunchGroup[g][u]` equals the sum of `tokenAmount` over that user's live participations in `g`.
  3. No user's live allocation exceeds `maxTokenAmountPerUser` or falls below `minTokenAmountPerUser`.
  4. `_tokensSoldByLaunchGroup[g] ≤ maxTokenAllocation`.

Both findings below break invariants 2 and 3.

## 5. Findings

### [M-1] `maxTokenAmountPerUser` can be bypassed when the payment currency has fewer decimals than the launch token

| | |
|---|---|
| **Severity** | Medium |
| **Location** | `src/Launch.sol#L364-L377` (check at L368, counter update at L374) |
| **Status** | Invalid under contest rules — not included in the final judging report ([issue #231](https://github.com/sherlock-audit/2025-02-rova-judging/issues/231)) |

**Description**

The "increase" branch of `updateParticipation` adds a **currency-denominated** delta to a **token-denominated** counter before comparing against a token-denominated cap:

```solidity
// Launch.sol:364-374
} else if (newCurrencyAmount > prevInfo.currencyAmount) {
    uint256 additionalCurrencyAmount = newCurrencyAmount - prevInfo.currencyAmount;
    // Validate user new requested token amount is within launch group user allocation limits
    if (userTokenAmount + additionalCurrencyAmount > settings.maxTokenAmountPerUser) {
        revert MaxUserTokenAllocationReached(...);
    }
    // Update total tokens requested for user for launch group
    userTokens.set(request.userId, userTokenAmount + additionalCurrencyAmount);
    IERC20(request.currency).safeTransferFrom(msg.sender, address(this), additionalCurrencyAmount);
}
```

`userTokenAmount` and `maxTokenAmountPerUser` are in launch-token units (e.g. 18 decimals). `additionalCurrencyAmount` is in payment-currency units (e.g. 6 decimals for USDC). When the currency has fewer decimals, the delta is numerically negligible next to the token amount, so the cap is never reached.

**Impact**

A user can exceed `maxTokenAmountPerUser` arbitrarily by updating their commitment upward, taking allocation that should have gone to other participants. It also corrupts `_userTokensByLaunchGroup` (the counter is incremented by a currency amount), which is the same defect class as M-2.

**Proof of concept**

[`poc/Launch.PoC_M1_MaxTokenBypass.t.sol`](poc/Launch.PoC_M1_MaxTokenBypass.t.sol) — 18-decimal launch token, 6-decimal USDC-like currency, `maxTokenAmountPerUser = 3000e18`:

1. Participate with `1000e18` tokens → counter `1000e18`.
2. Update to `4000e18` → `additionalCurrencyAmount = 3000e6`.
3. Check: `1000e18 + 3000e6 = 1,000,000,000,003,000,000,000 ≤ 3000e18` → passes.
4. User holds `4000e18` tokens against a `3000e18` cap.

**Recommendation**

Compare in token units only:

```diff
- if (userTokenAmount + additionalCurrencyAmount > settings.maxTokenAmountPerUser) {
+ if (request.tokenAmount > settings.maxTokenAmountPerUser) {
```

and keep the counter in token units:

```diff
- userTokens.set(request.userId, userTokenAmount + additionalCurrencyAmount);
+ userTokens.set(request.userId, userTokenAmount + (request.tokenAmount - prevInfo.tokenAmount));
```

---

### [M-2] `userTokens` is decremented by a currency amount on reduction, locking user funds

| | |
|---|---|
| **Severity** | Medium |
| **Location** | `src/Launch.sol#L350-L363` (update at L361); underflow surfaces at L437 and L620 |
| **Status** | Invalid under contest rules — not included in the final judging report ([issue #312](https://github.com/sherlock-audit/2025-02-rova-judging/issues/312)) |

**Description**

The "decrease" branch subtracts `refundCurrencyAmount` — a **currency** amount — from the user's **token** counter:

```solidity
// Launch.sol:351-363
if (prevInfo.currencyAmount > newCurrencyAmount) {
    uint256 refundCurrencyAmount = prevInfo.currencyAmount - newCurrencyAmount;
    if (userTokenAmount - refundCurrencyAmount < settings.minTokenAmountPerUser) { ... }
    // Update total tokens requested for user for launch group
    userTokens.set(request.userId, userTokenAmount - refundCurrencyAmount);
    IERC20(request.currency).safeTransfer(msg.sender, refundCurrencyAmount);
}
```

The correct delta is `prevInfo.tokenAmount - request.tokenAmount`. Because the refund is usually larger than the token delta (price × amount), the counter is pushed **below** the user's real allocation — and can even underflow in the `minTokenAmountPerUser` check at L355.

Every later path that subtracts a participation's token amount from this counter then underflows:

- `cancelParticipation` → `userTokenAmount - info.tokenAmount` at **L437**
- `_processRefund` → `userTokens.set(info.userId, userTokenAmount - info.tokenAmount)` at **L620**

**Impact**

After reducing a commitment, the user can no longer cancel or claim a refund — the transaction reverts with a Solidity 0.8 arithmetic panic. Their payment tokens stay locked in the contract until an operator intervenes. Invariant 2 (`userTokens == Σ participation.tokenAmount`) is broken, and the min-allocation check reads corrupted state, so subsequent updates behave unpredictably.

**Proof of concept**

[`poc/Launch.PoC_M2_UserTokensAccounting.t.sol`](poc/Launch.PoC_M2_UserTokensAccounting.t.sol) — price 1.5 currency units per token, `maxTokenAmountPerUser = 10000e18`:

1. Participate `10000e18` → counter `10000e18`.
2. Reduce to `5000e18` → `refundCurrencyAmount = 7500e18`.
3. Bug: counter becomes `10000e18 - 7500e18 = 2500e18` (should be `5000e18`).
4. `cancelParticipation` computes `2500e18 - 5000e18` → **underflow**, reverts (`panic 0x11`).

**Recommendation**

Track token deltas:

```diff
- uint256 refundCurrencyAmount = prevInfo.currencyAmount - newCurrencyAmount;
- if (userTokenAmount - refundCurrencyAmount < settings.minTokenAmountPerUser) { ... }
- userTokens.set(request.userId, userTokenAmount - refundCurrencyAmount);
+ uint256 tokenDelta = prevInfo.tokenAmount - request.tokenAmount;
+ if (userTokenAmount - tokenDelta < settings.minTokenAmountPerUser) { ... }
+ userTokens.set(request.userId, userTokenAmount - tokenDelta);
```

Apply the same fix to the L355 min-check, and mirror it in the increase branch (M-1).

---

## 6. Additional observations

- **Same unit confusion in the min check (L355).** `userTokenAmount - refundCurrencyAmount < settings.minTokenAmountPerUser` compares token units against currency units. Even with M-2 fixed at the `set` call, this check must use the token delta or it will reject valid reductions / accept invalid ones. Covered by the M-2 recommendation.
- **Counter is the single source of truth for limits.** Both bugs stem from deriving a token counter from currency values. Converting once at the boundary (`_calculateCurrencyAmount`) and keeping all internal accounting in token units would remove the entire class.
- **Consider an invariant test.** A stateful/fuzz invariant `Σ participation.tokenAmount == userTokens[user]` (and `userTokens[user] ≤ maxTokenAmountPerUser`) would have caught both findings; the existing suite tests each path in isolation.

## 7. Recommendations

1. Fix M-1 and M-2 by using `request.tokenAmount` / token deltas for all counter and limit logic.
2. Audit every arithmetic expression that mixes `*CurrencyAmount` with `*TokenAmount` (search for both suffixes in the same expression).
3. Add invariant/fuzz tests around `_userTokensByLaunchGroup`, `_tokensSoldByLaunchGroup`, and `_withdrawableAmountByCurrency`.
4. Add a shared `_setUserTokens` helper that asserts the counter stays within `[min, max]` so future branches cannot diverge.

## 8. References

- Upstream: [`dpm-labs/rova-contracts`](https://github.com/dpm-labs/rova-contracts) @ `b6e0f72`
- Contest: [Sherlock — Rova, Feb 2025](https://github.com/sherlock-audit/2025-02-rova)
- Original writeups: [`findings/M1_MaxTokenAmountPerUser_Bypass.md`](findings/M1_MaxTokenAmountPerUser_Bypass.md), [`findings/M2_UserTokens_Accounting.md`](findings/M2_UserTokens_Accounting.md)

## 9. Disclaimer

This review reflects the code at the commit above. It is a point-in-time assessment submitted to a public audit contest, not a guarantee of security, and does not cover off-chain infrastructure, the Move implementation, or code changed after the reviewed commit.
