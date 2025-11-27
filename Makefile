-include .env

build:
	forge build

clean: 
	forge clean

testt:
	forge test 

sepolia-deploy:
	@forge script script/DeployRaffle.s.sol --rpc-url $(SEPOLIA_RPC_URL) --private-key $(PRIVATE_KEY) --broadcast --verify --etherscan-api-key $(ETHERSCAN_API_KEY) -vvvv