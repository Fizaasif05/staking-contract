// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import "./StETH.sol";

contract WithdrawalQueue {

    StETH   public stETH;
    address public lidoStaking;

    uint256 public lastRequestId;
    uint256 public lastFinalizedId;

    struct WithdrawalRequest {
        address owner;
        uint256 ethAmount;
        bool    claimed;
        uint256 timestamp;
    }

    mapping(uint256 => WithdrawalRequest) public requests;

    event WithdrawalRequested(uint256 indexed requestId, address indexed user, uint256 ethAmount);
    event WithdrawalFinalized(uint256 indexed lastRequestId, uint256 ethProvided);
    event WithdrawalClaimed(uint256 indexed requestId, address indexed user, uint256 ethAmount);

    modifier onlyLido() {
        require(msg.sender == lidoStaking, "Sirf LidoStaking");
        _;
    }

    constructor(address _lidoStaking, address _stETH) {
        lidoStaking = _lidoStaking;
        stETH       = StETH(_stETH);
    }

    // ── LidoStaking ne burn kar diya — bas queue mein add karo ──
    function addRequest(address user, uint256 ethAmount) external onlyLido returns (uint256 requestId) {
        lastRequestId++;
        requestId = lastRequestId;

        requests[requestId] = WithdrawalRequest({
            owner    : user,
            ethAmount: ethAmount,
            claimed  : false,
            timestamp: block.timestamp
        });

        emit WithdrawalRequested(requestId, user, ethAmount);
    }

    function finalize(uint256 upToRequestId) external payable onlyLido {
        require(upToRequestId <= lastRequestId,  "Invalid requestId");
        require(upToRequestId > lastFinalizedId, "Pehle se finalized");
        lastFinalizedId = upToRequestId;
        emit WithdrawalFinalized(upToRequestId, msg.value);
    }

    function claim(uint256 requestId) external {
        WithdrawalRequest storage req = requests[requestId];
        require(req.owner == msg.sender,      "Tumhara request nahi");
        require(!req.claimed,                 "Pehle se claim ho gaya");
        require(requestId <= lastFinalizedId, "Abhi finalized nahi");

        req.claimed = true;

        (bool success, ) = msg.sender.call{value: req.ethAmount}("");
        require(success, "ETH transfer fail");

        emit WithdrawalClaimed(requestId, msg.sender, req.ethAmount);
    }

    function getRequest(uint256 requestId) external view returns (
        address owner,
        uint256 ethAmount,
        bool    claimed,
        bool    finalized,
        uint256 timestamp
    ) {
        WithdrawalRequest memory req = requests[requestId];
        return (req.owner, req.ethAmount, req.claimed, requestId <= lastFinalizedId, req.timestamp);
    }

    function pendingRequests() external view returns (uint256) {
        return lastRequestId - lastFinalizedId;
    }

    receive() external payable {}
}
