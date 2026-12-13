// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;
import {CapacityLedger} from "../src/CapacityLedger.sol";
interface Vm { function warp(uint256) external; function prank(address) external; function expectRevert(bytes4) external; }
contract CapacityLedgerTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    CapacityLedger ledger;
    bytes32 constant POOL = keccak256("demo");
    address constant REQUESTER = address(0x1234);
    function setUp() public { ledger = new CapacityLedger(address(this)); ledger.createPool(POOL,100); }
    function testRelease() public {
        bytes32 id = ledger.reserve(POOL,REQUESTER,60,10);
        require(ledger.available(POOL)==40 && ledger.verify(id));
        vm.prank(REQUESTER); ledger.release(id);
        require(ledger.available(POOL)==100 && !ledger.verify(id));
    }
    function testExpiry() public {
        bytes32 id = ledger.reserve(POOL,REQUESTER,100,10);
        vm.warp(block.timestamp+10);
        require(!ledger.verify(id));
        ledger.expire(id);
        require(ledger.available(POOL)==100);
    }
    function testSettle() public {
        bytes32 id = ledger.reserve(POOL,REQUESTER,20,10);
        ledger.settle(id);
        require(ledger.available(POOL)==80 && !ledger.verify(id));
    }
    function testOverbooking() public {
        vm.expectRevert(CapacityLedger.InsufficientCapacity.selector);
        ledger.reserve(POOL,REQUESTER,101,10);
    }
    function testUnauthorized() public {
        vm.expectRevert(CapacityLedger.Unauthorized.selector);
        vm.prank(REQUESTER);
        ledger.reserve(POOL,REQUESTER,1,10);
    }
}
