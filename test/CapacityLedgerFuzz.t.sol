// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;
import {CapacityLedger} from "../src/CapacityLedger.sol";
interface VmFuzz { function warp(uint256) external; function expectRevert(bytes4) external; }
contract CapacityLedgerFuzzTest {
    VmFuzz constant vm = VmFuzz(address(uint160(uint256(keccak256("hevm cheat code")))));
    function testFuzzCapacityConservation(uint96 seed, uint96 requested, bool settleFirst) public {
        uint256 capacity = uint256(seed) + 1;
        uint256 amount = uint256(requested) % capacity + 1;
        CapacityLedger ledger = new CapacityLedger(address(this));
        bytes32 pool = keccak256("fuzz");
        ledger.createPool(pool, capacity);
        bytes32 id = ledger.reserve(pool, address(this), amount, 60);
        require(ledger.available(pool) == capacity - amount);
        if (settleFirst) ledger.settle(id); else ledger.release(id);
        (uint256 total, uint256 locked, uint256 consumed, bool exists) = ledger.pools(pool);
        require(exists && total == capacity && locked == 0);
        require(ledger.available(pool) + locked + consumed == total);
        require(consumed == (settleFirst ? amount : 0));
        vm.expectRevert(CapacityLedger.InvalidState.selector);
        ledger.settle(id);
    }
    function testFuzzExpiry(uint32 seed) public {
        uint64 ttl = uint64(uint256(seed) % 86400 + 1);
        CapacityLedger ledger = new CapacityLedger(address(this));
        bytes32 pool = keccak256("expiry");
        ledger.createPool(pool, 1);
        bytes32 id = ledger.reserve(pool, address(this), 1, ttl);
        vm.warp(block.timestamp + ttl);
        require(!ledger.verify(id));
        ledger.expire(id);
        require(ledger.available(pool) == 1);
        vm.expectRevert(CapacityLedger.InvalidState.selector);
        ledger.expire(id);
    }
}
