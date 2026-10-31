default:
    #!/usr/bin/env bash
    if ! command -v forge &> /dev/null; then
        echo "Foundry not found, installing..."
        curl -L https://foundry.paradigm.xyz | bash
        ~/.foundry/bin/foundryup
    fi
    forge install

# Deploy contract to a chain
# Supported chains: base, base-sepolia, arbitrum, arbitrum-sepolia
# Usage: just deploy <contract-name> <chain> [constructor-args...] [--verify]
# Special: just deploy factories <chain> — deploys all factory contracts via script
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

    # Check if devKey is set in cast wallet
    if ! cast wallet list | grep -q "devKey"; then
        echo "Error: devKey not found in cast wallet"
        echo "Run: cast wallet import devKey --interactive"
        exit 1
    fi

    if [ "{{contract-name}}" = "factories" ]; then
        forge script script/DeployFactories.s.sol --rpc-url {{chain}} --account devKey --broadcast $verify_flag -vv
    else
        # Build command
        cmd=(forge create {{contract-name}} --rpc-url {{chain}} --account devKey --broadcast $verify_flag -vv)

        # Add constructor args if provided
        if [ ${#constructor_args[@]} -gt 0 ]; then
            cmd+=(--constructor-args "${constructor_args[@]}")
        fi

        "${cmd[@]}"
    fi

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
