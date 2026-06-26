# commit-reveal-sol

A tiny, reusable Solidity library for **commit-reveal** schemes, with an example
two-phase registry and a full Foundry test suite.

Commit-reveal lets participants publish only a hash of their value first, then
reveal the real value later — so nobody can copy an answer/bid/vote before the
reveal phase.

## The idea

```solidity
commitment = keccak256(abi.encodePacked(value, salt, owner, contextId));
```

- **`salt`** makes short values impossible to brute-force.
- **`owner`** binds the commitment to one address, so a copied hash can't be
  revealed by anyone else (it recomputes under their address and fails).
- **`contextId`** is a domain separator (round / poll / bounty id) so a
  commitment can't be replayed in another context.

## Usage

```solidity
import {CommitReveal} from "commit-reveal-sol/CommitReveal.sol";

// commit
bytes32 c = CommitReveal.commit(value, salt, msg.sender, contextId);

// later, verify a reveal
require(CommitReveal.verify(c, value, salt, msg.sender, contextId), "mismatch");
```

See [`src/CommitRevealRegistry.sol`](src/CommitRevealRegistry.sol) for a working
two-phase (commit then reveal) example with deadlines.

## Develop

```bash
forge install foundry-rs/forge-std   # if lib/forge-std is missing
forge build
forge test
```

## Tests

`test/CommitReveal.t.sol` covers commit/verify round-trips, wrong-salt,
wrong-value, wrong-owner (copycat), wrong-context, a fuzz round-trip, and the
registry's full lifecycle including phase deadlines and copycat protection.

## License

MIT
