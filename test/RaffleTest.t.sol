// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

import {Test} from "forge-std/Test.sol";
import {Raffle} from "src/Raffle.sol";
import {Vm} from "forge-std/Vm.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {DeployRaffle} from "script/DeployRaffle.s.sol";
import {console} from "forge-std/console.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";

contract RaffleTest is Test {

    Raffle public raffle;
    HelperConfig public helperConfig;

    uint256 entranceFee; 
    uint256 timeInterval; 
    address vrfCoordinator; 
    bytes32 keyHash;
    uint256 subscriptionId; 
    uint32 callbackGasLimit;

    address private PLAYER = makeAddr("tester");

    event RaffleEnter(address indexed player, uint256 amount);
    event WinnerSelected(address indexed winner);

    function setUp() external {

        DeployRaffle deployer = new DeployRaffle();
        (raffle,helperConfig) = deployer.run();

        HelperConfig.NetworkConfigStruct memory config = helperConfig.getActiveConfig();
        entranceFee = config.entranceFee;
        timeInterval = config.timeInterval;
        vrfCoordinator = config.vrfCoordinator;
        keyHash = config.keyHash;
        subscriptionId = config.subscriptionId;
        callbackGasLimit = config.callbackGasLimit;
        vm.deal(PLAYER,10 ether);
    }

    function testRaffleStateIsOpen() public view{
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testNotEnoughtoEnterRaffleError() public {
        vm.prank(PLAYER);
        vm.expectRevert(Raffle.Raffle_NotEnoughtoEnterRaffle.selector);
        raffle.enterRaffle{value: 0}();
    }

    function testPlayersArrayUpdate() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        address playerAddress = raffle.getPlayer(0);
        assertEq(PLAYER,playerAddress);
    }

    function testRaffleEnterEvent() public {
        vm.prank(PLAYER);
        vm.expectEmit(true,false,false,true,address(raffle));
        emit RaffleEnter(PLAYER,entranceFee);
        raffle.enterRaffle{value:entranceFee}();
    }

    function testEnterRaffleWhenCalculating() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + timeInterval + 1);
        raffle.performUpKeep("");

        vm.expectRevert(Raffle.Raffle_RaffleNotOpen.selector);
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

    }

    function testEnoughTimeHasPassedForUpKeep() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp+1);
        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(!upkeepNeeded);
    }


    function testUpkeepForBalance() public {
        vm.warp(block.timestamp + timeInterval + 1);
        vm.roll(block.number + 1);
        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(!upkeepNeeded);
    }

    function testRaffleUpkeepNotNeededError() public {
        vm.warp(block.timestamp + timeInterval + 1);
        vm.roll(block.number + 1);

        vm.expectRevert(abi.encodeWithSelector(Raffle.Raffle_UpkeepNotNeeded.selector,0,0,0));        
        raffle.performUpKeep("");
    }

    function testStateWhenPerformUpkeep() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + timeInterval + 1);
        raffle.performUpKeep("");

        assert(raffle.getRaffleState() == Raffle.RaffleState.CALCULATING);
    }

    modifier prepareRaffle(){
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + timeInterval + 1);
        vm.roll(block.number +1);
        _;
    }

    function testPerformUpkeepForEvents() public prepareRaffle {
        vm.recordLogs();
        raffle.performUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();

        bytes32 requestId = entries[0].topics[1];
        assert(uint256(requestId) > 0);
    }

    modifier skipFork(){
        if(block.chainid != 31337){
            return;
        }
        _;
    }

    function testFufillRandomWordsCanBeCalledOnlyAfterPerformUpkeep(uint256 randomRequestID) public prepareRaffle skipFork {
        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(randomRequestID,address(raffle));
    }

    function testfulfillRandomWordsProper() public prepareRaffle skipFork{
        for(uint256 i = 1;i<4;i++){
            address x = address(uint160(i));
            hoax(x,1 ether);
            raffle.enterRaffle{value: entranceFee}();
        }

        vm.recordLogs();
        raffle.performUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();

        bytes32 requestId = entries[1].topics[1];

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(uint256(requestId),address(raffle));

        address recentWinner = raffle.getRecentWinner();
        uint256 endingContractBalance = address(raffle).balance;
        uint256 raffleState = uint256(raffle.getRaffleState());

        assert(endingContractBalance == 0);
        assert(raffleState == uint256(Raffle.RaffleState.OPEN));
        assert(recentWinner != PLAYER);
    }

}