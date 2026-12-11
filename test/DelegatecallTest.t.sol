// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Implementation} from "../src/Implementation.sol";
import {DelegatecallExecutor} from "../src/DelegatecallExecutor.sol";

contract DelegatecallTest is Test {
    Implementation internal impl;
    DelegatecallExecutor internal exec;

    address internal alice = makeAddr("alice");

    function setUp() public {
        impl = new Implementation();
        exec = new DelegatecallExecutor();
        vm.deal(alice, 10 ether);
    }

    // --- Deployment -------------------------------------------------------

    function test_Deployment() public view {
        assertEq(impl.number(), 0);
        assertEq(exec.number(), 0);
    }

    // --- Successful delegatecall and storage context ----------------------

    function test_SetNumberModifiesCallerStorage() public {
        exec.setNumber(address(impl), 42);
        assertEq(exec.number(), 42);
    }

    function test_ImplementationStorageUnchanged() public {
        exec.setNumber(address(impl), 42);
        assertEq(impl.number(), 0);
    }

    function test_EmitsExecutionEvent() public {
        vm.expectEmit(true, true, true, true, address(exec));
        emit DelegatecallExecutor.DelegatecallExecuted(
            address(impl), address(this), Implementation.setNumber.selector, 0, true
        );
        exec.execute(address(impl), abi.encodeCall(Implementation.setNumber, (7)));
    }

    // --- Increment / decrement -------------------------------------------

    function test_IncrementAndDecrement() public {
        exec.setNumber(address(impl), 5);
        exec.increment(address(impl));
        assertEq(exec.number(), 6);
        exec.decrement(address(impl));
        assertEq(exec.number(), 5);
    }

    // --- Return data decoding --------------------------------------------

    function test_GetNumberDecodesReturnData() public {
        exec.setNumber(address(impl), 99);
        assertEq(exec.getNumber(address(impl)), 99);
    }

    // --- msg.sender preservation -----------------------------------------

    function test_MsgSenderPreserved() public {
        vm.prank(alice);
        assertEq(exec.getSender(address(impl)), alice);
    }

    // --- msg.value preservation ------------------------------------------

    function test_MsgValuePreserved() public {
        vm.prank(alice);
        uint256 seen = exec.getValue{value: 1 ether}(address(impl));
        assertEq(seen, 1 ether);
        assertEq(address(exec).balance, 1 ether);
    }

    // --- Failure and revert handling -------------------------------------

    function test_DecrementUnderflowWrapsRevertData() public {
        bytes memory inner = abi.encodeWithSelector(Implementation.Implementation__Underflow.selector);
        vm.expectRevert(
            abi.encodeWithSelector(DelegatecallExecutor.DelegatecallExecutor__DelegatecallFailed.selector, inner)
        );
        exec.decrement(address(impl));
    }

    function test_InvalidImplementationNoCodeReverts() public {
        // An EOA has no code, so delegatecall succeeds trivially with empty
        // return data. getNumber() must then fail to decode.
        vm.expectRevert();
        exec.getNumber(alice);
    }
}
