// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IRebaseToken} from "./interfaces/IRebaseToken.sol";

contract RebaseVault {
    IRebaseToken private immutable i_RebaseToken;
    error RebaseVault__FailedToRedeem();

    constructor(IRebaseToken _rebaseToken) {
        i_RebaseToken = _rebaseToken;
    }

    event RebaseVault__Deposite(address indexed _user, uint256 _amount);

    function getRebaseTokenAddress() external view returns (address) {
        return address(i_RebaseToken);
    }

    function deposite() external payable {
        i_RebaseToken.mint(msg.sender, msg.value,i_RebaseToken.getInterestRate());
        emit RebaseVault__Deposite(msg.sender, msg.value);
    }

    function redeem(uint256 _amount) external payable returns (bool) {
        if (_amount == type(uint256).max) {
            _amount = i_RebaseToken.balanceOf(msg.sender);
        }
        i_RebaseToken.burn(msg.sender, _amount);
        (bool success,) = payable(msg.sender).call{value: _amount}("");

        if (!success) {
            revert RebaseVault__FailedToRedeem();
        }
        return success;
    }

    receive() external payable {}
}
