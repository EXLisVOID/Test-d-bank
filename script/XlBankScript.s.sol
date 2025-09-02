// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

// Update the import path to the correct location of Script.sol
import "../lib/forge-std/src/Script.sol";
import "../src/xlBank.sol";

contract XlBankScript is Script {
    function run() external {
        // Load private keys from env
        uint256 deployerPk = vm.envUint("PRIVATE_KEY");
        uint256 user1Pk = vm.envUint("USER1_PRIVATE_KEY");

        // Start broadcasting as deployer
        vm.startBroadcast(deployerPk);

        // Deploy the contract
        XlBank bank = new XlBank();
        console.log("XlBank deployed at:", address(bank));

        vm.stopBroadcast();

        // Start broadcasting as user1
        vm.startBroadcast(user1Pk);

        // User1 creates an account
        bank.createAcc("Alice", 22, 1234);

        // User1 deposits 2 ether
        bank.deposit{value: 2 ether}();

        // User1 withdraws 1 ether
        bank.withdraw(1 ether, 1234);

        vm.stopBroadcast();

        // Start broadcasting as deployer again (for sweep)
        vm.startBroadcast(deployerPk);

        bank.sweep(payable(vm.addr(deployerPk)));

        vm.stopBroadcast();
    }
}
