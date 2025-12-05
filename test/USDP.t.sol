// SPDX-License-Identifier: MIT
pragma solidity 0.8.25;

import {Test, console} from "forge-std/Test.sol";
import {MockUSDC} from "./Mocks/MockUSDC.sol";
import {USDP} from "../src/USDP.sol";
import {Vault} from "../src/Vault.sol";
import {USDPMinter} from "../src/USDCMinter.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract USDPTest is Test {
    MockUSDC public usdc;
    USDP public usdp;
    Vault public vault;
    USDPMinter public minter;

    address public user1 = address(0x1);
    address public user2 = address(0x2);


    uint256 constant USDC_UNIT = 1e6; // USDC has 6 decimals

    function setUp() public {
        // 1. Deploy MockUSDC
        usdc = new MockUSDC();

        // 2. Deploy USDP
        usdp = new USDP("USD PAK", "USDP");

        // 3. Deploy Vault
        vault = new Vault(IERC20(address(usdc)));

        // 4. Deploy USDPMinter
        minter = new USDPMinter(IERC20(address(usdc)), usdp, address(vault));

        // 5. Setup Permissions
        
        // Grant MINTER_ROLE and BURNER_ROLE to USDPMinter in USDP contract
        usdp.grantRole(usdp.MINTER_ROLE(), address(minter));
        usdp.grantRole(usdp.BURNER_ROLE(), address(minter));

        // Transfer ownership of Vault to USDPMinter
        vault.transferOwnership(address(minter));

        // Fund users
        usdc.mint(user1, 1000 * USDC_UNIT);
        usdc.mint(user2, 1000 * USDC_UNIT);
    }

    function test_PublicMinting() public {
        vm.startPrank(user1);
        
        uint256 mintAmount = 100 * USDC_UNIT;
        usdc.approve(address(minter), mintAmount);
        
        minter.mint(mintAmount);

        assertEq(usdp.balanceOf(user1), mintAmount, "USDP balance incorrect");
        assertEq(usdc.balanceOf(address(vault)), mintAmount, "Vault USDC balance incorrect");
        assertEq(usdc.balanceOf(user1), 900 * USDC_UNIT, "User USDC balance incorrect");
        
        vm.stopPrank();
    }

    function test_Redemption() public {
        // First mint
        vm.startPrank(user1);
        uint256 amount = 100 * USDC_UNIT;
        usdc.approve(address(minter), amount);
        minter.mint(amount);

        // Approve USDP for transfer to Minter (since redeem calls transferFrom)
        usdp.approve(address(minter), amount);

        // Redeem
        minter.redeem(amount);

        assertEq(usdp.balanceOf(user1), 0, "USDP not burned");
        assertEq(usdc.balanceOf(address(vault)), 0, "Vault not drained");
        assertEq(usdc.balanceOf(user1), 1000 * USDC_UNIT, "User USDC not returned");

        vm.stopPrank();
    }

    function test_VaultSecurity() public {
        // Try to withdraw from vault as non-owner
        vm.startPrank(user1);
        // Expect revert with OwnableUnauthorizedAccount(address account)
        // We can use expectRevert() generic if we don't want to construct the exact error, 
        // but exact is better.
        // Ownable 5.0 error: error OwnableUnauthorizedAccount(address account);
        // Selector: 0x118cdaa7
        
        bytes memory expectedError = abi.encodeWithSelector(
            bytes4(keccak256("OwnableUnauthorizedAccount(address)")),
            user1
        );
        vm.expectRevert(expectedError);
        
        vault.withdraw(user1, 100);
        vm.stopPrank();
    }

    function test_DirectMintingUnauthorized() public {
        // Try to mint USDP directly
        vm.startPrank(user1);
        
        // AccessControlUnauthorizedAccount(address account, bytes32 neededRole)
        // Selector: 0x48f5c3ed
        bytes32 minterRole = usdp.MINTER_ROLE();
        bytes memory expectedError = abi.encodeWithSelector(
            bytes4(keccak256("AccessControlUnauthorizedAccount(address,bytes32)")),
            user1,
            minterRole
        );
        vm.expectRevert(expectedError);

        usdp.mint(user1, 100);
        vm.stopPrank();

        assertFalse(usdp.hasRole(minterRole, user1));
    }

    function test_RevertIfTransferFails() public {
        // This is hard to test with standard ERC20 unless we mock failure.
        // But we can test that redeem fails if user doesn't approve USDP.
        
        vm.startPrank(user1);
        uint256 amount = 100 * USDC_UNIT;
        usdc.approve(address(minter), amount);
        minter.mint(amount);

        // Don't approve USDP
        vm.expectRevert(); // Should revert ERC20InsufficientAllowance or similar
        minter.redeem(amount);
        vm.stopPrank();
    }
}