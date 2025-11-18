// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {RebaseToken} from "src/RebaseToken.sol";
import {Test, console} from "forge-std/Test.sol";
import {RebaseVault} from "src/Vault.sol";
import {RebaseTokenPool} from "src/RebaseTokenPool.sol";
import {IRebaseToken} from "src/interfaces/IRebaseToken.sol";
import {TokenPool} from "ccip/contracts/src/v0.8/ccip/pools/TokenPool.sol";

import {CCIPLocalSimulatorFork, Register} from "@chainlink/local/src/ccip/CCIPLocalSimulatorFork.sol";
import {IERC20} from "ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";
import {RegistryModuleOwnerCustom} from "ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/RegistryModuleOwnerCustom.sol";
import {TokenAdminRegistry} from "ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/TokenAdminRegistry.sol";
import {RateLimiter} from "ccip/contracts/src/v0.8/ccip/libraries/RateLimiter.sol";

import {Client} from "ccip/contracts/src/v0.8/ccip/libraries/Client.sol";
import {IRouterClient} from "ccip/contracts/src/v0.8/ccip/interfaces/IRouterClient.sol";

contract CrossChainTest is Test {
    uint256 sepoliaFork;
    uint256 arbSepoliaFork;
    address owner = makeAddr("owner");

    RebaseToken sepolia_token;
    RebaseToken arb_sepolia_token;
    RebaseTokenPool sepolia_tokenPool;

    RebaseVault sepolia_vault;
    RebaseVault arb_vault;
    RebaseTokenPool arb_sepolia_token_tokenPool;

    CCIPLocalSimulatorFork ccipLocalSimulatorfork;
    Register.NetworkDetails sepoliaNetwork;
    Register.NetworkDetails arbSepoliaNetwork;

    function setUp() public {
        console.log("sepolia");
        sepoliaFork = vm.createSelectFork(vm.rpcUrl("sepolia"));
        arbSepoliaFork = vm.createFork(vm.rpcUrl("arb-sepolia"));
        ccipLocalSimulatorfork = new CCIPLocalSimulatorFork();

        vm.makePersistent(address(ccipLocalSimulatorfork));
        // @dev here we are deploying contract in sepolia;
        vm.startPrank(owner);
        sepoliaNetwork = ccipLocalSimulatorfork.getNetworkDetails(block.chainid); //here we are getting and storing ccip sepolia network details into veriable sepoliaNetwork;
        sepolia_token = new RebaseToken(); // deploying rebase token on sepolia chain;
        sepolia_vault = new RebaseVault(IRebaseToken(address(sepolia_token))); // @dev here we are deploying rebaseToken vault on seploia;

        /**
         * @dev we are configuring rebase token with filling there input fealds
         * @param rebaseToken which is token address of sepolia deployed rebase token
         * @param is a empty address array
         */
        sepolia_tokenPool = new RebaseTokenPool(
            IERC20(address(sepolia_token)),
            new address[](0),
            sepoliaNetwork.rmnProxyAddress,
            sepoliaNetwork.routerAddress
        );

        sepolia_token.grantMintAndBurnRole(address(sepolia_vault)); //we are granting role for rebase token vault so our vault can mint / burn our rebase tokens
        sepolia_token.grantMintAndBurnRole(address(sepolia_tokenPool)); // same here but this time we are grant role for token pool

        RegistryModuleOwnerCustom(sepoliaNetwork.registryModuleOwnerCustomAddress)
            .registerAdminViaOwner(address(sepolia_token));
        TokenAdminRegistry(sepoliaNetwork.tokenAdminRegistryAddress).acceptAdminRole(address(sepolia_token));

        TokenAdminRegistry(sepoliaNetwork.tokenAdminRegistryAddress)
            .setPool(address(sepolia_token), address(sepolia_tokenPool));

        vm.stopPrank();

        // @ dev here we are deploying contract in arbitrum sepolia;
        vm.selectFork(arbSepoliaFork);
        vm.startPrank(owner);
        arbSepoliaNetwork = ccipLocalSimulatorfork.getNetworkDetails(block.chainid);
        arb_sepolia_token = new RebaseToken();
        arb_vault = new RebaseVault(IRebaseToken(address(arb_sepolia_token)));
        arb_sepolia_token_tokenPool = new RebaseTokenPool(
            IERC20(address(arb_sepolia_token)),
            new address[](0),
            arbSepoliaNetwork.rmnProxyAddress,
            arbSepoliaNetwork.routerAddress
        );

        arb_sepolia_token.grantMintAndBurnRole(address(arb_vault));
        arb_sepolia_token.grantMintAndBurnRole(address(arb_sepolia_token_tokenPool));
        RegistryModuleOwnerCustom(arbSepoliaNetwork.registryModuleOwnerCustomAddress)
            .registerAdminViaOwner(address(arb_sepolia_token));
        TokenAdminRegistry(arbSepoliaNetwork.tokenAdminRegistryAddress).acceptAdminRole(address(arb_sepolia_token));
        TokenAdminRegistry(arbSepoliaNetwork.tokenAdminRegistryAddress)
            .setPool(address(arb_sepolia_token), address(arb_sepolia_token_tokenPool));

        vm.stopPrank();
        configTokenPool(
            arbSepoliaFork,
            sepoliaNetwork.chainSelector,
            address(arb_sepolia_token_tokenPool),
            address(sepolia_token),
            address(sepolia_tokenPool)
        );
        configTokenPool(
            sepoliaFork,
            arbSepoliaNetwork.chainSelector,
            address(sepolia_tokenPool),
            address(arb_sepolia_token),
            address(arb_sepolia_token_tokenPool)
        );
    }

    function configTokenPool(
        uint256 fork,
        uint64 remoteChainSelector,
        address localTokenPool,
        address remoteToken,
        address remoteTokenPool
    ) public {
        vm.selectFork(fork);
        vm.prank(owner);
        TokenPool.ChainUpdate[] memory chainUpdate = new TokenPool.ChainUpdate[](1);

        chainUpdate[0] = TokenPool.ChainUpdate({
            remoteChainSelector: remoteChainSelector,
            allowed: true,
            remotePoolAddress: abi.encode(remoteTokenPool),
            remoteTokenAddress: abi.encode(remoteToken),
            outboundRateLimiterConfig: RateLimiter.Config({isEnabled: false, capacity: 0, rate: 0}),
            inboundRateLimiterConfig: RateLimiter.Config({isEnabled: false, capacity: 0, rate: 0})
        });

        RebaseTokenPool(localTokenPool).applyChainUpdates(chainUpdate);
    }

    function bridgeToken(
        uint256 _amount,
        Register.NetworkDetails memory localNetworkDetails,
        RebaseToken localRebaseToken,
        RebaseToken remoteRebaseToken,
        uint256 localFork,
        uint256 remoteFork,
        uint64 destinationChainSelector
    ) public {
        vm.selectFork(localFork);
        vm.startPrank(owner);
        // If extraArgs is empty bytes, the default is 200k gas limit.
        //   struct EVM2AnyMessage {
        //     bytes receiver; // abi.encode(receiver address) for dest EVM chains
        //     bytes data; // Data payload
        //     EVMTokenAmount[] tokenAmounts; // Token transfers
        //     address feeToken; // Address of feeToken. address(0) means you will send msg.value.
        //     bytes extraArgs; // Populate this with _argsToBytes(EVMExtraArgsV2)
        //   }
        Client.EVM2AnyMessage memory evm2AnyMessage;

        Client.EVMTokenAmount[] memory tokenAmount = new Client.EVMTokenAmount[](1);
        tokenAmount[0] = Client.EVMTokenAmount({token: address(localRebaseToken), amount: _amount});

        evm2AnyMessage = Client.EVM2AnyMessage({
            receiver: abi.encode(owner),
            data: "",
            tokenAmounts: tokenAmount,
            feeToken: localNetworkDetails.linkAddress,
            extraArgs: ""
        });

        vm.stopPrank();
        uint256 _linkFees =
            IRouterClient(localNetworkDetails.routerAddress).getFee(destinationChainSelector, evm2AnyMessage);
        ccipLocalSimulatorfork.requestLinkFromFaucet(owner, _linkFees);
        vm.startPrank(owner);
        IERC20(localNetworkDetails.linkAddress).approve(localNetworkDetails.routerAddress, _linkFees);
        RebaseToken(localRebaseToken).approve(localNetworkDetails.routerAddress, _amount);
        uint256 balanceBeforeCC = localRebaseToken.principleBalanceOf(owner);
        console.log("balance before crosschain: %s", balanceBeforeCC);
        IRouterClient(localNetworkDetails.routerAddress).ccipSend(destinationChainSelector, evm2AnyMessage);

        uint256 balanceAfterCC = localRebaseToken.principleBalanceOf(owner);
        console.log("balance after CC : %s", balanceAfterCC);
        assertEq(balanceAfterCC, balanceBeforeCC - _amount);
        uint256 localUserInterestRate = localRebaseToken.getUserInterestRate(owner);
        vm.stopPrank();

        vm.selectFork(remoteFork);
        vm.warp(block.timestamp + 20 minutes);

        uint256 remoteBalanceBefore = remoteRebaseToken.principleBalanceOf(owner);
        console.log("remote balance before cc: %d", remoteBalanceBefore);
        console.log("remote interestRate before cc: %d", remoteRebaseToken.getUserInterestRate(owner));
        vm.selectFork(localFork);
        ccipLocalSimulatorfork.switchChainAndRouteMessage(remoteFork);

        uint256 remoteBalanceAfer = remoteRebaseToken.principleBalanceOf(owner);
        console.log("remote balance after cc : %d", remoteBalanceAfer);
        uint256 remoteUserInteres = remoteRebaseToken.getUserInterestRate(owner);
        console.log("remote interestRate after cc:", remoteUserInteres);
        assertEq(remoteBalanceAfer, remoteBalanceBefore + _amount);
        assertEq(localUserInterestRate, remoteUserInteres);
    }

    function test_bridgeAllTokens() public {
        vm.selectFork(sepoliaFork);
        vm.deal(owner, 100 ether);
        vm.prank(owner);
        sepolia_vault.deposite{value: 10 ether}();
        assertEq(sepolia_token.principleBalanceOf(owner), 10 ether);
        bridgeToken(
            10 ether,
            sepoliaNetwork,
            sepolia_token,
            arb_sepolia_token,
            sepoliaFork,
            arbSepoliaFork,
            arbSepoliaNetwork.chainSelector
        );
    }
}
