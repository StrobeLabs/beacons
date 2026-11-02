# Beacons

Use the `justfile` for local commands, `foundry.toml` for compiler and formatter settings, and
`.github/workflows/ci.yaml` for the checks required on pull requests.

## Contracts

- Preserve published `src/` paths. Other contracts import Beacons files directly.
- Use the GPL-3.0-or-later SPDX header and the exact Solidity version configured in `foundry.toml`.
- Group production imports by dependency, then by local interface, library, and contract. Sort paths within each group.
- Document public and external functions with NatSpec. Put shared behavior on the interface and use `@inheritdoc` on
  implementations. Specify the units, what each timestamp records, and who must bind each component.

## Tests

- Put tests for one component in `test/unit/`. Use `test/integration/` when real contracts work together. For example,
  test that a beacon created by a factory accepts updates only from its configured keeper.
- Forge fuzzes any test function that takes inputs. Put these tests in `test/fuzz/` and use the `.fuzz.t.sol` file
  suffix. End each suite's contract name with `FuzzTest` so CI includes it in the fuzz step.
- Put reusable test doubles in `test/mocks/` and shared test setup in `test/utils/`. Keep fixtures free of test
  functions. Inherit `test/BaseTest.sol` for the shared constants, accounts and helpers such as `signMeasurement` and
  `toArray`. Declare test helpers and constants inside a contract, not at file level. When a test checks who can sign or
  call a contract, show the signer and the binding in the test.
- When testing an event, check its arguments and which contract emitted it.
