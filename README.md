# Beacons

Beacons publish an index and its update timestamp. Each beacon also exposes a time-weighted average of the index it
tracks.

## Set up

Install [just](https://just.systems/man/en/packages.html) and Bun 1.4.2. From the repository root, run `just` to select
the pinned Foundry release and fetch Solidity dependencies. Bun installs the lint and formatting tools.

```sh
just
bun install --frozen-lockfile
```

## Build and test

`forge build` compiles the contracts. `forge test` runs the test suite.

Use `just full-check` to run Solhint, Forge formatting checks, and Prettier. Use `just full-write` to apply their fixes.
The pre-commit hook formats staged files and applies Solidity lint fixes.

Run either CI test group locally with the same fuzz settings.

```sh
FOUNDRY_PROFILE=ci just test-unit-integration
FOUNDRY_PROFILE=ci just test-fuzz
```

## Deploy

Copy `.env.example` to `.env` and set the RPC URL for your chain. Set `ETHERSCAN_API_KEY` if you use `--verify`. Import
the deployer into the Cast keystore under the name `devKey`.

```sh
cast wallet import devKey --interactive
```

Choose `base`, `base-sepolia`, `arbitrum`, or `arbitrum-sepolia`. Pass the contract name, chain, and constructor
arguments to `just deploy`, which broadcasts the deployment. This example deploys the registry on Base Sepolia. Set
`OWNER_ADDRESS` to the registry owner's address first.

```sh
just deploy BeaconRegistry base-sepolia "$OWNER_ADDRESS"
```

Use `just deploy factories <chain>` to deploy the factories listed in `script/DeployFactories.s.sol`. To deploy a
bundled factory such as `IdentityFactory`, pass its contract name to `just deploy`.
