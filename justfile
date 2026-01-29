default:
    #!/usr/bin/env bash
    if ! command -v forge &> /dev/null; then
        echo "Foundry not found, installing..."
        curl -L https://foundry.paradigm.xyz | bash
        ~/.foundry/bin/foundryup
    fi
    forge install

# Deploy contract to mainnet or testnet
# Usage: just deploy <contract-name> <mainnet|testnet> [constructor-args...]
deploy contract-name network *args:
    #!/usr/bin/env bash
    set -e
    source .env 2>/dev/null || true

    # Check if devKey is set in cast wallet
    if ! cast wallet list | grep -q "devKey"; then
        echo "Error: devKey not found in cast wallet"
        echo "Run: cast wallet import devKey --interactive"
        exit 1
    fi

    # Check if BASESCAN_API_KEY is set
    if [ -z "$BASESCAN_API_KEY" ]; then
        echo "Error: BASESCAN_API_KEY environment variable not set in .env"
        exit 1
    fi

    # Set RPC URL based on network
    if [ "{{network}}" = "mainnet" ]; then
        rpc_url="https://base.org"
    elif [ "{{network}}" = "testnet" ]; then
        rpc_url="https://sepolia.base.org"
    else
        echo "Error: network must be 'mainnet' or 'testnet'"
        exit 1
    fi

    # Build command
    cmd="forge create {{contract-name}} --rpc-url $rpc_url --account devKey --broadcast --verify --etherscan-api-key $BASESCAN_API_KEY -vv"

    # Add constructor args if provided
    if [ -n "{{args}}" ]; then
        cmd="$cmd --constructor-args {{args}}"
    fi

    eval $cmd

# Run beacon update loop script and graph the results
simulate-updates:
    #!/usr/bin/env bash
    set -e

    # Check if beacon-grapher is built, build if not
    if [ ! -f "tools/beacon-grapher/target/release/beacon-grapher" ]; then
        # Check if Rust is installed
        if ! command -v cargo &> /dev/null; then
            echo "Error: Rust is not installed"
            echo "Install via: curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"
            exit 1
        fi
        echo "Building beacon-grapher..."
        cd tools/beacon-grapher && cargo build --release
        cd ../..
    fi

    # Run the beacon update loop script
    echo "Running beacon update loop script..."
    forge script BeaconUpdateLoop --rpc-url https://sepolia.base.org

    # Find and graph the latest run
    latest_run=$(find broadcast -name "run-latest.json" -path "*/BeaconUpdateLoop.s.sol/*" | head -1)
    if [ -n "$latest_run" ]; then
        echo "Graphing results from $latest_run..."
        ./tools/beacon-grapher/target/release/beacon-grapher "$latest_run"
    else
        echo "Warning: Could not find run-latest.json"
    fi
