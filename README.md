# Beacons

## Usage

Ensure [just is installed](https://just.systems/man/en/packages.html).

#### Setup

```sh
just
bun install --frozen-lockfile
```

#### Deploy

1. Copy `.env.example` to `.env` and fill in the RPC URLs and `ETHERSCAN_API_KEY`.

2. Ensure a wallet is imported. This is the account that will deploy the contract.

```sh
cast wallet import devKey --interactive
```

3. Find the name of the contract you wish to deploy, and prepare constructor arguments if there are any.

Supported chains: `base`, `base-sepolia`, `arbitrum`, `arbitrum-sepolia`

```sh
just deploy <contract-name> <chain> [constructor-args...]

# Example:
just deploy BeaconRegistry base 0x123...
```

This will output graphs in `tools/beacon-grapher/output`.

#### Building, Testing, Formatting etc.

Use `forge build` and `forge test` for compilation and tests. `just full-check` runs Solidity linting, Solidity
formatting, and Prettier checks; `just full-write` applies their fixes. The pre-commit hook runs the same formatters and
Solidity lint fixes on staged files.
