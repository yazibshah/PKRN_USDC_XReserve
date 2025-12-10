// SPDX-License-Identifier: MIT
pragma solidity 0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {USDP} from "./USDP.sol";

contract USDPMinter is ReentrancyGuard {
    using SafeERC20 for IERC20;

    IERC20 public immutable usdc;
    USDP public immutable usdp;
    address public immutable vault;

    event Minted(address indexed user, uint256 usdcAmount, uint256 usdpAmount);
    event Redeemed(address indexed user, uint256 usdpAmount, uint256 usdcAmount);

    constructor(IERC20 _usdc, USDP _usdp, address _vault) {
        usdc = _usdc;
        usdp = _usdp;
        vault = _vault;
    }

    function mint(uint256 usdcAmount) external nonReentrant {
        require(usdcAmount > 0, "Amount zero");
        usdc.safeTransferFrom(msg.sender, vault, usdcAmount);
        usdp.mint(msg.sender, usdcAmount);
        emit Minted(msg.sender, usdcAmount, usdcAmount);
    }

    function redeem(uint256 usdpAmount) external nonReentrant {
        require(usdpAmount > 0, "Amount zero");
        bool successTransfer = usdp.transferFrom(msg.sender, address(this), usdpAmount);
        if(!successTransfer){
            revert("Transfer failed");
        }
        
        (bool successWithdraw, bytes memory data) = vault.call(abi.encodeWithSignature("withdraw(address,uint256)", msg.sender, usdpAmount));
        require(successWithdraw, "Withdraw failed");
        emit Redeemed(msg.sender, usdpAmount, usdpAmount);
    }
}