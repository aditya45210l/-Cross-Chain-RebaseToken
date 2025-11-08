pragma solidity ^0.8.20;
// SPDX-License-Identifier: MIT

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {RebaseToken} from "src/RebaseToken.sol";
import {RebaseVault} from "src/Vault.sol";
import {IRebaseToken} from "src/interfaces/IRebaseToken.sol";
import {DeployRebaseToken} from "script/DeployRebaseToken.s.sol";

contract TestRebaseWithVault is Test {
    RebaseToken rebaseToken;
    RebaseVault vault;
    DeployRebaseToken deployRebaseToken;
    address OWNER = makeAddr("owner");
    address USER = makeAddr("user");

    function setUp() public {
        vm.deal(OWNER, 100 ether);
        vm.deal(USER, 100 ether);
        deployRebaseToken = new DeployRebaseToken();
        (rebaseToken, vault) = deployRebaseToken.deployRebaseWithVault(OWNER);
        console.log("rebaseToken %s", address(rebaseToken));
    }

    function setRewardValue(uint256 _amount) public {
        payable(address(vault)).call{value: _amount}("");
    }

    function test_deposite(uint256 _amount) public {
        // uint256 _amount = 1e18;
        _amount = bound(_amount, 5e10, type(uint96).max);
        vm.deal(USER, _amount);
        vm.prank(USER);
        vault.deposite{value: _amount}();
        uint256 balance = rebaseToken.balanceOf(USER);
        console.log("startingBalance: %s", balance);
        console.log("amountBalance: %s", _amount);
        assertApproxEqAbs(balance, _amount, 5e10);

        vm.warp(block.timestamp + 1 hours);
        uint256 middleBalance = rebaseToken.balanceOf(USER);
        console.log("balance : %s", balance);
        console.log("balance after 1 hours: %s", middleBalance);
        assert(middleBalance > balance);

        vm.warp(block.timestamp + 1 hours);
        uint256 lastBalance = rebaseToken.balanceOf(USER);
        assertGt(lastBalance, middleBalance);
        console.log("middle balance: %s", middleBalance);
        console.log("lastBalance: %s ", lastBalance);
        console.log("diffrense betweet balance & mid: %s", middleBalance - balance);
        console.log("diffrense between mid & last: %s", lastBalance - middleBalance);

        assertApproxEqAbs(middleBalance - balance, lastBalance - middleBalance, 1);
    }

    function test_redeem(uint256 _amount, uint256 _intervalTimeStamp) public {
        _intervalTimeStamp = bound(_intervalTimeStamp, 5e10, type(uint96).max);
        _amount = bound(_amount, 5e10, type(uint96).max);
        vm.deal(USER, _amount);
        vm.prank(USER);
        vault.deposite{value: _amount}();
        uint256 startingBalance = rebaseToken.balanceOf(USER);

        vm.warp(_intervalTimeStamp);
        uint256 lastBalance = rebaseToken.balanceOf(USER);
        // adding reward to our valut.sol!
        uint256 rewardAmount = lastBalance - startingBalance;
        console.log("start balance: %s", startingBalance);
        console.log("last balance: %s", lastBalance);
        console.log("rewardBalance balance: %s", rewardAmount);
        vm.deal(OWNER, rewardAmount);
        vm.prank(OWNER);
        setRewardValue(rewardAmount);
        vm.prank(USER);
        vault.redeem(lastBalance);

        uint256 userBalance = address(USER).balance;
        console.log("user balance : %s ", userBalance);
        assertEq(lastBalance, userBalance);
        assertGt(userBalance, startingBalance);
    }

    function test_PrincipalBalance() public {
        vm.prank(USER);
        vault.deposite{value: 1 ether}();
        uint256 balance = rebaseToken.principleBalanceOf(USER);
        assertEq(balance, 1 ether);
        vm.prank(USER);
        vault.redeem(type(uint256).max);
        uint256 afterBalance = rebaseToken.principleBalanceOf(USER);
        assertEq(afterBalance, 0);
    }

    function test_getInterestRate() public {
        uint256 interestBefore = rebaseToken.getInterestRate();
        assertEq(interestBefore, 5e10);

        vm.prank(OWNER);
        rebaseToken.setInterestRate(4e10);
        uint256 interestRateAfter = rebaseToken.getInterestRate();
        assertEq(interestRateAfter, 4e10);
    }

    function test_setInterestFali() public {
        uint256 fakeInterest = 10e10;
        vm.prank(OWNER);
        vm.expectRevert();
        rebaseToken.setInterestRate(fakeInterest);
    }

    function test_checkUserInteresetRate() public {
        vm.prank(USER);
        vault.deposite{value: 10 ether}();
        uint256 interestRateBeforeIncrease = rebaseToken.getUserInterestRate(USER);
        uint256 oldInterestRate = rebaseToken.getInterestRate();

        vm.prank(OWNER);
        rebaseToken.setInterestRate(4e10);
        uint256 interestRateAfterChange = rebaseToken.getUserInterestRate(USER);
        vm.prank(USER);
        vault.deposite{value: 10 ether}();
        uint256 interestRateAfterValue = rebaseToken.getUserInterestRate(USER);
        uint256 newInterstRate = rebaseToken.getInterestRate();

        assertEq(interestRateBeforeIncrease, oldInterestRate);
        assertEq(interestRateAfterChange, interestRateBeforeIncrease);
        assertEq(interestRateAfterValue, newInterstRate);
    }

    function test_RebaseTokenfromVault() public view {
        address rebaseTokenAddress = vault.getRebaseTokenAddress();
        assertEq(address(rebaseToken), rebaseTokenAddress);
    }

    function test_transaferFunction(uint256 _amount) public {
        _amount = bound(_amount, 5e10, type(uint96).max);

        address friend = makeAddr("friend");
        vm.deal(friend, 1 ether);
        uint256 friendInterestRateBeforeTransafer = rebaseToken.getUserInterestRate(friend);
        uint256 userInterestRateBeforeTransafer = rebaseToken.getUserInterestRate(USER);
        vm.deal(USER, _amount);
        vm.prank(USER);
        vault.deposite{value: _amount}();
        uint256 userBalanceAfterMint = rebaseToken.principleBalanceOf(USER);
        console.log("user balance after mint; %s", userBalanceAfterMint);
        uint256 userInterestRateAfterDeposite = rebaseToken.getUserInterestRate(USER);
        vm.prank(USER);
        rebaseToken.transfer(friend, _amount);
        uint256 friendInterestRateAfterTransafer = rebaseToken.getUserInterestRate(friend);

        uint256 friendBalanceAfterTransfer = rebaseToken.principleBalanceOf(friend);

        assertEq(friendInterestRateBeforeTransafer, 0);
        assertEq(userInterestRateBeforeTransafer, 0);
        assertEq(userInterestRateAfterDeposite, rebaseToken.getInterestRate());
        assertEq(friendInterestRateAfterTransafer, rebaseToken.getInterestRate());
        assertEq(friendInterestRateAfterTransafer, rebaseToken.getUserInterestRate(USER));
        console.log("friend balance after transafer: %s", friendBalanceAfterTransfer);
        assertEq(friendBalanceAfterTransfer, _amount, "friend balance after transafer is not equal to ");
        assertEq(rebaseToken.getUserInterestRate(friend), rebaseToken.getUserInterestRate(USER));
    }

    function test_transaferFrom(uint256 _amount) public {
        _amount = bound(_amount, 1 ether, type(uint96).max);
        address friend = makeAddr("friend");
        vm.deal(friend, 10 ether);
        vm.deal(USER, _amount);
        uint256 baseInterestRate = rebaseToken.getInterestRate();

        uint256 intrestBeforeTransaferUser = rebaseToken.getUserInterestRate(USER);
        uint256 interestRateBeforeTransferFriend = rebaseToken.getUserInterestRate(friend);

        vm.prank(USER);
        vault.deposite{value: _amount}();

        vm.prank(USER);
        rebaseToken.approve(OWNER, _amount);

        vm.prank(OWNER);
        rebaseToken.transferFrom(USER, friend, _amount);
        uint256 interestRateAfterTransaferUser = rebaseToken.getUserInterestRate(USER);
        uint256 interestRateAfterTransaferFriend = rebaseToken.getUserInterestRate(friend);


        assertEq(interestRateBeforeTransferFriend,0);
        assertEq(intrestBeforeTransaferUser,0);
        assertEq(interestRateAfterTransaferFriend,baseInterestRate);
        assertEq(interestRateAfterTransaferUser,baseInterestRate);


        
    }
}
