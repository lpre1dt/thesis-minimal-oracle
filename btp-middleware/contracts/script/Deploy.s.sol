// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {ProcessStateConsumer} from "../src/ProcessStateConsumer.sol";

contract Deploy is Script {
    // Anvil default account #0 (well-known local test key)
    uint256 constant DEPLOYER_KEY =
        0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;

    function run() external {
        address oracle = vm.envAddress("ORACLE_ADDRESS");

        vm.startBroadcast(DEPLOYER_KEY);
        ProcessStateConsumer c = new ProcessStateConsumer(oracle);
        vm.stopBroadcast();

        console2.log("ProcessStateConsumer deployed to:", address(c));
    }
}
