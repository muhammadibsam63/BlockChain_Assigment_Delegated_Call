// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title DelegatecallExecutor
/// @notice Demonstrates delegatecall. This contract's storage is what gets
///         modified; the implementation's code runs against it.
/// @dev Intentionally UNSAFE for production: it lets anyone choose the
///      implementation. See SecureDelegatecallExecutor for the hardened version.
contract DelegatecallExecutor {
    // ---------------------------------------------------------------------
    // Storage (must match implementation layout for slot 0)
    // ---------------------------------------------------------------------

    /// @dev Slot 0
    uint256 public number;

    // ---------------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------------

    event DelegatecallExecuted(
        address indexed implementation,
        address indexed originalCaller,
        bytes4 indexed selector,
        uint256 value,
        bool success
    );

    // ---------------------------------------------------------------------
    // Errors
    // ---------------------------------------------------------------------

    error DelegatecallExecutor__DelegatecallFailed(bytes returnData);

    // ---------------------------------------------------------------------
    // Core
    // ---------------------------------------------------------------------

    /// @notice Executes `data` against `implementation` via delegatecall.
    /// @return returnData Raw bytes returned by the implementation.
    function execute(address implementation, bytes memory data) public payable returns (bytes memory returnData) {
        bool success;
        (success, returnData) = implementation.delegatecall(data);

        emit DelegatecallExecuted(implementation, msg.sender, _selector(data), msg.value, success);

        if (!success) {
            revert DelegatecallExecutor__DelegatecallFailed(returnData);
        }
    }

    // ---------------------------------------------------------------------
    // Convenience wrappers
    // ---------------------------------------------------------------------

    function setNumber(address implementation, uint256 newNumber) external {
        execute(implementation, abi.encodeWithSignature("setNumber(uint256)", newNumber));
    }

    function increment(address implementation) external {
        execute(implementation, abi.encodeWithSignature("increment()"));
    }

    function decrement(address implementation) external {
        execute(implementation, abi.encodeWithSignature("decrement()"));
    }

    function getNumber(address implementation) external returns (uint256) {
        bytes memory ret = execute(implementation, abi.encodeWithSignature("getNumber()"));
        return abi.decode(ret, (uint256));
    }

    function getSender(address implementation) external returns (address) {
        bytes memory ret = execute(implementation, abi.encodeWithSignature("getSender()"));
        return abi.decode(ret, (address));
    }

    function getValue(address implementation) external payable returns (uint256) {
        bytes memory ret = execute(implementation, abi.encodeWithSignature("getValue()"));
        return abi.decode(ret, (uint256));
    }

    // ---------------------------------------------------------------------
    // Internal helpers
    // ---------------------------------------------------------------------

    function _selector(bytes memory data) private pure returns (bytes4 sel) {
        if (data.length >= 4) {
            assembly {
                sel := mload(add(data, 32))
            }
        }
    }
}
