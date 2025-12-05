// SPDX-License-Identifier: MIT
pragma solidity 0.8.25;

import "forge-std/Script.sol";
import "../test/Mocks/MockUSDC.sol";
import "../src/USDP.sol";
import "../src/Vault.sol";
import "../src/USDCMinter.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract DeployScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envOr("PRIVATE_KEY", uint256(0));
        
        vm.startBroadcast();

        // 1. Deploy MockUSDC
        MockUSDC usdc = new MockUSDC();
        console.log("MockUSDC deployed at:", address(usdc));

        // 2. Deploy USDP
        USDP usdp = new USDP("USD Pegged", "USDP");
        console.log("USDP deployed at:", address(usdp));

        // 3. Deploy Vault
        Vault vault = new Vault(IERC20(address(usdc)));
        console.log("Vault deployed at:", address(vault));

        // 4. Deploy USDPMinter
        USDPMinter minter = new USDPMinter(IERC20(address(usdc)), usdp, address(vault));
        console.log("USDPMinter deployed at:", address(minter));

        // 5. Setup Permissions
        
        // Grant MINTER_ROLE and BURNER_ROLE to USDPMinter
        usdp.grantRole(usdp.MINTER_ROLE(), address(minter));
        usdp.grantRole(usdp.BURNER_ROLE(), address(minter));
        console.log("USDP roles granted to USDPMinter");

        // Transfer ownership of Vault to USDPMinter
        vault.transferOwnership(address(minter));
        console.log("Vault ownership transferred to USDPMinter");

        vm.stopBroadcast();
    }
}