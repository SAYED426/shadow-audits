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
 * This causes userTokens to undercount. Later cancelParticipation() then computes
 * `userTokenAmount - info.tokenAmount` where userTokens < info.tokenAmount → underflow → revert.
 *
 * Scenario (same decimals, price = 1.5 currency units per token):
 *   - maxTokenAmountPerUser: 10000 tokens
 *   - User participates with 10000 tokens, costs 15000 currency → userTokens = 10000
 *   - User reduces to 5000 tokens, refund = 7500 currency
 *   - BUG: userTokens = 10000 - 7500 = 2500 (should be 10000 - (10000-5000) = 5000)
 *   - newInfo.tokenAmount = 5000 (correct), but userTokens = 2500 (undercounted)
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
        // With price 1.5: 10000 tokens cost 15000 currency, reduce to 5000 tokens, refund 7500 currency
        // BUG: userTokens = 10000 - 7500 = 2500 (currency units subtracted from token units)
        // CORRECT: userTokens = 10000 - (10000 - 5000) = 5000 (token delta)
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
        launch.cancelParticipation(cancelRequest, cancelSignature);
        vm.stopPrank();
    }
}
