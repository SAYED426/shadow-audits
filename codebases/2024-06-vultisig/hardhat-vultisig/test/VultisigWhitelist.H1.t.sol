// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VultisigWhitelisted} from "../contracts/extensions/VultisigWhitelisted.sol";
import {Whitelist} from "../contracts/Whitelist.sol";
import {MockOracleSuccess} from "../contracts/mocks/MockOracleSuccess.sol";

/**
 * H-1: an address with whitelist index 0 (never whitelisted) can buy during the sale.
 *
 * checkWhitelist() gates buys solely on `from == _pool`, so the address configured as the pool
 * reaches the same code path as Uniswap V3. An EOA stands in for the pool here. Only the
 * whitelist gate is under test — the ETH payment happens on Uniswap, outside these contracts.
 */
contract VultisigWhitelistH1Test is Test {
    VultisigWhitelisted token;
    Whitelist whitelist;
    MockOracleSuccess oracle;

    address constant POOL = address(0xB0E1);
    address constant ATTACKER = address(0xBad);

    uint256 constant BUY_AMOUNT = 1e18;

    function setUp() public {
        token = new VultisigWhitelisted();
        whitelist = new Whitelist();
        oracle = new MockOracleSuccess();

        // Fund the stand-in pool with VULT to sell.
        token.transfer(POOL, 100e18);

        whitelist.setVultisig(address(token));
        token.setWhitelistContract(address(whitelist));
        whitelist.setPool(POOL);
        whitelist.setOracle(address(oracle));
        whitelist.setLocked(false);

        // Owner opens the sale to whitelist index 1.
        whitelist.setAllowedWhitelistIndex(1);
    }

    function test_H1_UnwhitelistedBuyerReceivesTokens() public {
        assertEq(whitelist.whitelistIndex(ATTACKER), 0, "attacker must have index 0 (not whitelisted)");
        assertEq(whitelist.allowedWhitelistIndex(), 1, "sale open to whitelist index 1");

        // Simulate the pool selling VULT to the unwhitelisted address.
        vm.prank(POOL);
        token.transfer(ATTACKER, BUY_AMOUNT);

        // An address that was never whitelisted must not receive tokens during the sale.
        assertEq(
            token.balanceOf(ATTACKER),
            0,
            "BUG: unwhitelisted address (index 0) bought VULT during the whitelist sale"
        );
    }
}
