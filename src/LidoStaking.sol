// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import "./StETH.sol";
import "./WithdrawalQueue.sol";

contract LidoStaking {

    StETH           public stETH;
    WithdrawalQueue public withdrawalQueue;

    address public owner;
    address public oracle;

    uint256 public bufferedETH;
    uint256 public validatorCount;

    struct Validator {
        bytes   pubkey;
        bool    active;
        uint256 activatedAt;
        uint256 ethStaked;
    }

    Validator[] public validators;

    uint256 public constant PROTOCOL_FEE_BP  = 1000;
    uint256 public constant BASIS_POINTS      = 10000;
    uint256 public constant VALIDATOR_STAKE   = 32 ether;

    event Submitted(address indexed user, uint256 ethAmount, uint256 stETHAmount);
    event ValidatorActivated(uint256 indexed validatorId, uint256 ethStaked);
    event RewardsReceived(uint256 totalReward, uint256 userReward, uint256 feeReward);
    event ETHBuffered(uint256 amount, uint256 totalBuffered);
    event OracleUpdated(address newOracle);

    modifier onlyOwner()  { require(msg.sender == owner,  "Sirf owner");  _; }
    modifier onlyOracle() { require(msg.sender == oracle, "Sirf oracle"); _; }

    constructor(address _oracle) {
        owner  = msg.sender;
        oracle = _oracle;
        stETH           = new StETH(address(this));
        withdrawalQueue = new WithdrawalQueue(address(this), address(stETH));
    }

    function submit() external payable returns (uint256 stETHMinted) {
        require(msg.value > 0, "Zero ETH nahi chalega");
        stETHMinted = stETH.mint(msg.sender, msg.value);
        bufferedETH += msg.value;
        emit Submitted(msg.sender, msg.value, stETHMinted);
        emit ETHBuffered(msg.value, bufferedETH);
        _maybeActivateValidator();
    }

    function _maybeActivateValidator() internal {
        while (bufferedETH >= VALIDATOR_STAKE) {
            bufferedETH -= VALIDATOR_STAKE;
            validatorCount++;
            bytes memory simulatedPubkey = abi.encodePacked("validator_", validatorCount);
            validators.push(Validator({
                pubkey     : simulatedPubkey,
                active     : true,
                activatedAt: block.timestamp,
                ethStaked  : VALIDATOR_STAKE
            }));
            emit ValidatorActivated(validators.length - 1, VALIDATOR_STAKE);
        }
    }

    function reportRewards(uint256 rewardAmount) external onlyOracle {
        require(rewardAmount > 0, "Zero reward");
        require(address(this).balance >= rewardAmount, "Contract balance kam hai");
        uint256 fee        = (rewardAmount * PROTOCOL_FEE_BP) / BASIS_POINTS;
        uint256 userReward = rewardAmount - fee;
        stETH.addRewards(userReward);
        (bool success, ) = owner.call{value: fee}("");
        require(success, "Fee transfer fail");
        emit RewardsReceived(rewardAmount, userReward, fee);
    }

    // ── BUG FIX: transferFrom hata ke seedha burn ──
    function requestWithdrawal(uint256 stETHAmount) external returns (uint256 requestId) {
        require(stETHAmount > 0, "Zero nahi chalega");
        require(stETH.balanceOf(msg.sender) >= stETHAmount, "stETH kam hai");

        // ETH value pehle lock karo
        uint256 ethValue = stETH.getETHByShares(
            stETH.getSharesByETH(stETHAmount)
        );

        // seedha burn — approve ki zaroorat nahi ab
        stETH.burn(msg.sender, stETHAmount);

        // queue mein daalo
        requestId = withdrawalQueue.addRequest(msg.sender, ethValue);
    }

    function finalizeWithdrawals(uint256 upToRequestId) external payable onlyOwner {
        withdrawalQueue.finalize{value: msg.value}(upToRequestId);
    }

    function getTotalStaked()    external view returns (uint256) { return stETH.totalPooledETH(); }
    function getValidatorCount() external view returns (uint256) { return validatorCount; }
    function getBufferedETH()    external view returns (uint256) { return bufferedETH; }
    function getAPR()            external pure returns (uint256) { return 390; }

    function setOracle(address _oracle) external onlyOwner {
        oracle = _oracle;
        emit OracleUpdated(_oracle);
    }

    receive() external payable {}
}
