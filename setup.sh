#!/bin/bash
set -e

# Matrix Agents - Synapse Setup Script
# Creates a local Matrix server for multi-agent coordination

MATRIX_DIR="${MATRIX_DIR:-$HOME/matrix-synapse}"
SERVER_NAME="${SERVER_NAME:-home.local}"
PORT="${PORT:-8008}"
SHARED_SECRET="matrix_agents_$(openssl rand -hex 8)"

echo "=== Matrix Agents Setup ==="
echo "Directory: $MATRIX_DIR"
echo "Server: $SERVER_NAME"
echo "Port: $PORT"
echo ""

# Check Docker
if ! command -v docker &> /dev/null; then
    echo "ERROR: Docker not found. Install Docker Desktop first."
    exit 1
fi

if ! docker info &> /dev/null; then
    echo "ERROR: Docker daemon not running. Start Docker Desktop and try again."
    exit 1
fi

# Create directory
mkdir -p "$MATRIX_DIR/data"

# Generate Synapse config
echo "Generating Synapse configuration..."
docker run -it --rm \
    -v "$MATRIX_DIR/data:/data" \
    -e SYNAPSE_SERVER_NAME="$SERVER_NAME" \
    -e SYNAPSE_REPORT_STATS=no \
    matrixdotorg/synapse:latest generate

# Customize config for local use
cat >> "$MATRIX_DIR/data/homeserver.yaml" << EOF

# Matrix Agents customizations
enable_registration: true
enable_registration_without_verification: true
registration_shared_secret: "$SHARED_SECRET"

# Disable rate limiting for bot traffic
rc_login:
  address:
    per_second: 100
    burst_count: 100
  account:
    per_second: 100
    burst_count: 100
rc_message:
  per_second: 100
  burst_count: 100
EOF

# Stop existing container if running
docker stop matrix-synapse 2>/dev/null || true
docker rm matrix-synapse 2>/dev/null || true

# Start Synapse
echo "Starting Synapse..."
docker run -d \
    --name matrix-synapse \
    --restart unless-stopped \
    -v "$MATRIX_DIR/data:/data" \
    -p "$PORT:8008" \
    matrixdotorg/synapse:latest

# Wait for startup
echo "Waiting for Synapse to start..."
sleep 5

# Test connection
for i in {1..10}; do
    if curl -s "http://localhost:$PORT/_matrix/client/versions" > /dev/null; then
        echo "Synapse is running!"
        break
    fi
    sleep 2
done

# Save config for other scripts
cat > "$MATRIX_DIR/matrix-agents.env" << EOF
MATRIX_SERVER=http://localhost:$PORT
SERVER_NAME=$SERVER_NAME
SHARED_SECRET=$SHARED_SECRET
MATRIX_DIR=$MATRIX_DIR
EOF

echo ""
echo "=== Setup Complete ==="
echo ""
echo "Server URL: http://localhost:$PORT"
echo "Server Name: $SERVER_NAME"
echo "Shared Secret: $SHARED_SECRET"
echo ""
echo "Config saved to: $MATRIX_DIR/matrix-agents.env"
echo ""
echo "Next steps:"
echo "  1. Create bot users:  ./create-user.sh mybot MyPassword123"
echo "  2. Create a room:     ./create-room.sh bot-coordination"
echo "  3. Start the bridge:  python3 bridge.py --help"
