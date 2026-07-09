// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title LiteMultisig
/// @notice M-of-N confirmation wallet for native-token and calldata transfers.
/// @dev Owners are fixed at deployment; owner and threshold changes are routed through self-calls.
contract LiteMultisig {
    /// @notice A pending or executed multisig transaction.
    struct Transaction {
        address to;
        uint256 value;
        bytes data;
        bool executed;
        uint256 confirmations;
    }

    address[] private _owners;
    mapping(address => bool) private _isOwner;
    uint256 private _threshold;
    uint256 private _transactionCount;
    mapping(uint256 => Transaction) private _transactions;
    mapping(uint256 => mapping(address => bool)) private _confirmations;

    /// @notice Emitted when native value is deposited into the wallet.
    event Deposit(address indexed sender, uint256 amount);

    /// @notice Emitted when an owner submits a transaction.
    event Submission(uint256 indexed transactionId, address indexed submitter, address indexed to, uint256 value);

    /// @notice Emitted when an owner confirms a transaction.
    event Confirmation(uint256 indexed transactionId, address indexed owner);

    /// @notice Emitted when an owner revokes a confirmation.
    event Revocation(uint256 indexed transactionId, address indexed owner);

    /// @notice Emitted when a transaction is executed.
    event Execution(uint256 indexed transactionId, address indexed executor);

    /// @notice Emitted when an owner is added through a self-call.
    event OwnerAdded(address indexed owner);

    /// @notice Emitted when an owner is removed through a self-call.
    event OwnerRemoved(address indexed owner);

    /// @notice Emitted when the confirmation threshold changes.
    event ThresholdChanged(uint256 previousThreshold, uint256 newThreshold);

    error NotOwner();
    error NotSelf();
    error ZeroAddress();
    error InvalidThreshold();
    error InvalidOwnerSet();
    error DuplicateOwner();
    error UnknownTransaction();
    error TransactionAlreadyExecuted();
    error AlreadyConfirmed();
    error NotConfirmed();
    error InsufficientConfirmations();
    error CallFailed();
    error OwnerNotFound();
    error ThresholdTooHigh();

    /// @notice Restricts a call to a configured owner.
    modifier onlyOwner() {
        if (!_isOwner[msg.sender]) revert NotOwner();
        _;
    }

    /// @notice Restricts a call to the wallet itself.
    modifier onlySelf() {
        if (msg.sender != address(this)) revert NotSelf();
        _;
    }

    /// @notice Restricts a call to an existing transaction id.
    modifier existingTransaction(uint256 transactionId) {
        if (transactionId >= _transactionCount) revert UnknownTransaction();
        _;
    }

    /// @notice Deploys the wallet with an owner set and confirmation threshold.
    /// @param initialOwners The initial owner addresses.
    /// @param initialThreshold The number of confirmations required to execute.
    constructor(address[] memory initialOwners, uint256 initialThreshold) {
        if (initialOwners.length == 0) revert InvalidOwnerSet();
        if (initialThreshold == 0 || initialThreshold > initialOwners.length) revert InvalidThreshold();
        for (uint256 i = 0; i < initialOwners.length; i++) {
            address owner = initialOwners[i];
            if (owner == address(0)) revert ZeroAddress();
            if (_isOwner[owner]) revert DuplicateOwner();
            _isOwner[owner] = true;
            _owners.push(owner);
        }
        _threshold = initialThreshold;
    }

    /// @notice Accepts native value and emits a deposit event.
    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    /// @notice Submits a transaction and records the submitter confirmation.
    /// @param to The target address.
    /// @param value The native value to send.
    /// @param data The calldata forwarded to the target.
    /// @return transactionId The new transaction id.
    function submit(address to, uint256 value, bytes calldata data) external onlyOwner returns (uint256 transactionId) {
        if (to == address(0)) revert ZeroAddress();
        transactionId = _transactionCount;
        _transactionCount++;
        _transactions[transactionId] = Transaction({
            to: to,
            value: value,
            data: data,
            executed: false,
            confirmations: 1
        });
        _confirmations[transactionId][msg.sender] = true;
        emit Submission(transactionId, msg.sender, to, value);
        emit Confirmation(transactionId, msg.sender);
    }

    /// @notice Confirms a pending transaction.
    /// @param transactionId The transaction to confirm.
    function confirm(uint256 transactionId) external onlyOwner existingTransaction(transactionId) {
        Transaction storage transaction = _transactions[transactionId];
        if (transaction.executed) revert TransactionAlreadyExecuted();
        if (_confirmations[transactionId][msg.sender]) revert AlreadyConfirmed();
        _confirmations[transactionId][msg.sender] = true;
        transaction.confirmations++;
        emit Confirmation(transactionId, msg.sender);
    }

    /// @notice Revokes the caller confirmation for a pending transaction.
    /// @param transactionId The transaction to revoke.
    function revokeConfirmation(uint256 transactionId) external onlyOwner existingTransaction(transactionId) {
        Transaction storage transaction = _transactions[transactionId];
        if (transaction.executed) revert TransactionAlreadyExecuted();
        if (!_confirmations[transactionId][msg.sender]) revert NotConfirmed();
        _confirmations[transactionId][msg.sender] = false;
        transaction.confirmations--;
        emit Revocation(transactionId, msg.sender);
    }

    /// @notice Executes a transaction once the threshold is met.
    /// @param transactionId The transaction to execute.
    function execute(uint256 transactionId) external onlyOwner existingTransaction(transactionId) {
        Transaction storage transaction = _transactions[transactionId];
        if (transaction.executed) revert TransactionAlreadyExecuted();
        if (transaction.confirmations < _threshold) revert InsufficientConfirmations();
        transaction.executed = true;
        (bool success, ) = transaction.to.call{value: transaction.value}(transaction.data);
        if (!success) revert CallFailed();
        emit Execution(transactionId, msg.sender);
    }

    /// @notice Adds an owner through a self-call.
    /// @param newOwner The owner address to add.
    function addOwner(address newOwner) external onlySelf {
        if (newOwner == address(0)) revert ZeroAddress();
        if (_isOwner[newOwner]) revert DuplicateOwner();
        _isOwner[newOwner] = true;
        _owners.push(newOwner);
        emit OwnerAdded(newOwner);
    }

    /// @notice Removes an owner through a self-call.
    /// @param ownerToRemove The owner address to remove.
    function removeOwner(address ownerToRemove) external onlySelf {
        if (!_isOwner[ownerToRemove]) revert OwnerNotFound();
        if (_owners.length - 1 < _threshold) revert ThresholdTooHigh();
        _isOwner[ownerToRemove] = false;
        uint256 length = _owners.length;
        for (uint256 i = 0; i < length; i++) {
            if (_owners[i] == ownerToRemove) {
                _owners[i] = _owners[length - 1];
                _owners.pop();
                break;
            }
        }
        emit OwnerRemoved(ownerToRemove);
    }

    /// @notice Changes the confirmation threshold through a self-call.
    /// @param newThreshold The new confirmation threshold.
    function changeThreshold(uint256 newThreshold) external onlySelf {
        if (newThreshold == 0 || newThreshold > _owners.length) revert InvalidThreshold();
        uint256 previous = _threshold;
        _threshold = newThreshold;
        emit ThresholdChanged(previous, newThreshold);
    }

    /// @notice Returns the current owner list.
    /// @return owners A copy of the owner array.
    function getOwners() external view returns (address[] memory owners) {
        owners = new address[](_owners.length);
        for (uint256 i = 0; i < _owners.length; i++) {
            owners[i] = _owners[i];
        }
    }

    /// @notice Returns the number of owners.
    function getOwnerCount() external view returns (uint256) {
        return _owners.length;
    }

    /// @notice Returns the confirmation threshold.
    function getThreshold() external view returns (uint256) {
        return _threshold;
    }

    /// @notice Returns the total number of submitted transactions.
    function getTransactionCount() external view returns (uint256) {
        return _transactionCount;
    }

    /// @notice Returns transaction fields by id.
    /// @param transactionId The transaction to inspect.
    function getTransaction(uint256 transactionId) external view existingTransaction(transactionId) returns (address to, uint256 value, bytes memory data, bool executed, uint256 confirmations) {
        Transaction storage transaction = _transactions[transactionId];
        return (transaction.to, transaction.value, transaction.data, transaction.executed, transaction.confirmations);
    }

    /// @notice Returns the confirmation count for a transaction.
    /// @param transactionId The transaction to inspect.
    function getConfirmationCount(uint256 transactionId) external view existingTransaction(transactionId) returns (uint256) {
        return _transactions[transactionId].confirmations;
    }

    /// @notice Returns whether an address confirmed a transaction.
    /// @param transactionId The transaction to inspect.
    /// @param owner The owner address to check.
    function isConfirmedBy(uint256 transactionId, address owner) external view existingTransaction(transactionId) returns (bool) {
        return _confirmations[transactionId][owner];
    }

    /// @notice Returns whether a transaction can execute now.
    /// @param transactionId The transaction to inspect.
    function canExecute(uint256 transactionId) external view existingTransaction(transactionId) returns (bool) {
        Transaction storage transaction = _transactions[transactionId];
        return !transaction.executed && transaction.confirmations >= _threshold;
    }

    /// @notice Returns a page of transaction ids for read-only integrations.
    /// @param cursor The first transaction id to include.
    /// @param limit The maximum number of ids to return.
    function getTransactionIds(uint256 cursor, uint256 limit) external view returns (uint256[] memory ids) {
        if (cursor >= _transactionCount || limit == 0) {
            return new uint256[](0);
        }
        uint256 remaining = _transactionCount - cursor;
        uint256 size = remaining < limit ? remaining : limit;
        ids = new uint256[](size);
        for (uint256 i = 0; i < size; i++) {
            ids[i] = cursor + i;
        }
    }
}
