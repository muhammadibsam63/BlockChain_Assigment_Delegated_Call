// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {Implementation} from "../src/Implementation.sol";
import {DelegatecallExecutor} from "../src/DelegatecallExecutor.sol";
import {SecureDelegatecallExecutor} from "../src/SecureDelegatecallExecutor.sol";

/// @notice Deploys to local Anvil (chain 31337) or Ethereum Sepolia (11155111).
/// Private key is read from the environment; never hardcode it.
///
/// Local:   forge script script/Deploy.s.sol --rpc-url anvil --broadcast
/// Sepolia: forge script script/Deploy.s.sol --rpc-url sepolia --broadcast --verify
contract Deploy is Script {
    uint256 internal constant ANVIL_CHAIN_ID = 31337;
    uint256 internal constant SEPOLIA_CHAIN_ID = 11155111;

    function run() external {
        require(block.chainid == ANVIL_CHAIN_ID || block.chainid == SEPOLIA_CHAIN_ID, "Deploy: unsupported chain");

        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerKey);

        Implementation impl = new Implementation();
        DelegatecallExecutor exec = new DelegatecallExecutor();
        SecureDelegatecallExecutor secure = new SecureDelegatecallExecutor(address(impl));

        vm.stopBroadcast();

        console.log("Chain ID:            ", block.chainid);
        console.log("Implementation:      ", address(impl));
        console.log("DelegatecallExecutor:", address(exec));
        console.log("SecureExecutor:      ", address(secure));
    }
}
