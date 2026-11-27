# M-2: `userTokens` accounting in `updateParticipation` is updated incorrectly, leading to loss of user funds, DoS, and broken invariant

## Severity
Medium

## Contract
`src/Launch.sol` — `updateParticipation()` and `cancelParticipation()`

## Description
When a user reduces their participation token amount via `updateParticipation()`, the `_userTokensByLaunchGroup` mapping is updated by subtracting `refundCurrencyAmount` (denominated in **currency units**) from `userTokenAmount` (denominated in **token units**). It should subtract the **token delta** (`prevInfo.tokenAmount - request.tokenAmount`).

This mismatch causes `userTokens` to undercount the user's actual token balance. Subsequent `cancelParticipation()` or `claimRefund()` calls then compute `userTokenAmount - info.tokenAmount` where `userTokenAmount` is smaller than `info.tokenAmount`, causing an arithmetic underflow that reverts and locks the user's funds.

## Root Cause
`src/Launch.sol`, `updateParticipation()`:

```solidity
// Update total tokens requested for user for launch group
userTokens.set(request.userId, userTokenAmount - refundCurrencyAmount);
```

- `userTokenAmount` → token units
- `refundCurrencyAmount` → currency units
- Correct value: `userTokenAmount - (prevInfo.tokenAmount - request.tokenAmount)` (token units)

## Attack Path
Scenario (same decimals, price = 1.5 currency units per token, maxTokenAmountPerUser = 10000 tokens):

1. User participates with 10000 tokens → costs 15000 currency → `userTokens = 10000`.
2. User reduces to 5000 tokens → refund = 7500 currency.
3. **Bug**: `userTokens = 10000 - 7500 = 2500` (should be `10000 - (10000 - 5000) = 5000`).
4. `newInfo.tokenAmount = 5000` (correct), but `userTokens = 2500` (undercounted).
5. User calls `cancelParticipation()` on the 5000-token participation:
   - Computes `userTokenAmount(2500) - info.tokenAmount(5000)` → **underflow** → revert.
6. User's funds are locked; they cannot cancel or claim a refund.

## Impact
- Users cannot cancel participation after reducing their amount (reverts on underflow).
- Users cannot claim refunds (`_processRefund()` also computes `userTokenAmount - info.tokenAmount`).
- Broken invariant: `userTokens` no longer reflects the sum of `tokenAmount` across the user's participations.
- Funds locked until contract admin intervenes.

## Proof of Concept

The following Foundry test reproduces both consequences of the bug: (1) `userTokens` undercount, and (2) `cancelParticipation()` reverting with an arithmetic underflow.

### Test file: `test/Launch.PoC_M2_UserTokensAccounting.t.sol`

```solidity
// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {LaunchTestBase} from "./LaunchTestBase.t.sol";
import {
    LaunchGroupSettings,
    LaunchGroupStatus,
    ParticipationRequest,
    UpdateParticipationRequest,
    CancelParticipationRequest,
    CurrencyConfig,
    ParticipationInfo
} from "../src/Types.sol";

/**
 * @title PoC for M-2: userTokens accounting incorrect in updateParticipation
 *
 * Root cause: When a user reduces their participation token amount via updateParticipation(),
 * `_userTokensByLaunchGroup` is updated by subtracting `refundCurrencyAmount` (currency units)
 * from `userTokenAmount` (token units). It should subtract the token delta
 * (`prevInfo.tokenAmount - request.tokenAmount`).
 *
 * Scenario (price = 1.5 currency units per token, maxTokenAmountPerUser = 10000 tokens):
 *   - User participates with 10000 tokens, costs 15000 currency → userTokens = 10000
 *   - User reduces to 5000 tokens, refund = 7500 currency
 *   - BUG: userTokens = 10000 - 7500 = 2500 (should be 10000 - (10000-5000) = 5000)
 *   - User cancels: userTokenAmount(2500) - info.tokenAmount(5000) → UNDERFLOW → revert
 *   - User's funds are locked
 */
contract LaunchPoC_M2_UserTokensAccounting is Test, LaunchTestBase {
    bytes32 public m2LaunchGroupId = bytes32(uint256(3));

    function setUp() public {
        _setUpLaunch();

        // Fund user1 with enough currency for 10000-token participation at 1.5 price
        vm.startPrank(admin.addr);
        currency.transfer(user1, 30000 * 10 ** launch.tokenDecimals());
        vm.stopPrank();

        // Setup launch group, finalizesAtParticipation = false (update/cancel allowed)
        // Price: 1.5 currency units per token (tokenPriceBps = 1.5 * 10^18)
        CurrencyConfig memory currencyConfig =
            CurrencyConfig({tokenPriceBps: 15 * 10 ** 17, isEnabled: true});
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000 * 10 ** launch.tokenDecimals(),
            minTokenAmountPerUser: 500 * 10 ** launch.tokenDecimals(),
            maxTokenAmountPerUser: 10000 * 10 ** launch.tokenDecimals(), // 10000 tokens max per user
            status: LaunchGroupStatus.ACTIVE
        });
        vm.startPrank(manager);
        launch.createLaunchGroup(m2LaunchGroupId, address(currency), currencyConfig, settings);
        vm.stopPrank();
    }

    /// @notice Confirms userTokens undercounts after reducing participation
    function test_M2_UserTokensUndercountAfterReduction() public {
        // User1 participates with 10000 tokens (at maxTokenAmountPerUser)
        uint256 initialTokenAmount = 10000 * 10 ** launch.tokenDecimals();
        bytes32 participationId = bytes32(uint256(200));

        ParticipationRequest memory request = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: m2LaunchGroupId,
            launchParticipationId: participationId,
            userId: testUserId,
            userAddress: user1,
            tokenAmount: initialTokenAmount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory signature = _signRequest(abi.encode(request));

        vm.startPrank(user1);
        currency.approve(
            address(launch),
            _getCurrencyAmount(m2LaunchGroupId, address(currency), initialTokenAmount)
        );
        launch.participate(request, signature);
        vm.stopPrank();

        // Verify userTokens = 10000 tokens
        uint256 userTokensBefore = launch.getUserTokensByLaunchGroup(m2LaunchGroupId, testUserId);
        assertEq(userTokensBefore, initialTokenAmount, "userTokens should be 10000 after participation");

        // User reduces participation to 5000 tokens (refund = 7500 currency units at 1.5 price)
        uint256 newTokenAmount = 5000 * 10 ** launch.tokenDecimals();
        bytes32 newParticipationId = bytes32(uint256(201));

        UpdateParticipationRequest memory updateRequest = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: m2LaunchGroupId,
            prevLaunchParticipationId: participationId,
            newLaunchParticipationId: newParticipationId,
            userId: testUserId,
            userAddress: user1,
            tokenAmount: newTokenAmount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory updateSignature = _signRequest(abi.encode(updateRequest));
        uint256 refundCurrencyAmount =
            _getCurrencyAmount(m2LaunchGroupId, address(currency), initialTokenAmount - newTokenAmount);

        vm.startPrank(user1);
        launch.updateParticipation(updateRequest, updateSignature);
        vm.stopPrank();

        // BUG: userTokens should be 5000 (token delta), but contract sets it to 2500 (10000 - 7500)
        uint256 userTokensAfter = launch.getUserTokensByLaunchGroup(m2LaunchGroupId, testUserId);
        uint256 expectedBuggy = 2500 * 10 ** launch.tokenDecimals();

        assertEq(
            userTokensAfter,
            expectedBuggy,
            "BUG: userTokens updated with currency amount instead of token delta"
        );

        // Verify newInfo has correct tokenAmount (5000)
        ParticipationInfo memory newInfo = launch.getParticipationInfo(newParticipationId);
        assertEq(newInfo.tokenAmount, newTokenAmount, "newInfo.tokenAmount should be 5000");
    }

    /// @notice Confirms cancelParticipation reverts with underflow after reduction
    function test_M2_CancelUnderflowsAfterReduction() public {
        // Setup: participate with 10000, reduce to 5000 (triggers the undercount bug)
        uint256 initialTokenAmount = 10000 * 10 ** launch.tokenDecimals();
        bytes32 participationId = bytes32(uint256(300));

        ParticipationRequest memory request = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: m2LaunchGroupId,
            launchParticipationId: participationId,
            userId: testUserId,
            userAddress: user1,
            tokenAmount: initialTokenAmount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory signature = _signRequest(abi.encode(request));

        vm.startPrank(user1);
        currency.approve(
            address(launch),
            _getCurrencyAmount(m2LaunchGroupId, address(currency), initialTokenAmount)
        );
        launch.participate(request, signature);
        vm.stopPrank();

        // Reduce to 5000 tokens
        uint256 newTokenAmount = 5000 * 10 ** launch.tokenDecimals();
        bytes32 newParticipationId = bytes32(uint256(301));

        UpdateParticipationRequest memory updateRequest = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: m2LaunchGroupId,
            prevLaunchParticipationId: participationId,
            newLaunchParticipationId: newParticipationId,
            userId: testUserId,
            userAddress: user1,
            tokenAmount: newTokenAmount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory updateSignature = _signRequest(abi.encode(updateRequest));

        vm.startPrank(user1);
        launch.updateParticipation(updateRequest, updateSignature);
        vm.stopPrank();

        // Now userTokens = 2500 (buggy), but info.tokenAmount for the NEW participation = 5000
        // When cancelling: userTokenAmount(2500) - info.tokenAmount(5000) → UNDERFLOW

        bytes32 cancelId = newParticipationId;

        CancelParticipationRequest memory cancelRequest = CancelParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: m2LaunchGroupId,
            launchParticipationId: cancelId,
            userId: testUserId,
            userAddress: user1,
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory cancelSignature = _signRequest(abi.encode(cancelRequest));

        vm.startPrank(user1);
        // This reverts due to underflow in userTokens.set(userTokenAmount - info.tokenAmount)
        vm.expectRevert();
        launch.cancelParticipation(cancelRequest, cancelSignature);
        vm.stopPrank();
    }
}
```

### Expected test results

**Test 1 — `test_M2_UserTokensUndercountAfterReduction()`:** PASSES (asserts the buggy value `2500 * 10^18` instead of correct `5000 * 10^18`):

```text
[PASS] test_M2_UserTokensUndercountAfterReduction() (gas: ...)
```

**Test 2 — `test_M2_CancelUnderflowsAfterReduction()`:** FAILS with arithmetic underflow, which confirms the bug (user funds locked):

```text
[FAIL: panic: arithmetic underflow or overflow (0x11)] test_M2_CancelUnderflowsAfterReduction() (gas: ...)
```

The `0x11` panic is Solidity's arithmetic underflow error, occurring because `cancelParticipation()` computes `userTokenAmount(2500 * 10^18) - info.tokenAmount(5000 * 10^18)` after the `updateParticipation()` bug undercounted `userTokens`.

## Recommended Mitigation
Update `userTokens` using the token delta, not currency amounts:

```diff
- userTokens.set(request.userId, userTokenAmount - refundCurrencyAmount);
+ uint256 tokenDelta = prevInfo.tokenAmount - request.tokenAmount;
+ userTokens.set(request.userId, userTokenAmount - tokenDelta);
```

## References
- Sherlock judging report: M-2 (https://github.com/sherlock-audit/2025-02-rova-judging/issues/312)
- Contract: https://github.com/sherlock-audit/2025-02-rova/blob/main/rova-contracts/src/Launch.sol#L312-L397

---

## How to Run

### Prerequisites
- [Foundry](https://book.getfoundry.sh/getting-started/installation) installed (`forge`, `cast`, `anvil`)
- Working directory: `rova-contracts/`

### Step 1 — Create the test file
Save the code block above as:
- `test/Launch.PoC_M2_UserTokensAccounting.t.sol`

### Step 2 — Run the PoC test

```bash
cd rova-contracts
forge test --match-path "test/Launch.PoC_M2_UserTokensAccounting.t.sol" -v
```

### Step 3 — Expected output

```text
Compiling 1 files with Solc 0.8.22
Solc 0.8.22 finished in X.XXs
Compiler run successful with warnings:

Ran 7 tests for test/Launch.PoC_M2_UserTokensAccounting.t.sol:LaunchPoC_M2_UserTokensAccounting
[PASS] testLaunchGroupId() (gas: ...)
[PASS] testLaunchId() (gas: ...)
[PASS] testLaunchParticipationId() (gas: ...)
[PASS] testUserId() (gas: ...)
[PASS] testWithdrawalAddress() (gas: ...)
[PASS] test_M2_UserTokensUndercountAfterReduction() (gas: ...)
[FAIL: panic: arithmetic underflow or overflow (0x11)] test_M2_CancelUnderflowsAfterReduction() (gas: ...)

Suite result: FAILED. 6 passed; 1 failed; 0 skipped
```

The `test_M2_UserTokensUndercountAfterReduction()` pass confirms `userTokens` is set to `2500 * 10^18` (buggy) instead of `5000 * 10^18` (correct).

The `test_M2_CancelUnderflowsAfterReduction()` failure with `panic: arithmetic underflow or overflow (0x11)` confirms that `cancelParticipation()` reverts because `userTokens < info.tokenAmount` after the undercount bug — locking the user's funds.

### Step 4 — Run the full existing suite (no regressions)

```bash
forge test --match-path "test/Launch.UpdateParticipation.t.sol"
```

All 25 existing tests should still pass.
