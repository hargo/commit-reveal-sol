// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title CommitReveal
/// @notice Minimal, reusable helpers for commit-reveal schemes. The commitment
///         is bound to an `owner` and a `contextId`, so a commitment copied by
///         someone else cannot be revealed by them (the recomputed hash uses a
///         different owner and will not match).
/// @dev Pure library, no storage. Import and call directly.
library CommitReveal {
    /// @notice Compute a commitment over (value, salt, owner, contextId).
    /// @param value The secret value being committed to.
    /// @param salt A random salt; makes short values non-brute-forceable.
    /// @param owner The address allowed to reveal this commitment.
    /// @param contextId Domain separator (e.g. a round/bounty/poll id).
    function commit(
        bytes memory value,
        bytes32 salt,
        address owner,
        uint256 contextId
    ) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(value, salt, owner, contextId));
    }

    /// @notice Check a revealed (value, salt) against a stored commitment.
    function verify(
        bytes32 commitment,
        bytes memory value,
        bytes32 salt,
        address owner,
        uint256 contextId
    ) internal pure returns (bool) {
        return commitment == commit(value, salt, owner, contextId);
    }
}
