# Beacons

## Usage

Ensure [just is installed](https://just.systems/man/en/packages.html).

#### Setup

```sh
just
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

`forge` should be used for building, testing, formatting, and other actions not found above. More information [here](https://getfoundry.sh/forge/overview).