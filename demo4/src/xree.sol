// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VulnerableVault
/// @notice A simplified vault that supports deposit, withdraw, and internal transfer.
/// @dev Intentionally vulnerable to cross-function reentrancy for educational purposes.
contract VulnerableVault {
    mapping(address => uint256) public balances;
    uint256 public totalDeposits;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event Transferred(address indexed from, address indexed to, uint256 amount);

    /// @notice Deposit ETH into the vault.
    function deposit() external payable {
        require(msg.value > 0, "zero deposit");
        balances[msg.sender] += msg.value;
        totalDeposits += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Withdraw ETH from the vault.
    /// @dev State is updated AFTER the external call, enabling reentrancy.
    function withdraw(uint256 amount) external {
        require(balances[msg.sender] >= amount, "insufficient balance");
        require(address(this).balance >= amount, "insufficient vault balance");

        // External call happens before state update.
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        unchecked {
            balances[msg.sender] -= amount;
            totalDeposits -= amount;
        }
        emit Withdrawn(msg.sender, amount);
    }

    /// @notice Transfer internal balance to another user.
    /// @dev This function does NOT have a reentrancy guard, so it can be called
    ///      from the fallback of withdraw() while balances[msg.sender] is still stale.
    function transfer(address to, uint256 amount) external {
        require(balances[msg.sender] >= amount, "insufficient balance");
        balances[msg.sender] -= amount;
        balances[to] += amount;
        emit Transferred(msg.sender, to, amount);
    }

    /// @notice View helper to read a user's balance.
    function balanceOf(address user) external view returns (uint256) {
        return balances[user];
    }
}