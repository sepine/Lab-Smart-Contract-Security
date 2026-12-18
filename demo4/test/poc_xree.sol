// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/xree.sol";
import "../src/attacker.sol";

/// @title CrossFunctionReentrancyTest
/// @notice Demonstrates that cross-function reentrancy in VulnerableVault
///         can drain the vault while leaving internal accounting inconsistent.
contract CrossFunctionReentrancyTest is Test {
    VulnerableVault vault;
    Attacker attacker;
    address helper;
    address victim;

    /// @dev Allow the test contract to receive ETH from Attacker.attack().
    receive() external payable {}

    function setUp() public {
        vault = new VulnerableVault();
        helper = address(uint160(uint256(keccak256("helper"))));
        victim = address(uint160(uint256(keccak256("victim"))));

        vm.deal(victim, 10 ether);
        vm.prank(victim);
        vault.deposit{value: 10 ether}();

        attacker = new Attacker(address(vault), helper);
        vm.deal(address(attacker), 1 ether);
    }

    function testCrossFunctionReentrancyDrainsVault() public {
        uint256 vaultBalanceBefore = address(vault).balance;
        uint256 attackerEthBefore = address(attacker).balance;

        attacker.attack{value: 1 ether}();

        uint256 vaultBalanceAfter = address(vault).balance;
        uint256 helperBalanceAfter = vault.balanceOf(helper);
        uint256 attackerInternalAfter = vault.balanceOf(address(attacker));

        assertEq(vaultBalanceAfter, 0, "vault should be drained");
        assertEq(helperBalanceAfter, 1 ether, "helper should gain stale balance");
        assertEq(
            attackerInternalAfter,
            type(uint256).max - 11 ether + 1,
            "attacker internal balance should wrap"
        );
        assertEq(vault.balanceOf(victim), 10 ether, "victim internal balance untouched");
        assertTrue(vault.totalDeposits() != 10 ether, "totalDeposits should be corrupted");

        uint256 normalSum = vault.balanceOf(victim) + helperBalanceAfter;
        assertTrue(normalSum != vault.totalDeposits(), "internal accounting should be inconsistent");

        // Attacker forwarded all drained ETH to the test contract.
        assertEq(address(attacker).balance, 0, "attacker forwarded all drained ETH");

        emit log_named_uint("vault ETH before", vaultBalanceBefore);
        emit log_named_uint("vault ETH after", vaultBalanceAfter);
        emit log_named_uint("attacker ETH before", attackerEthBefore);
        emit log_named_uint("helper internal balance", helperBalanceAfter);
        emit log_named_uint("attacker internal balance (wrapped)", attackerInternalAfter);
        emit log_named_uint("victim internal balance", vault.balanceOf(victim));
        emit log_named_uint("totalDeposits", vault.totalDeposits());
    }
}