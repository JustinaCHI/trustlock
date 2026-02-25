# TrustLock 🔐

**TrustLock** is a Stacks smart contract for peer-to-peer escrow agreements. Depositors open escrows with terms and a release window; arbiters post bonds to become the lead dispute resolver.

## Features

- 📄 Open escrow agreements with reference codes, terms, and asset type metadata
- ⚖️ Competitive arbiter bonding — highest bond earns lead arbiter status
- ✅ Depositor can settle or void an escrow at any time within the window
- 💳 Configurable settlement fee (up to 10%)
- 🔎 Transparent read-only state for all escrows and bonds

## Contract Functions

### Public

| Function | Description |
|---|---|
| `open-escrow` | Depositor creates a new escrow |
| `post-arbiter-bond` | Arbiter posts bond to earn lead position |
| `settle-escrow` | Depositor closes escrow and sets release |
| `void-escrow` | Depositor cancels a bond-free escrow |
| `update-settlement-fee` | Protocol owner updates fee |

### Read-Only

| Function | Description |
|---|---|
| `get-escrow` | Fetch escrow record |
| `get-arbiter-bond` | Fetch arbiter's bond entry |
| `dispute-window-open` | Is the escrow disputable right now? |
| `escrow-past-deadline` | Has the release window expired? |
| `compute-settlement-fee` | Preview fee amount |

## Error Reference

| Code | Meaning |
|---|---|
| u800 | Access denied |
| u801 | Duplicate escrow |
| u802 | Escrow not found |
| u803 | Escrow already settled |
| u804 | Escrow still open |
| u805 | Terms rejected |
| u806 | Not an arbiter |
| u807 | Not the depositor |
| u808 | Beneficiary already set |
| u809 | Bad release window |
| u810 | Bad terms hash |
| u811 | Owner access only |
| u812 | Dispute window closed |
| u813 | Reference code empty |
| u814 | Terms empty |
| u815 | Asset type empty |

## Deployment
```bash
clarinet contract publish trust-lock
```

## License

MIT
```

## PR Description — TrustLock
```
## TrustLock: Peer-to-Peer Escrow Settlement Layer

Adds the `trust-lock` Clarity contract implementing a transparent, on-chain escrow management system with arbiter bonding and protocol-level fee collection.

### What's included
- `open-escrow`: Depositors register escrow agreements with a reference code, terms blob, asset type, release window, and terms hash
- `post-arbiter-bond`: Arbiters compete for the lead position by posting bonds; initial bond must meet the terms hash threshold, subsequent must exceed current top collateral
- `settle-escrow`: Depositor closes the dispute window and collapses the release deadline to current block
- `void-escrow`: Depositor cancels an escrow that has received zero arbiter bonds
- `update-settlement-fee`: Owner-gated fee adjustment bounded at 10%

### Design notes
- Arbiter bonding mirrors a competitive selection mechanism — skin in the game for resolution quality
- `terms-hash` serves as a minimum viability gate before any arbiter can be elevated
- All parameters validated for correctness and non-empty string content
- Dispute window and release deadline are block-height anchored for deterministic expiry

### Testing
- Clarinet tests cover: escrow creation, bonding races, depositor settlement, void path, fee computation, and unauthorized access
