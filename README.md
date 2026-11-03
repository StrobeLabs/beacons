# Beacons

Beacons publish an index and its update timestamp. Each beacon also exposes a time-weighted average of the index it
tracks.

## Usage

Install [Foundry](https://getfoundry.sh/) and [just](https://just.systems/man/en/packages.html), then run `just` to
install dependencies.

For linting and Git hooks, install Node.js 24 and [Bun](https://bun.com/) 1.4.2, then run
`bun install --frozen-lockfile`.

### Build and test

```shell
forge build
just test-unit-integration   # unit and integration tests
just test-fuzz               # fuzz tests
```

### Lint and format

```shell
just full-check
just full-write
```

### Deploy

To deploy the factories in `script/DeployFactories.s.sol`, copy `.env.example` to `.env` and set the RPC URLs, plus
`ETHERSCAN_API_KEY` for `--verify`. Import the deployer into the Cast keystore as `devKey`, then pass `base`,
`base-sepolia`, `arbitrum`, or `arbitrum-sepolia` to `just deploy`, which broadcasts the deployment.

```shell
cast wallet import devKey --interactive
just deploy base-sepolia --verify $ETHERSCAN_API_KEY
```
