// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Script, console} from "forge-std/Script.sol";
import {LidoStaking}     from "../src/LidoStaking.sol";
import {StETH}           from "../src/StETH.sol";
import {WithdrawalQueue} from "../src/WithdrawalQueue.sol";

contract DeployLido is Script {

    function run() external returns (LidoStaking, StETH, WithdrawalQueue) {

        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address deployer    = vm.addr(deployerKey);
        address oracle      = vm.envOr("ORACLE_ADDRESS", deployer); // default deployer hi oracle

        console.log("Deployer:", deployer);
        console.log("Oracle:  ", oracle);
        console.log("Balance: ", deployer.balance);

        vm.startBroadcast(deployerKey);

        // ── LidoStaking deploy (StETH + WithdrawalQueue andar se deploy hote hain) ──
        LidoStaking lido = new LidoStaking(oracle);

        StETH           stETH = lido.stETH();
        WithdrawalQueue queue = lido.withdrawalQueue();

        console.log("LidoStaking     :", address(lido));
        console.log("StETH           :", address(stETH));
        console.log("WithdrawalQueue :", address(queue));
        console.log("Validator count :", lido.getValidatorCount());
        console.log("Buffered ETH    :", lido.getBufferedETH());

        vm.stopBroadcast();

        return (lido, stETH, queue);
    }
}
