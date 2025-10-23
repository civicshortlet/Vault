# Name Registry

A decentralized name registry smart contract built on Stacks blockchain using Clarity.

## Overview

Users can claim unique names (up to 20 ASCII characters) and associate them with their principal address on a first-come, first-served basis. Names expire after one year and can be renewed, transferred, or released.

## Features

- **Name Registration** - Claim unique names with 1 STX registration fee
- **Expiration System** - Names expire after ~1 year (52,560 blocks)
- **Name Transfers** - Transfer ownership to other principals
- **Renewals** - Extend expiration for 0.5 STX renewal fee
- **Admin Controls** - Toggle registry and withdraw accumulated fees
- **Event Tracking** - All operations emit events for monitoring

## Functions

### Public Functions

| Function | Parameters | Description |
|----------|-----------|-------------|
| `claim-name` | `(name (string-ascii 20))` | Register a new name (costs 1 STX) |
| `release-name` | - | Release your claimed name |
| `transfer-name` | `(recipient principal)` | Transfer name to another user |
| `renew-name` | - | Extend expiration by 1 year (costs 0.5 STX) |
| `set-registry-enabled` | `(enabled bool)` | Admin: Toggle registry on/off |
| `withdraw-fees` | `(amount uint) (recipient principal)` | Admin: Withdraw collected fees |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-owner` | `(optional principal)` | Get owner of a name |
| `get-name` | `(optional (string-ascii 20))` | Get name owned by a principal |
| `get-name-details` | `(optional {...})` | Get registration date, expiry, transfer count |
| `is-name-available` | `bool` | Check if name is available to claim |
| `is-name-expired` | `bool` | Check if name has expired |
| `get-total-names-registered` | `uint` | Total number of names registered |
| `get-registry-status` | `bool` | Check if registry is enabled |
| `get-contract-balance` | `uint` | Get contract's STX balance |
| `get-registration-fee` | `uint` | Get current registration fee |
| `get-renewal-fee` | `uint` | Get current renewal fee |

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| `u100` | `ERR-NAME-TAKEN` | Name already claimed by another user |
| `u101` | `ERR-NAME-ALREADY-CLAIMED` | User already has a name |
| `u102` | `ERR-NAME-NOT-FOUND` | Name doesn't exist |
| `u103` | `ERR-NOT-NAME-OWNER` | User doesn't own the name |
| `u104` | `ERR-INVALID-NAME` | Invalid name format |
| `u105` | `ERR-TRANSFER-TO-SELF` | Cannot transfer to yourself |
| `u106` | `ERR-RECIPIENT-HAS-NAME` | Recipient already has a name |
| `u107` | `ERR-NAME-EXPIRED` | Name has expired |
| `u108` | `ERR-INSUFFICIENT-PAYMENT` | Insufficient payment |
| `u109` | `ERR-UNAUTHORIZED` | Not authorized |
| `u110` | `ERR-INVALID-CHARACTERS` | Name contains invalid characters |

## Usage Example

```clarity
;; Claim a name
(contract-call? .vault claim-name "alice")

;; Get owner of a name
(contract-call? .vault get-owner "alice")

;; Transfer name to another user
(contract-call? .vault transfer-name 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5)

;; Renew your name
(contract-call? .vault renew-name)

;; Check if a name is available
(contract-call? .vault is-name-available "bob")
```

## Development

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js v18+ (for testing)

### Setup

```bash
# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test

# Run tests with coverage
npm run test:report

# Watch mode
npm run test:watch
```

### Testing

Tests are written in TypeScript using Vitest with the Clarinet SDK:

```bash
npm test                  # Run tests once
npm run test:report       # Run with coverage and costs
npm run test:watch        # Watch mode with auto-rerun
```

## Project Structure

```
vault_lock/
├── contracts/
│   └── vault.clar           # Main contract
├── tests/
│   └── vault.test.ts        # Test suite
├── settings/
│   ├── Devnet.toml          # Dev network config
│   ├── Testnet.toml         # Test network config
│   └── Mainnet.toml         # Main network config
├── Clarinet.toml            # Clarinet config
└── package.json             # Dependencies
```

## Constants

- **Registration Fee**: 1,000,000 micro-STX (1 STX)
- **Renewal Fee**: 500,000 micro-STX (0.5 STX)
- **Expiration Period**: 52,560 blocks (~1 year with 10-min blocks)
- **Max Name Length**: 20 ASCII characters

## License

ISC
