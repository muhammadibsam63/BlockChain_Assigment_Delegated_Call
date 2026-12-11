// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title SecureDelegatecallExecutor
/// @notice Hardened delegatecall executor. Only the owner can choose the
///         implementation; callers can never supply an implementation address.
///
/// Storage assumptions (part of the security contract):
///  - slot 0: `number` (uint256), identical to Implementation.sol's slot 0.
///  - owner and implementation are kept in hashed (EIP-1967 style) slots so
///    they cannot collide with the implementation's sequential layout.
///  - Any new implementation must keep slot 0 compatible and must not write
///    to the hashed admin slots.
///
/// NOTE: This contract has not been independently audited.
contract SecureDelegatecallExecutor {
    // ---------------------------------------------------------------------
    // Storage
    // ---------------------------------------------------------------------

    /// @dev Slot 0: shared with the implementation's `number`.
    uint256 public number;

    /// @dev Admin slots, derived from hashes to avoid sequential collisions.
    bytes32 private constant _OWNER_SLOT = bytes32(uint256(keccak256("delegatecall.demo.secure.owner")) - 1);
    bytes32 private constant _IMPLEMENTATION_SLOT =
        bytes32(uint256(keccak256("delegatecall.demo.secure.implementation")) - 1);

    // ---------------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------------

    event ImplementationUpdated(address indexed previous, address indexed current);
    event OwnershipTransferred(address indexed previous, address indexed current);
    event SecureExecution(address indexed implementation, address indexed caller, bool success);

    // ---------------------------------------------------------------------
    // Errors
    // ---------------------------------------------------------------------

    error SecureExecutor__NotOwner(address caller);
    error SecureExecutor__ZeroAddress();
    error SecureExecutor__NoCodeAtImplementation(address target);

    // ---------------------------------------------------------------------
    // Modifiers
    // ---------------------------------------------------------------------

    modifier onlyOwner() {
        if (msg.sender != owner()) revert SecureExecutor__NotOwner(msg.sender);
        _;
    }

    // ---------------------------------------------------------------------
    // Constructor
    // ---------------------------------------------------------------------

    constructor(address initialImplementation) {
        if (initialImplementation == address(0)) revert SecureExecutor__ZeroAddress();
        _requireCode(initialImplementation);

        _setOwner(msg.sender);
        _setImplementation(initialImplementation);
    }

    // ---------------------------------------------------------------------
    // Views
    // ---------------------------------------------------------------------

    function owner() public view returns (address a) {
        bytes32 s = _OWNER_SLOT;
        assembly {
            a := sload(s)
        }
    }

    function implementation() public view returns (address a) {
        bytes32 s = _IMPLEMENTATION_SLOT;
        assembly {
            a := sload(s)
        }
    }

    // ---------------------------------------------------------------------
    // Admin
    // ---------------------------------------------------------------------

    function setImplementation(address newImplementation) external onlyOwner {
        if (newImplementation == address(0)) revert SecureExecutor__ZeroAddress();
        _requireCode(newImplementation);

        address previous = implementation();
        _setImplementation(newImplementation);
        emit ImplementationUpdated(previous, newImplementation);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert SecureExecutor__ZeroAddress();
        address previous = owner();
        _setOwner(newOwner);
        emit OwnershipTransferred(previous, newOwner);
    }

    // ---------------------------------------------------------------------
    // Execution
    // ---------------------------------------------------------------------

    /// @notice Runs `data` against the owner-configured implementation.
    function execute(bytes calldata data) external payable returns (bytes memory returnData) {
        address impl = implementation();
        _requireCode(impl);

        bool success;
        (success, returnData) = impl.delegatecall(data);
        emit SecureExecution(impl, msg.sender, success);

        if (!success) {
            _bubbleRevert(returnData);
        }
    }

    // ---------------------------------------------------------------------
    // Internal
    // ---------------------------------------------------------------------

    function _setOwner(address a) private {
        bytes32 s = _OWNER_SLOT;
        assembly {
            sstore(s, a)
        }
    }

    function _setImplementation(address a) private {
        bytes32 s = _IMPLEMENTATION_SLOT;
        assembly {
            sstore(s, a)
        }
    }

    function _requireCode(address target) private view {
        if (target.code.length == 0) revert SecureExecutor__NoCodeAtImplementation(target);
    }

    /// @dev Re-raises the delegatecall's revert data unchanged.
    function _bubbleRevert(bytes memory returnData) private pure {
        assembly {
            revert(add(returnData, 32), mload(returnData))
        }
    }
}
