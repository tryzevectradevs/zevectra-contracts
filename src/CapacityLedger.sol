// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @notice Prototype for operator-declared capacity; does not hold or transfer assets.
contract CapacityLedger {
    enum State { None, Reserved, Released, Settled, Expired }
    struct Pool { uint256 capacity; uint256 locked; uint256 consumed; bool exists; }
    struct Reservation { bytes32 poolId; address requester; uint256 amount; uint64 expiresAt; State state; }
    address public immutable operator;
    mapping(bytes32 => Pool) public pools;
    mapping(bytes32 => Reservation) public reservations;
    uint256 public nonce;
    error Unauthorized();
    error InvalidInput();
    error InvalidState();
    error InsufficientCapacity();
    event PoolCreated(bytes32 indexed poolId, uint256 capacity);
    event Reserved(bytes32 indexed id, bytes32 indexed poolId, address indexed requester, uint256 amount, uint64 expiresAt);
    event Finalized(bytes32 indexed id, State state);
    constructor(address operator_) {
        if (operator_ == address(0)) revert InvalidInput();
        operator = operator_;
    }
    function createPool(bytes32 poolId, uint256 capacity) external {
        if (msg.sender != operator) revert Unauthorized();
        if (poolId == bytes32(0) || capacity == 0 || pools[poolId].exists) revert InvalidInput();
        pools[poolId] = Pool(capacity, 0, 0, true);
        emit PoolCreated(poolId, capacity);
    }
    function available(bytes32 poolId) public view returns (uint256) {
        Pool storage p = pools[poolId];
        if (!p.exists) revert InvalidInput();
        return p.capacity - p.locked - p.consumed;
    }
    /// @dev Only the operator can allocate capacity, avoiding arbitrary reservation spam.
    function reserve(bytes32 poolId, address requester, uint256 amount, uint64 ttl) external returns (bytes32 id) {
        if (msg.sender != operator) revert Unauthorized();
        if (requester == address(0) || amount == 0 || ttl == 0 || ttl > 86400) revert InvalidInput();
        if (amount > available(poolId)) revert InsufficientCapacity();
        id = keccak256(abi.encode(block.chainid, address(this), ++nonce));
        uint64 expiry = uint64(block.timestamp) + ttl;
        pools[poolId].locked += amount;
        reservations[id] = Reservation(poolId, requester, amount, expiry, State.Reserved);
        emit Reserved(id, poolId, requester, amount, expiry);
    }
    function verify(bytes32 id) external view returns (bool) {
        Reservation storage r = reservations[id];
        return r.state == State.Reserved && block.timestamp < r.expiresAt;
    }
    function release(bytes32 id) external {
        Reservation storage r = reservations[id];
        if (msg.sender != operator && msg.sender != r.requester) revert Unauthorized();
        if (block.timestamp >= r.expiresAt) revert InvalidState();
        _finish(id, State.Released);
    }
    /// @notice Marks simulated accounting consumption, NOT asset settlement.
    function settle(bytes32 id) external {
        if (msg.sender != operator) revert Unauthorized();
        if (block.timestamp >= reservations[id].expiresAt) revert InvalidState();
        _finish(id, State.Settled);
    }
    function expire(bytes32 id) external {
        if (block.timestamp < reservations[id].expiresAt) revert InvalidState();
        _finish(id, State.Expired);
    }
    function _finish(bytes32 id, State state) private {
        Reservation storage r = reservations[id];
        if (r.state != State.Reserved) revert InvalidState();
        Pool storage p = pools[r.poolId];
        p.locked -= r.amount;
        if (state == State.Settled) p.consumed += r.amount;
        r.state = state;
        emit Finalized(id, state);
    }
}
