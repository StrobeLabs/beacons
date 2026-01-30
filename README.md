# Beacons

## Usage

Ensure [just is installed](https://just.systems/man/en/packages.html).

#### Setup

```sh
just
```

#### Deploy

1. Ensure an `.env` contain a `BASESCAN_API_KEY` from [BaseScan](https://basescan.org/).

2. Ensure a wallet is imported. This is the account that will deploy the contract.

```sh
cast wallet import devKey --interactive
```

3. Find the name of the contract you wish to deploy, and prepare constructor arguments if there are any.

```sh
just deploy <contract-name> <mainnet|testnet> [constructor-args...]
# for example: just deploy BeaconRegistry testnet 0x123...
```

#### Simulate Updates

```sh
just simulate-updates
```

This will output graphs in `tools/beacon-grapher/output`.

#### Building, Testing, Formatting etc.

`forge` should be uses for building, testing, formatting, and other actions not found above. More information [here](https://getfoundry.sh/forge/overview).