default:
    #!/usr/bin/env bash
    set -euo pipefail
    version=$(cat .foundry-version)
    if ! forge --version 2>/dev/null | grep -Fxq "forge Version: ${version#v}"; then
        export PATH="${FOUNDRY_DIR:-$HOME/.foundry}/bin:$PATH"
        if ! command -v foundryup >/dev/null; then
            curl -fsSL https://foundry.paradigm.xyz | bash
        fi
        foundryup --install "$version"
    fi
    forge install

# Deploy a contract with its constructor arguments, or pass "factories" to run DeployFactories.
# Supported chains: base, base-sepolia, arbitrum, arbitrum-sepolia. Pass --verify to verify the deployment.
deploy contract-name chain *args:
    #!/usr/bin/env bash
    set -e
    source .env 2>/dev/null || true

    verify_flag=""
    constructor_args=()
    for arg in {{args}}; do
        if [ "$arg" = "--verify" ]; then
            verify_flag="--verify"
        else
            constructor_args+=("$arg")
        fi
    done

    if ! cast wallet list | grep -q "devKey"; then
        echo "Error: devKey not found in cast wallet"
        echo "Run: cast wallet import devKey --interactive"
        exit 1
    fi

    if [ "{{contract-name}}" = "factories" ]; then
        forge script script/DeployFactories.s.sol --rpc-url {{chain}} --account devKey --broadcast $verify_flag -vv
    else
        cmd=(forge create {{contract-name}} --rpc-url {{chain}} --account devKey --broadcast $verify_flag -vv)

        if [ ${#constructor_args[@]} -gt 0 ]; then
            cmd+=(--constructor-args "${constructor_args[@]}")
        fi

        "${cmd[@]}"
    fi

FUZZ_SUITES := 'FuzzTest$'

# Run the deterministic unit and integration suites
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
