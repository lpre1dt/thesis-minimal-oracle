// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ProcessStateConsumer} from "../src/ProcessStateConsumer.sol";

contract ProcessStateConsumerTest is Test {
    ProcessStateConsumer consumer;
    address oracle = address(0xA11CE);
    address stranger = address(0xB0B);

    function setUp() public {
        consumer = new ProcessStateConsumer(oracle);
    }

    function test_OracleCanSetProcessState() public {
        vm.prank(oracle);
        consumer.setProcessState(true);

        assertTrue(consumer.processState());
        assertEq(consumer.lastUpdated(), block.timestamp);
    }

    function test_EmitsProcessStateUpdated() public {
        vm.expectEmit(true, true, true, true);
        emit ProcessStateConsumer.ProcessStateUpdated(true, block.timestamp);

        vm.prank(oracle);
        consumer.setProcessState(true);
    }

    function test_RevertsWhenCalledByNonOracle() public {
        vm.prank(stranger);
        vm.expectRevert("not authorized oracle");
        consumer.setProcessState(true);
    }
}
