# Beacons

Beacons publish an index and its update timestamp. Each beacon also exposes a time-weighted average of the index it
tracks.

## Set up

Install [just](https://just.systems/man/en/packages.html) and Bun 1.4.2. Run these commands from the repository root to
select the Foundry release in `.foundry-version`, fetch the Solidity dependencies, and install the development tools.

```sh
just
bun install --frozen-lockfile
```

## Build and test

Run `forge build` to compile the contracts and `forge test` to run the tests. Run `just full-check` to check Solidity
with Solhint and Forge, and other project files with Prettier. Use `just full-write` to apply fixes. The pre-commit hook
formats staged files and applies Solidity lint fixes.

To reproduce a CI test step locally, run its recipe with the CI profile.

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
arguments to `just deploy`. This command broadcasts the deployment. To deploy the registry on Base Sepolia, set
`OWNER_ADDRESS` to the initial registry owner's address and run the command below.

```sh
just deploy BeaconRegistry base-sepolia "$OWNER_ADDRESS"
```

Use `just deploy factories <chain>` to deploy the factories listed in `script/DeployFactories.s.sol`. To deploy a
bundled factory such as `IdentityFactory`, pass its contract name to `just deploy`.
