// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {CommitReveal} from "./CommitReveal.sol";

/// @title CommitRevealRegistry
/// @notice Example consumer of the CommitReveal library: a two-phase registry
///         where each address commits a hash before `commitDeadline` and reveals
///         the value between `commitDeadline` and `revealDeadline`.
contract CommitRevealRegistry {
    struct Entry {
        bytes32 commitment;
        bool revealed;
        bytes value;
    }

    uint256 public immutable commitDeadline;
    uint256 public immutable revealDeadline;

    mapping(address => Entry) private _entries;

    event Committed(address indexed who, bytes32 commitment);
    event Revealed(address indexed who, bytes value);

    constructor(uint256 _commitDeadline, uint256 _revealDeadline) {
        require(_commitDeadline > block.timestamp, "commit deadline in past");
        require(_revealDeadline > _commitDeadline, "reveal must follow commit");
        commitDeadline = _commitDeadline;
        revealDeadline = _revealDeadline;
    }

    /// @notice Publish a commitment hash (one per address) before the deadline.
    function submitCommitment(bytes32 commitment) external {
        require(block.timestamp < commitDeadline, "commit phase closed");
        require(commitment != bytes32(0), "empty commitment");
        require(_entries[msg.sender].commitment == bytes32(0), "already committed");
        _entries[msg.sender] = Entry({commitment: commitment, revealed: false, value: ""});
        emit Committed(msg.sender, commitment);
    }

    /// @notice Reveal the committed value; accepted only if the hash matches.
    function reveal(bytes calldata value, bytes32 salt) external {
        require(block.timestamp >= commitDeadline, "reveal not started");
        require(block.timestamp < revealDeadline, "reveal phase closed");

        Entry storage e = _entries[msg.sender];
        require(e.commitment != bytes32(0), "no commitment");
        require(!e.revealed, "already revealed");
        require(
            CommitReveal.verify(e.commitment, value, salt, msg.sender, uint256(uint160(address(this)))),
            "commitment mismatch"
        );

        e.revealed = true;
        e.value = value;
        emit Revealed(msg.sender, value);
    }

    function entryOf(address who)
        external
        view
        returns (bytes32 commitment, bool revealed, bytes memory value)
    {
        Entry storage e = _entries[who];
        return (e.commitment, e.revealed, e.value);
    }

    /// @notice The contextId this registry binds commitments to.
    function contextId() public view returns (uint256) {
        return uint256(uint160(address(this)));
    }
}
