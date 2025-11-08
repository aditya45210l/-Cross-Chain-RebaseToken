// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {RebaseToken} from "src/RebaseToken.sol";
import {RebaseVault} from "src/Vault.sol";
import {IRebaseToken} from "src/interfaces/IRebaseToken.sol";

contract DeployRebaseToken is Script {
    function run(address _caller) external returns (RebaseToken) {
        return deployRebaseToken(_caller);
    }

    function deployRebaseWithVault(
        address _signer
    ) public returns (RebaseToken, RebaseVault) {
        RebaseVault rebaseVault;
        RebaseToken rebaseToken = deployRebaseToken(_signer);
        vm.startBroadcast(_signer);
        rebaseVault = new RebaseVault(IRebaseToken(address(rebaseToken)));
        rebaseToken.grantMintAndBurnRole(address(rebaseVault));
        vm.stopBroadcast();
        return (RebaseToken(rebaseToken), rebaseVault);
    }

    function deployRebaseToken(address _signer) public returns (RebaseToken) {
        RebaseToken rebaseToken;

        vm.startBroadcast(_signer);
        rebaseToken = new RebaseToken();
        vm.stopBroadcast();

        return rebaseToken;
    }
}
