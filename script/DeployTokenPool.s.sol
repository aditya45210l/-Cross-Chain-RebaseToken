// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {RebaseToken} from "src/RebaseToken.sol";
import {RebaseTokenPool} from "src/RebaseTokenPool.sol";
import {IERC20} from "ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";
import {IRebaseToken} from "src/interfaces/IRebaseToken.sol";
import {RebaseVault} from "src/Vault.sol";
import {CCIPLocalSimulatorFork} from "@chainlink/local/src/ccip/CCIPLocalSimulatorFork.sol";
import {Register} from "@chainlink/local/src/ccip/Register.sol";
import {RegistryModuleOwnerCustom} from "ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/RegistryModuleOwnerCustom.sol";
import {IRouter} from "ccip/contracts/src/v0.8/ccip/interfaces/IRouter.sol";
import {TokenAdminRegistry} from "ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/TokenAdminRegistry.sol";

contract DeployVault is Script {
    function run(IRebaseToken rebaseToken) public returns (RebaseVault) {
        vm.startBroadcast();

        RebaseVault vault = new RebaseVault(IRebaseToken(address(rebaseToken)));
        rebaseToken.grantMintAndBurnRole(address(vault));
        vm.stopBroadcast();

        return vault;
    }
}

contract DeployTokenPool is Script {
    RebaseTokenPool tokenPool;
    CCIPLocalSimulatorFork ccipLocalSimulatorFork;

    function run() public {
        vm.startBroadcast();
        RebaseToken _token = new RebaseToken();
        ccipLocalSimulatorFork = new CCIPLocalSimulatorFork();

        Register.NetworkDetails memory networkDetails = ccipLocalSimulatorFork.getNetworkDetails(block.chainid);

        tokenPool = new RebaseTokenPool(
            IERC20(address(_token)), new address[](0), networkDetails.rmnProxyAddress, networkDetails.routerAddress
        );
        _token.grantMintAndBurnRole(address(tokenPool));
        RegistryModuleOwnerCustom(networkDetails.registryModuleOwnerCustomAddress).registerAdminViaOwner(address(_token));
        TokenAdminRegistry(networkDetails.tokenAdminRegistryAddress).acceptAdminRole(address(_token));

        TokenAdminRegistry(networkDetails.tokenAdminRegistryAddress).setPool(address(_token),address(tokenPool));
        vm.stopBroadcast();
    }
}

