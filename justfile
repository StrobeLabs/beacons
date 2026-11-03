@default:
    forge install

# Supported chains: base, base-sepolia, arbitrum, arbitrum-sepolia. Extra arguments, such as --verify, go to forge script.
# Deploy the factories in script/DeployFactories.s.sol
deploy chain *args:
    #!/usr/bin/env bash
    set -e
    source .env 2>/dev/null || true

    if ! cast wallet list | grep -q "devKey"; then
        echo "Error: devKey not found in cast wallet"
        echo "Run: cast wallet import devKey --interactive"
        exit 1
    fi

    forge script script/DeployFactories.s.sol --rpc-url {{chain}} --account devKey --broadcast {{args}} -vv

FUZZ_SUITES := 'FuzzTest$'

# Build
@build:
    forge build

# Run the unit and integration suites
@test-unit-integration:
    forge test -vvv --no-match-contract '{{ FUZZ_SUITES }}'

# Run the fuzz suites
@test-fuzz:
    forge test -vvv --match-contract '{{ FUZZ_SUITES }}'

GLOBS_SOLIDITY := "{script,src,test}/**/*.sol"

# Run Solidity linting and all formatting checks
@full-check:
    just solhint-check
    just fmt-check
    just prettier-check

# Apply Solidity lint fixes and format project files
@full-write:
    just fmt-write
    just solhint-write
    just fmt-write
    just prettier-write

@solhint-check:
    bunx solhint --cache "{{ GLOBS_SOLIDITY }}"

@solhint-write:
    bun script/js/solhint-write.js --cache "{{ GLOBS_SOLIDITY }}"

@fmt-check:
    forge fmt --check src script test

@fmt-write:
    forge fmt src script test

@prettier-check:
    bunx prettier --check --cache --log-level warn .

@prettier-write:
    bunx prettier --write --cache --log-level warn .
