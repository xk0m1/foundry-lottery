// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

import {Script} from "forge-std/Script.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "test/mocks/LinkToken.sol";
import {CreateSubscription} from "./Interactions.s.sol";


contract HelperConfig is Script {

    /* Errors */
    error HelperConfig_notSupportedChainID();

    /* Struct */
    struct NetworkConfigStruct{
        uint256 entranceFee; 
        uint256 timeInterval; 
        address vrfCoordinator; 
        bytes32 keyHash;
        uint256 subscriptionId; 
        uint32 callbackGasLimit;
        address linkToken;
        address account;
    }

    mapping (uint256 => NetworkConfigStruct) private networkConfigs;

    constructor() {
        networkConfigs[11155111] = getSepoliaConfig();
    }

    function getConfigByChainId(uint256 chainID) private returns(NetworkConfigStruct memory){
        if(networkConfigs[chainID].vrfCoordinator != address(0)){
            return networkConfigs[chainID];
        }else if (chainID == 31337){
            return getAnvilConfig();
        }else{
            revert HelperConfig_notSupportedChainID();
        }
    }

    function getActiveConfig() public returns(NetworkConfigStruct memory){
        return getConfigByChainId(block.chainid);
    }

    function getSepoliaConfig() private pure returns(NetworkConfigStruct memory){
        return NetworkConfigStruct({
            entranceFee: 0.01 ether,
            timeInterval: 30,
            vrfCoordinator: 0x9DdfaCa8183c41ad55329BdeeD9F6A8d53168B1B,
            keyHash: 0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae,
            subscriptionId: 1, // <-- Update this with your subscription ID
            callbackGasLimit: 500000,
            linkToken: 0x779877A7B0D9E8603169DdbD7836e478b4624789,
            account: address(0) // <-- Update this with your deployer address
        });
    }

    function getAnvilConfig() private returns(NetworkConfigStruct memory){
        vm.startBroadcast();
        VRFCoordinatorV2_5Mock mock = new VRFCoordinatorV2_5Mock(0.25 ether, 1e9, 4e18);

        LinkToken link = new LinkToken();
        vm.stopBroadcast();

        return NetworkConfigStruct({
            entranceFee: 0.01 ether,
            timeInterval: 30,
            vrfCoordinator: address(mock),
            keyHash: 0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae,
            subscriptionId: 0,
            callbackGasLimit: 500000,
            linkToken: address(link),
            account: 0x1804c8AB1F12E6bbf3894d4083f33e07309d1f38
        });
    }

    function setConfigForChainId(uint256 chainID, NetworkConfigStruct memory config) public {
        networkConfigs[chainID] = config;
    }

}