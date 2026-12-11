// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Implementation
/// @notice Logic contract executed via delegatecall. Its own storage is never
///         touched when called through a delegatecall-based executor; the
///         caller's storage is modified instead.
/// @dev Storage layout (slot 0): `number`. Any contract delegating into this
///      logic MUST reserve an identical slot 0 layout, or state will corrupt.
contract Implementation {
    // ---------------------------------------------------------------------
    // Storage
    // ---------------------------------------------------------------------

    /// @dev Slot 0
    uint256 public number;

    // ---------------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------------

    event NumberSet(address indexed caller, uint256 oldNumber, uint256 newNumber);
    event Incremented(address indexed caller, uint256 newNumber);
    event Decremented(address indexed caller, uint256 newNumber);

    // ---------------------------------------------------------------------
    // Errors
    // ---------------------------------------------------------------------

    error Implementation__Underflow();
    error Implementation__Overflow();

    // ---------------------------------------------------------------------
    // Logic
    // ---------------------------------------------------------------------

    function setNumber(uint256 newNumber) external {
        uint256 oldNumber = number;
        number = newNumber;
        emit NumberSet(msg.sender, oldNumber, newNumber);
    }

    function increment() external {
        if (number == type(uint256).max) revert Implementation__Overflow();
        number += 1;
        emit Incremented(msg.sender, number);
    }

    function decrement() external {
        if (number == 0) revert Implementation__Underflow();
        number -= 1;
        emit Decremented(msg.sender, number);
    }

    function getNumber() external view returns (uint256) {
        return number;
    }

    /// @notice Returns the msg.sender seen by this code. Under delegatecall this
    ///         is the original external caller, not the executor contract.
    function getSender() external view returns (address) {
        return msg.sender;
    }

    /// @notice Returns msg.value seen by this code. Under delegatecall this is
    ///         the value sent to the executor, forwarded unchanged.
    function getValue() external payable returns (uint256) {
        return msg.value;
    }
}
