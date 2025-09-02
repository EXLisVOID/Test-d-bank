// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

/// @title XlBank (multi-user)
/// @notice Simple demo bank with per-user accounts and admin-only user listing.
/// @dev Avoids plaintext password storage; uses checks-effects-interactions on withdraw.
contract XlBank {
    // --- Admin ---
    address public owner;
    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    // --- Config ---
    uint256 public constant MINIMUM_DEPOSIT = 2 ether;  // 2 ETH
    uint256 public constant MINIMUM_AGE = 19;

    // --- User storage ---
    mapping(address => uint256) private userBalance;      // per-user balances
    mapping(address => string)  private userName;         // per-user name
    mapping(address => bytes32) private userPasswordHash; // keccak256 of a 4-digit PIN
    mapping(address => bool)    private accCreated;       // per-user flag

    // Keep a list of all users for admin query
    address[] private users;

    // --- Events ---
    event AccountCreated(address indexed user, string name, uint256 age);
    event AccountDeposited(address indexed user, uint256 amount);
    event FundsWithdrawn(address indexed user, uint256 amount);
    event PasswordChanged(address indexed user);
    event NameChanged(address indexed user, string oldName, string newName);
    event EtherReceived(address indexed sender, uint256 amount);
    event EtherRejected(address indexed sender, uint256 amount, bytes data);

    constructor() {
        owner = msg.sender;
    }

    // --- Helpers ---
    function _pinHash(uint256 pin) private pure returns (bytes32) {
        return keccak256(abi.encodePacked(pin));
    }

    function _require4Digit(uint256 pin) private pure {
        require(pin >= 1000 && pin <= 9999, "PIN must be 4 digits");
    }

    // --- Core: account lifecycle ---
    function createAcc(string memory name, uint256 age, uint256 pin) external {
        require(!accCreated[msg.sender], "account exists");
        require(age >= MINIMUM_AGE, "age requirement not met");
        _require4Digit(pin);

        accCreated[msg.sender] = true;
        userName[msg.sender] = name;
        userPasswordHash[msg.sender] = _pinHash(pin);
        users.push(msg.sender);

        emit AccountCreated(msg.sender, name, age);
    }

    // --- Funds ---
    function deposit() external payable {
        require(accCreated[msg.sender], "create account first");
        require(msg.value >= MINIMUM_DEPOSIT, "min deposit 2 ETH");

        userBalance[msg.sender] += msg.value;
        emit AccountDeposited(msg.sender, msg.value);
    }

    function withdraw(uint256 amount, uint256 pin) external {
        require(accCreated[msg.sender], "no account");
        require(userPasswordHash[msg.sender] == _pinHash(pin), "bad PIN");
        require(amount > 0, "amount = 0");
        require(userBalance[msg.sender] >= amount, "insufficient user balance");

        // Checks-Effects-Interactions: update state before external call
        userBalance[msg.sender] -= amount;

        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        emit FundsWithdrawn(msg.sender, amount);
    }

    // --- Profile changes ---
    function changePassword(uint256 oldPin, uint256 newPin) external {
        require(accCreated[msg.sender], "no account");
        require(userPasswordHash[msg.sender] == _pinHash(oldPin), "bad PIN");
        _require4Digit(newPin);

        userPasswordHash[msg.sender] = _pinHash(newPin);
        emit PasswordChanged(msg.sender);
    }

    function changeName(string memory oldName, string memory newName, uint256 pin) external {
        require(accCreated[msg.sender], "no account");
        require(userPasswordHash[msg.sender] == _pinHash(pin), "bad PIN");

        // verify old name matches current
        string memory current = userName[msg.sender];
        require(
            keccak256(abi.encodePacked(current)) == keccak256(abi.encodePacked(oldName)),
            "old name mismatch"
        );

        userName[msg.sender] = newName;
        emit NameChanged(msg.sender, oldName, newName);
    }

    // --- Views ---
    function checkBalance(uint256 pin) external view returns (uint256) {
        require(accCreated[msg.sender], "no account");
        require(userPasswordHash[msg.sender] == _pinHash(pin), "bad PIN");
        return userBalance[msg.sender];
    }

    function checkName() external view returns (string memory) {
        require(accCreated[msg.sender], "no account");
        return userName[msg.sender];
    }

    // Admin-only: list all user addresses
    function getAllUsers() external view onlyOwner returns (address[] memory) {
        return users;
    }

    // --- Admin sweep ---
    function sweep(address payable to) external onlyOwner {
        require(to != address(0), "zero address");
        uint256 balance = address(this).balance;
        (bool ok, ) = to.call{value: balance}("");
        require(ok, "sweep failed");
    }

    // --- Receive & Fallback ---
    receive() external payable {
        // accept ETH with no data and emit event
        emit EtherReceived(msg.sender, msg.value);
    }

    fallback() external payable {
        // reject ETH with data by refunding
        if (msg.value > 0) {
            (bool ok, ) = msg.sender.call{value: msg.value}("");
            require(ok, "refund failed");
            emit EtherRejected(msg.sender, msg.value, msg.data);
        }
    }
}
