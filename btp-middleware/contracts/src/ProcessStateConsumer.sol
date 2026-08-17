// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract ProcessStateConsumer {
    address public immutable oracle;
    bool public processState;
    uint256 public lastUpdated;

    event ProcessStateUpdated(bool processState, uint256 timestamp);

    constructor(address _oracle) {
        oracle = _oracle;
    }

    function setProcessState(bool _state) external {
        require(msg.sender == oracle, "not authorized oracle");
        processState = _state;
        lastUpdated = block.timestamp;
        emit ProcessStateUpdated(_state, block.timestamp);
    }
}
