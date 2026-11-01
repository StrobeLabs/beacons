# Beacons

Use the `justfile` for local commands, `foundry.toml` for compiler and formatter settings, and
`.github/workflows/ci.yaml` for the checks required on pull requests.

## Contracts

- Consumers import contracts directly from the published `src/` tree. Treat those paths as part of the package API.
- Use the GPL-3.0-or-later SPDX header and the exact Solidity version configured in `foundry.toml`.
- Group production imports by dependency, then by local interface, library, and contract. Sort paths within each group.
- Document public and external functions with NatSpec. Put shared behavior on the interface and use `@inheritdoc` on
  implementations. Document units, timestamp semantics, and binding requirements where callers rely on them.

## Tests

- Put single-component behavior in `test/unit/`. Use `test/integration/` for interactions between real contracts, such
  as a factory creating a beacon and the new beacon enforcing its keeper.
- Put parameterized tests in `test/fuzz/`, in `*.fuzz.t.sol` files with contract names ending in `FuzzTest`. CI selects
  the fuzz suite by contract name. Forge fuzzes any test function with inputs, whatever its name.
- Put reusable test doubles in `test/mocks/` and shared test setup in `test/utils/`. Keep fixtures free of test
  functions. Set the signer and bind each caller explicitly in tests where their identities affect the assertion.
- Check event payloads and the emitting address when the event is part of the behavior under test.
