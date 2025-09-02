// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import "../lib/forge-std/src/Test.sol";
import "../src/XlBank.sol";

contract TestXlBank is Test {
    XlBank bank;
    address owner;
    address user1;
    address user2;

    function setUp() public {
        owner = address(this);
        user1 = vm.addr(1);
        user2 = vm.addr(2);
        bank = new XlBank();
    }

    function testCreateAccount() public {
        vm.startPrank(user1);
        bank.createAcc("Alice", 20, 1234);
        vm.stopPrank();

        vm.prank(user1);
        string memory name = bank.checkName();
        assertEq(name, "Alice");
    }

    function testCannotCreateTwice() public {
        vm.startPrank(user1);
        bank.createAcc("Alice", 22, 1234);
        vm.expectRevert(bytes("account exists"));
        bank.createAcc("AliceAgain", 25, 5678);
        vm.stopPrank();
    }

    function testDeposit() public {
        vm.deal(user1, 10 ether);

        vm.startPrank(user1);
        bank.createAcc("Alice", 22, 1234);
        bank.deposit{value: 2 ether}();
        vm.stopPrank();

        vm.prank(user1);
        uint256 bal = bank.checkBalance(1234);
        assertEq(bal, 2 ether);
    }

    function testWithdraw() public {
        vm.deal(user1, 10 ether);

        vm.startPrank(user1);
        bank.createAcc("Alice", 22, 1234);
        bank.deposit{value: 5 ether}();
        bank.withdraw(2 ether, 1234);
        vm.stopPrank();

        vm.prank(user1);
        uint256 bal = bank.checkBalance(1234);
        assertEq(bal, 3 ether);
    }

    function testFailWithdrawWrongPin() public {
        vm.deal(user1, 5 ether);
        vm.startPrank(user1);
        bank.createAcc("Alice", 22, 1234);
        bank.deposit{value: 5 ether}();
        vm.expectRevert(bytes("bad PIN"));
        bank.withdraw(1 ether, 1111);
        vm.stopPrank();
    }

    function testChangePassword() public {
        vm.startPrank(user1);
        bank.createAcc("Alice", 22, 1234);
        bank.changePassword(1234, 4321);
        vm.stopPrank();

        vm.startPrank(user1);
        vm.expectRevert(bytes("bad PIN"));
        bank.checkBalance(1234);
        vm.stopPrank();

        vm.prank(user1);
        uint256 bal = bank.checkBalance(4321);
        assertEq(bal, 0);
    }

    function testAdminSweep() public {
        vm.deal(user1, 5 ether);

        vm.startPrank(user1);
        bank.createAcc("Alice", 22, 1234);
        bank.deposit{value: 5 ether}();
        vm.stopPrank();

        uint256 before = owner.balance;
        bank.sweep(payable(owner));
        uint256 afterBal = owner.balance;

        assertEq(afterBal, before + 5 ether);
    }

    // 🔥 Extra Negative Tests

    function testCannotOverWithdraw() public {
        vm.deal(user1, 2 ether);
        vm.startPrank(user1);
        bank.createAcc("Alice", 22, 1234);
        bank.deposit{value: 2 ether}();
        vm.expectRevert(bytes("insufficient funds"));
        bank.withdraw(5 ether, 1234);
        vm.stopPrank();
    }

    function testDepositWithoutAccount() public {
        vm.deal(user1, 1 ether);
        vm.prank(user1);
        vm.expectRevert(bytes("no account"));
        bank.deposit{value: 1 ether}();
    }

    function testWithdrawWithoutAccount() public {
        vm.prank(user1);
        vm.expectRevert(bytes("no account"));
        bank.withdraw(1 ether, 1234);
    }
}
