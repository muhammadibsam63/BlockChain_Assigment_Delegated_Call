// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title StorageCollisionDemo
/// @notice Isolated, educational demonstration of how a mismatched storage
///         layout causes delegatecall to overwrite the wrong state variable.
///
/// Layout of the caller (BadProxy):
///     slot 0: owner    (address)
///     slot 1: number   (uint256)
///
/// Layout of the logic contract (SetterLogic):
///     slot 0: number   (uint256)
///
/// When SetterLogic.setNumber runs under delegatecall, it writes to slot 0,
/// which is BadProxy.owner, not BadProxy.number. The owner is silently
/// overwritten with an attacker-chosen integer.

/// @dev Logic contract written against slot 0 = number.
contract SetterLogic {
    uint256 public number;

    function setNumber(uint256 newNumber) external {
        number = newNumber;
    }
}

/// @dev Caller with a different layout: slot 0 = owner.
contract BadProxy {
    address public owner;
    uint256 public number;

    constructor() {
        owner = msg.sender;
    }

    function forward(address logic, bytes memory data) external returns (bytes memory) {
        (bool ok, bytes memory ret) = logic.delegatecall(data);
        require(ok, "delegatecall failed");
        return ret;
    }
}
