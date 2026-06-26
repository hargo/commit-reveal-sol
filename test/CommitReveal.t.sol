// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {CommitReveal} from "../src/CommitReveal.sol";
import {CommitRevealRegistry} from "../src/CommitRevealRegistry.sol";

contract CommitRevealLibTest is Test {
    function test_CommitVerifyRoundTrip() public pure {
        bytes memory v = bytes("my secret");
        bytes32 s = keccak256("salt");
        bytes32 c = CommitReveal.commit(v, s, address(0xBEEF), 1);
        assertTrue(CommitReveal.verify(c, v, s, address(0xBEEF), 1));
    }

    function test_WrongSaltFails() public pure {
        bytes memory v = bytes("x");
        bytes32 c = CommitReveal.commit(v, keccak256("right"), address(0xBEEF), 1);
        assertFalse(CommitReveal.verify(c, v, keccak256("wrong"), address(0xBEEF), 1));
    }

    function test_WrongValueFails() public pure {
        bytes32 s = keccak256("s");
        bytes32 c = CommitReveal.commit(bytes("real"), s, address(0xBEEF), 1);
        assertFalse(CommitReveal.verify(c, bytes("fake"), s, address(0xBEEF), 1));
    }

    /// @notice A commitment bound to one owner cannot be verified for another.
    function test_DifferentOwnerFails() public pure {
        bytes memory v = bytes("x");
        bytes32 s = keccak256("s");
        bytes32 c = CommitReveal.commit(v, s, address(0xA11CE), 1);
        assertFalse(CommitReveal.verify(c, v, s, address(0xB0B), 1));
    }

    function test_DifferentContextFails() public pure {
        bytes memory v = bytes("x");
        bytes32 s = keccak256("s");
        bytes32 c = CommitReveal.commit(v, s, address(0xBEEF), 1);
        assertFalse(CommitReveal.verify(c, v, s, address(0xBEEF), 2));
    }

    function testFuzz_RoundTrip(bytes memory v, bytes32 s, address o, uint256 id) public pure {
        bytes32 c = CommitReveal.commit(v, s, o, id);
        assertTrue(CommitReveal.verify(c, v, s, o, id));
    }
}

contract CommitRevealRegistryTest is Test {
    CommitRevealRegistry internal reg;
    uint256 internal commitDeadline;
    uint256 internal revealDeadline;
    uint256 internal ctx;

    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    function setUp() public {
        commitDeadline = block.timestamp + 1 days;
        revealDeadline = block.timestamp + 2 days;
        reg = new CommitRevealRegistry(commitDeadline, revealDeadline);
        ctx = reg.contextId();
    }

    // Pure helper (no external call) so vm.prank applies to the next real call.
    function _commit(address who, bytes memory v, bytes32 s) internal view returns (bytes32) {
        return CommitReveal.commit(v, s, who, ctx);
    }

    function test_HappyPath() public {
        bytes memory v = bytes("answer");
        bytes32 s = keccak256("salt");
        vm.prank(alice);
        reg.submitCommitment(_commit(alice, v, s));

        vm.warp(commitDeadline);
        vm.prank(alice);
        reg.reveal(v, s);

        (, bool revealed, bytes memory stored) = reg.entryOf(alice);
        assertTrue(revealed);
        assertEq(stored, v);
    }

    function test_RevertCommitAfterDeadline() public {
        vm.warp(commitDeadline);
        vm.prank(alice);
        vm.expectRevert(bytes("commit phase closed"));
        reg.submitCommitment(_commit(alice, bytes("x"), keccak256("s")));
    }

    function test_RevertDoubleCommit() public {
        vm.startPrank(alice);
        reg.submitCommitment(_commit(alice, bytes("x"), keccak256("s")));
        vm.expectRevert(bytes("already committed"));
        reg.submitCommitment(_commit(alice, bytes("y"), keccak256("t")));
        vm.stopPrank();
    }

    function test_RevertRevealBeforeWindow() public {
        bytes memory v = bytes("x");
        bytes32 s = keccak256("s");
        vm.prank(alice);
        reg.submitCommitment(_commit(alice, v, s));
        vm.prank(alice);
        vm.expectRevert(bytes("reveal not started"));
        reg.reveal(v, s);
    }

    function test_RevertWrongSalt() public {
        bytes memory v = bytes("x");
        vm.prank(alice);
        reg.submitCommitment(_commit(alice, v, keccak256("right")));
        vm.warp(commitDeadline);
        vm.prank(alice);
        vm.expectRevert(bytes("commitment mismatch"));
        reg.reveal(v, keccak256("wrong"));
    }

    /// @notice Bob copies Alice's commitment but cannot reveal it.
    function test_CopycatCannotReveal() public {
        bytes memory v = bytes("alice answer");
        bytes32 s = keccak256("salt");
        bytes32 aliceCommit = _commit(alice, v, s);

        vm.prank(alice);
        reg.submitCommitment(aliceCommit);
        vm.prank(bob);
        reg.submitCommitment(aliceCommit); // same hash

        vm.warp(commitDeadline);
        vm.prank(bob);
        vm.expectRevert(bytes("commitment mismatch"));
        reg.reveal(v, s);

        vm.prank(alice);
        reg.reveal(v, s); // real owner succeeds
        (, bool revealed,) = reg.entryOf(alice);
        assertTrue(revealed);
    }
}
