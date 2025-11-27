// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

import {VRFConsumerBaseV2Plus} from "@chainlink/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";

/**
 * @title Raffle Contract
 * @author R.Srikesh (k0m1)
 * @notice This is a contract for a simple raffle system.
 */
contract Raffle is VRFConsumerBaseV2Plus{

    /* Errors */
    error Raffle_NotEnoughtoEnterRaffle();
    error Raffle_TransferFailed();
    error Raffle_RaffleNotOpen();
    error Raffle_UpkeepNotNeeded(uint256 currentState, uint256 raffleBalance, uint256 noOfRafflePlayers);
    
    /* Enum */
    enum RaffleState{
        OPEN,
        CALCULATING
    }

    /* Constants */
    uint16 private constant REQUEST_CONFIRMATIONS = 3;
    uint32 private constant NUM_WORDS = 1;

    /* Immutable */
    uint256 private immutable i_entranceFee;
    uint256 private immutable i_timeInterval;
    bytes32 private immutable i_keyHash;
    uint256 private immutable i_subscriptionId;
    uint32 private immutable i_callbackGasLimit;

    /* Storage */
    uint256 private s_lastTimeStamp;
    address payable[] private s_players;
    address payable private s_recentWinner;
    RaffleState private s_raffleState;

    /* Events */
    event RaffleEnter(address indexed player, uint256 amount);
    event WinnerSelected(address indexed winner);
    event RequestRaffleWinner(uint256 indexed requestId);
    // event DebugEvent(uint256 indexed randomWord, uint256 indexed indexOfWinner, uint256 indexed playersLength);

    constructor(uint256 entranceFee,uint256 timeInterval, address vrfCoordinator,bytes32 keyHash,
                    uint256 subscriptionId, uint32 callbackGasLimit) VRFConsumerBaseV2Plus(vrfCoordinator) {
        i_entranceFee = entranceFee;
        i_timeInterval = timeInterval;
        i_keyHash = keyHash;
        i_subscriptionId = subscriptionId;
        i_callbackGasLimit = callbackGasLimit;

        s_lastTimeStamp = block.timestamp;
        s_raffleState = RaffleState.OPEN;
    }

    function enterRaffle() external payable {

        if(msg.value < i_entranceFee){
            revert Raffle_NotEnoughtoEnterRaffle();
        }

        if(s_raffleState != RaffleState.OPEN){
            revert Raffle_RaffleNotOpen();
        }

        s_players.push(payable(msg.sender));

        emit RaffleEnter(msg.sender, msg.value);

    }

    function checkUpkeep(bytes memory /*checkData */) public view returns(bool,bytes memory){
        bool timePassed = ((block.timestamp - s_lastTimeStamp) > i_timeInterval);
        bool isOpen = s_raffleState == RaffleState.OPEN;
        bool hasBalance = address(this).balance > 0;
        bool hasPlayers = s_players.length > 0;
        bool upkeepNeeded = timePassed && isOpen && hasBalance && hasPlayers;
        return (upkeepNeeded,"");
    } 

    function performUpKeep(bytes calldata /* performData */) external {

        (bool upkeepNeeded,) = checkUpkeep("");
        if(!upkeepNeeded){
            revert Raffle_UpkeepNotNeeded(uint256(s_raffleState),address(this).balance,s_players.length);
        }

        s_raffleState = RaffleState.CALCULATING;
        VRFV2PlusClient.RandomWordsRequest memory request = VRFV2PlusClient.RandomWordsRequest({
                keyHash: i_keyHash,
                subId: i_subscriptionId,
                requestConfirmations: REQUEST_CONFIRMATIONS,
                callbackGasLimit: i_callbackGasLimit,
                numWords: NUM_WORDS,
                extraArgs: VRFV2PlusClient._argsToBytes(VRFV2PlusClient.ExtraArgsV1({nativePayment: false}))
            });

        uint256 requestId = s_vrfCoordinator.requestRandomWords(request);
        emit RequestRaffleWinner(requestId);
    }

    function fulfillRandomWords(uint256 /*requestId*/, uint256[] calldata randomWords) internal override{

        uint256 indexOfWinner = randomWords[0] % s_players.length;
        address payable recentWinner = s_players[indexOfWinner];
        s_recentWinner = recentWinner;

        // emit DebugEvent(randomWords[0], indexOfWinner, s_players.length);

        s_raffleState = RaffleState.OPEN;
        s_players = new address payable[](0);
        s_lastTimeStamp = block.timestamp;
        emit WinnerSelected(s_recentWinner);

        (bool success, ) = s_recentWinner.call{value: address(this).balance}("");
        if(!success){
            revert Raffle_TransferFailed();
        }

    }

    function getEntranceFee() external view returns(uint256){
        return i_entranceFee;
    }

    function getRaffleState() public view returns (RaffleState){
        return s_raffleState;
    }

    function getPlayer(uint256 index) public view returns(address){
        return s_players[index];
    }

    function getRecentWinner() public view returns(address){
        return s_recentWinner;
    }
}