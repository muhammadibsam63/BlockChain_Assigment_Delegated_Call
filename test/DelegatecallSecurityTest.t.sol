// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Implementation} from "../src/Implementation.sol";
import {SecureDelegatecallExecutor} from "../src/SecureDelegatecallExecutor.sol";
import {SetterLogic, BadProxy} from "../src/StorageCollisionDemo.sol";

contract DelegatecallSecurityTest is Test {
    Implementation internal impl;
    SecureDelegatecallExecutor internal secure;

    address internal owner = makeAddr("owner");
    address internal attacker = makeAddr("attacker");
    address internal newOwner = makeAddr("newOwner");

    function setUp() public {
        impl = new Implementation();
        vm.prank(owner);
        secure = new SecureDelegatecallExecutor(address(impl));
    }

    // --- Access control ---------------------------------------------------

    function test_OwnerIsSetOnDeploy() public view {
        assertEq(secure.owner(), owner);
        assertEq(secure.implementation(), address(impl));
    }

    function test_UnauthorizedSetImplementationReverts() public {
        Implementation other = new Implementation();
        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(SecureDelegatecallExecutor.SecureExecutor__NotOwner.selector, attacker));
        secure.setImplementation(address(other));
    }

    function test_UnauthorizedTransferOwnershipReverts() public {
        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(SecureDelegatecallExecutor.SecureExecutor__NotOwner.selector, attacker));
        secure.transferOwnership(attacker);
    }

    function test_OwnerCanChangeImplementation() public {
        Implementation other = new Implementation();
        vm.prank(owner);
        secure.setImplementation(address(other));
        assertEq(secure.implementation(), address(other));
    }

    function test_OwnerCanTransferOwnership() public {
        vm.prank(owner);
        secure.transferOwnership(newOwner);
        assertEq(secure.owner(), newOwner);
    }

    // --- Validation -------------------------------------------------------

    function test_ZeroAddressImplementationReverts() public {
        vm.prank(owner);
        vm.expectRevert(SecureDelegatecallExecutor.SecureExecutor__ZeroAddress.selector);
        secure.setImplementation(address(0));
    }

    function test_ZeroAddressOwnerReverts() public {
        vm.prank(owner);
        vm.expectRevert(SecureDelegatecallExecutor.SecureExecutor__ZeroAddress.selector);
        secure.transferOwnership(address(0));
    }

    function test_ContractWithoutCodeReverts() public {
        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(SecureDelegatecallExecutor.SecureExecutor__NoCodeAtImplementation.selector, attacker)
        );
        secure.setImplementation(attacker); // EOA, no code
    }

    // --- Safe execution ---------------------------------------------------

    function test_ExecuteStoresInCallerStorage() public {
        secure.execute(abi.encodeCall(Implementation.setNumber, (123)));
        assertEq(secure.number(), 123);
        assertEq(impl.number(), 0);
    }

    function test_ExecuteBubblesRevertReason() public {
        vm.expectRevert(Implementation.Implementation__Underflow.selector);
        secure.execute(abi.encodeCall(Implementation.decrement, ()));
    }

    function test_ExecutePreservesMsgSenderAndValue() public {
        vm.deal(attacker, 1 ether);
        vm.prank(attacker);
        bytes memory ret = secure.execute{value: 0.5 ether}(abi.encodeCall(Implementation.getValue, ()));
        assertEq(abi.decode(ret, (uint256)), 0.5 ether);
        assertEq(address(secure).balance, 0.5 ether);
    }

    // --- Storage collision demonstration ----------------------------------

    function test_StorageCollisionOverwritesOwner() public {
        BadProxy bad = new BadProxy();
        SetterLogic logic = new SetterLogic();
        address originalOwner = bad.owner();

        // Logic writes slot 0, which is BadProxy.owner, not BadProxy.number.
        bad.forward(address(logic), abi.encodeCall(SetterLogic.setNumber, (uint256(uint160(attacker)))));

        assertEq(bad.number(), 0);
        assertEq(bad.owner(), attacker);
        assertTrue(bad.owner() != originalOwner);
    }

    function test_SecureExecutorAvoidsCollisionWithAdminSlots() public {
        // number lives in slot 0; owner and implementation live in hashed slots.
        secure.execute(abi.encodeCall(Implementation.setNumber, (type(uint256).max)));
        assertEq(secure.owner(), owner);
        assertEq(secure.implementation(), address(impl));
    }
}
