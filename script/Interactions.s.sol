// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

import {Script,console} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "test/mocks/LinkToken.sol";
import {DevOpsTools} from "lib/foundry-devops/src/DevOpsTools.sol";
import {Raffle} from "src/Raffle.sol";

contract CreateSubscription is Script {

    function getSubscriptionId() public returns(uint256){
        HelperConfig helperConfig = new HelperConfig();
        address vrfCoordinator = helperConfig.getActiveConfig().vrfCoordinator;
        address account = helperConfig.getActiveConfig().account;
        uint256 subID = createSubscription(vrfCoordinator,account);
        return subID;
    }       

    function createSubscription(address vrfCoordinator,address account) public returns(uint256){
        console.log("Creating subscription for chainId: ",block.chainid);
        vm.startBroadcast(account);
        uint256 subID= VRFCoordinatorV2_5Mock(vrfCoordinator).createSubscription();
        vm.stopBroadcast();
        console.log("Created Subscription ID: ",subID);
        return subID;
    }

    function run() external{
        getSubscriptionId();
    }
}

contract FundSubscription is Script {

    function fundSubscription(uint256 subId, address vrfCoordinator, address linkToken,address account) public {

        console.log("Funding for subscription ID: ",subId);
        if(block.chainid == 31337){
            vm.startBroadcast();
            VRFCoordinatorV2_5Mock(vrfCoordinator).fundSubscription(subId, 3 ether);
            vm.stopBroadcast();
        }else{
            vm.startBroadcast(account);
            LinkToken(linkToken).transferAndCall(vrfCoordinator,3 ether,abi.encode(subId));
            vm.stopBroadcast();
        }
        console.log("Funded subscription successfully!");
    }

    function run() external{
        HelperConfig helperConfig = new HelperConfig();
        HelperConfig.NetworkConfigStruct memory config = helperConfig.getActiveConfig();
        fundSubscription(config.subscriptionId, config.vrfCoordinator, config.linkToken,config.account);
    }
}

contract AddConsumer is Script {

    function addConsumer(address contractAddress,address vrfCoordinator,uint256 subId,address account) public {
        vm.startBroadcast(account);
        VRFCoordinatorV2_5Mock(vrfCoordinator).addConsumer(subId,contractAddress);
        vm.stopBroadcast();
        console.log("Added consumer contract: ",contractAddress);        
    }

    function run() external{
        address contractAddress = DevOpsTools.get_most_recent_deployment("Raffle", block.chainid);
        HelperConfig helperConfig = new HelperConfig();
        HelperConfig.NetworkConfigStruct memory config = helperConfig.getActiveConfig();
        addConsumer(contractAddress, config.vrfCoordinator, config.subscriptionId,config.account);
    }
}