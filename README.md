# StakingReliability

StakingReliability is an address reputation system smart contract for staking behavior and commitment scoring on the Stacks blockchain. This contract tracks and scores staking behavior to build reputation scores for addresses, enabling trustless assessment of participant reliability in the Stacks ecosystem.

## Features

- **Staking Management**: Stake STX tokens with customizable duration and auto-renewal options
- **Reputation Scoring**: Dynamic reputation system based on staking commitment and reliability
- **Slash Protection**: Administrative slashing mechanism for penalizing bad actors
- **Stake Extensions**: Ability to extend staking duration to improve reputation scores
- **Multi-tier Reputation System**: Five-tier reputation classification (excellent, good, fair, poor, very-poor)
- **Comprehensive Analytics**: Detailed tracking of stake history, slash events, and commitment metrics
- **Transparent Scoring**: Open algorithms for commitment and reliability score calculations

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Minimum Stake**: 1 STX (1,000,000 microSTX)
- **Minimum Duration**: 144 blocks (~1 day)
- **Maximum Reputation Score**: 1,000 points
- **Base Reputation**: 100 points

### Reputation Scoring Algorithm

The reputation system combines two main components:

1. **Commitment Score** (Max 800 points):
   - Amount Score: Based on total staked amount (max 400 points)
   - Duration Score: Based on total staking duration (max 400 points)

2. **Reliability Score** (Max 200 points):
   - Perfect reliability: 200 points (no slashes)
   - Penalty: -50 points per slash event

**Reputation Tiers**:
- Excellent: 800+ points
- Good: 600-799 points
- Fair: 400-599 points
- Poor: 200-399 points
- Very Poor: 0-199 points

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/cli-wallet-quickstart)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd StakingReliability
```

2. Navigate to the contract directory:
```bash
cd StakingReliability_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Staking STX

```clarity
;; Stake 10 STX for 1000 blocks with auto-renewal enabled
(contract-call? .StakingReliability stake u10000000 u1000 true)
```

### Checking Reputation Score

```clarity
;; Get reputation score for an address
(contract-call? .StakingReliability get-reputation-score 'SP1234567890ABCDEF...)
```

### Extending Stake Duration

```clarity
;; Extend current stake by 500 additional blocks
(contract-call? .StakingReliability extend-stake u500)
```

### Unstaking

```clarity
;; Unstake STX after lock period expires
(contract-call? .StakingReliability unstake)
```

## Contract Functions Documentation

### Public Functions

#### `stake`
Stakes STX tokens for a specified duration.

**Parameters**:
- `amount` (uint): Amount to stake in microSTX (minimum 1,000,000)
- `duration` (uint): Staking duration in blocks (minimum 144)
- `auto-renew` (bool): Whether to automatically renew the stake

**Returns**: `(response bool uint)`

#### `unstake`
Withdraws staked STX after the lock period expires.

**Returns**: `(response uint uint)`

#### `extend-stake`
Extends the duration of an existing stake.

**Parameters**:
- `additional-duration` (uint): Additional blocks to extend the stake

**Returns**: `(response bool uint)`

#### `slash-staker` (Admin Only)
Penalizes a staker for bad behavior by reducing their stake and reputation.

**Parameters**:
- `staker` (principal): Address of the staker to slash
- `slash-amount` (uint): Amount to slash in microSTX
- `reason` (string-ascii 100): Reason for slashing

**Returns**: `(response bool uint)`

### Read-Only Functions

#### `get-stake-info`
Returns staking information for a given address.

**Parameters**:
- `staker` (principal): Address to query

**Returns**: `(optional stake-data)`

#### `get-reputation-score`
Returns the reputation score and related metrics for an address.

**Parameters**:
- `address` (principal): Address to query

**Returns**: `reputation-data`

#### `get-slash-history`
Returns slashing history for an address.

**Parameters**:
- `address` (principal): Address to query

**Returns**: `slash-data`

#### `is-stake-locked`
Checks if a stake is currently locked (cannot be withdrawn).

**Parameters**:
- `staker` (principal): Address to check

**Returns**: `bool`

#### `get-contract-stats`
Returns overall contract statistics.

**Returns**: Contract statistics including total staked amount, total stakers, and contract balance

#### `get-reputation-tier`
Returns the reputation tier classification for an address.

**Parameters**:
- `address` (principal): Address to classify

**Returns**: `(string-ascii 10)` - One of: "excellent", "good", "fair", "poor", "very-poor"

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contracts
```

3. Test contract functions:
```clarity
(contract-call? .StakingReliability get-contract-stats)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Security Notes

### Security Features

- **Access Control**: Administrative functions restricted to contract owner
- **Input Validation**: All user inputs validated against minimum requirements
- **Overflow Protection**: Safe arithmetic operations throughout the contract
- **State Consistency**: Atomic operations ensure consistent state updates

### Security Considerations

- **Smart Contract Risk**: This is experimental software; use at your own risk
- **Slashing Risk**: Staked funds can be slashed by contract administrators
- **Lock Period**: Staked funds are locked for the specified duration
- **Reputation Manipulation**: Reputation scores are public and algorithmic

### Audit Status

This contract has not undergone a formal security audit. Users should exercise caution and conduct their own security review before using in production.

### Best Practices

- Start with small stake amounts to test functionality
- Understand the slashing conditions before staking large amounts
- Monitor your reputation score and stake status regularly
- Keep track of unlock dates for your stakes

## Testing

Run the test suite:

```bash
npm test
```

Run tests with coverage:

```bash
npm run test:report
```

Watch mode for development:

```bash
npm run test:watch
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

ISC License

## Support

For questions, issues, or contributions, please open an issue in the repository.