// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";

// This is considered an Exogenous, Decentralized, Anchored (pegged), Crypto Collateralized low
// volatility coin

// Layout of Contract:
// version
// imports
// interfaces, libraries, contracts
// errors
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// view & pure functions
contract RebaseToken is ERC20, Ownable, AccessControl {
    error RebaseToken__MintToZeroAddress();
    error RebaseToken__InterestRateCanOnlyDecrease();
    error RebaseToken__ZeroAmount();
    error RebaseToken__NotEnoughBalance();

    uint256 s_InterestRate = 5e10;
uint256 constant INTEREST_RATE_DENOMINATOR = 1e18;  
    bytes32 constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE");
    mapping(address => uint256) s_userInterestRate;
    mapping(address => uint256) s_userLastAccured;

    constructor() ERC20("RebaseToken", "RBT") Ownable(msg.sender) {}

    event AccumulatedInterestClaimed(address indexed user, uint256 interestAmount);

    function grantMintAndBurnRole(address _user) public onlyOwner { 
        if (_user == address(0)) revert RebaseToken__MintToZeroAddress();
        _grantRole(MINT_AND_BURN_ROLE, _user);
    }

    /**
     * @dev this function help the contract owner to chege the interest rate of the whole contract!
     * @param _newRate is a functian parameter to update the InterestRate
     */
    function setInterestRate(uint256 _newRate) external onlyOwner {
        if (_newRate >= s_InterestRate) {
            revert RebaseToken__InterestRateCanOnlyDecrease();
        }
        s_InterestRate = _newRate;
    }

    /**
     * @dev balanceOf functing is the core function and the main function which calculate the interest rate of the user deposite to the valt;
     * @param _account is a type address which we want to check balance include interest rate;
     * @dev this balanceOf function calling _calculateUserAccumulatedInterestSincLastUpdate() which is taking _account type address it is a view function which give us a accumulated reward as a return;
     * @dev after that we are calling super.balanceOf function to get the current token balance of the user without including interest rate and then we are just mupltiplying them and devide with 1e18 for decimal persesion and that it now we get the balance of the user include interest!
     */
    function balanceOf(address _account) public view override returns (uint256) {
        return (super.balanceOf(_account) * _calculateUserAccumulatedIntrestSincLastUpdate(_account))
            / INTEREST_RATE_DENOMINATOR;
    }

    function _calculateUserAccumulatedIntrestSincLastUpdate(address _user) internal view returns (uint256) {
        uint256 timeDiff = block.timestamp - s_userLastAccured[_user];
        uint256 interest = s_userInterestRate[_user];
        return (interest * timeDiff) + INTEREST_RATE_DENOMINATOR;
    }

    function _mintAccuredIntrest(address _user) internal {
        uint256 _prvsBalance = super.balanceOf(_user);
        uint256 _currentBalanceWithInterest = balanceOf(_user);
        uint256 _pendingInterest = _currentBalanceWithInterest - _prvsBalance;
        // if (_pendingInterest == 0) return;
        _mint(_user, _pendingInterest);
        s_userLastAccured[_user] = block.timestamp;
        emit AccumulatedInterestClaimed(_user, _pendingInterest);
    }

    function mint(address _to, uint256 _amount, uint256 _interest) external onlyRole(MINT_AND_BURN_ROLE) {
        if (_to == address(0)) revert RebaseToken__MintToZeroAddress();
        _mintAccuredIntrest(_to);
        s_userInterestRate[_to] = _interest;
        _mint(_to, _amount);

        if (s_userLastAccured[msg.sender] == 0) {
            s_userLastAccured[msg.sender] = block.timestamp;
        }
    }

    function burn(address _from, uint256 _amount) public onlyRole(MINT_AND_BURN_ROLE) {
        if (_amount < 0) revert RebaseToken__ZeroAmount();
        if (_amount > balanceOf(_from)) {
            revert RebaseToken__NotEnoughBalance();
        }

        if (_amount == type(uint256).max) {
            _amount = balanceOf(_from);
        }
        _mintAccuredIntrest(_from);
        _burn(_from, _amount);
    }

    // Transafer
    function transfer(address _to, uint256 _amount) public override returns (bool) {
        _mintAccuredIntrest(msg.sender);
        _mintAccuredIntrest(_to);
        if (_amount == type(uint256).max) {
            _amount = balanceOf(msg.sender);
        }
        if (s_userInterestRate[_to] == 0) {
            s_userInterestRate[_to] = s_InterestRate;
        }

        return super.transfer(_to, _amount);
    }

    function transferFrom(address _from, address _to, uint256 _amount) public override returns (bool) {
        _mintAccuredIntrest(_from);
        _mintAccuredIntrest(_to);
        if (_amount == type(uint256).max) {
            _amount = balanceOf(_from);
        }
        if (s_userInterestRate[_to] <= 0) {
            s_userInterestRate[_to] = s_InterestRate;
        }
        return super.transferFrom(_from, _to, _amount);
    }

    // Getter functions
    function getUserInterestRate(address _user) external view returns (uint256) {
        return s_userInterestRate[_user];
    }

    function getInterestRate() external view returns (uint256) {
        return s_InterestRate;
    }

    function principleBalanceOf(address _recipent) public view returns (uint256) {
        return super.balanceOf(_recipent);
    }
}
