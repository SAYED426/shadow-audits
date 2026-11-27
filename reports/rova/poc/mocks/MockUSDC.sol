// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.22;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @notice USDC-like ERC20 with 6 decimals for M-1 PoC
contract MockUSDC is ERC20 {
    constructor() ERC20("USDC", "USDC") {
        _mint(msg.sender, 1_000_000 * 10 ** 6);
    }

    function decimals() public pure virtual override returns (uint8) {
        return 6;
    }
}
