#!/bin/bash
set -e

# Create a Matrix room for bot coordination

if [ -z "$1" ]; then
    echo "Usage: $0 <room-name> [--public]"
    echo "Example: $0 bot-coordination"
    exit 1
fi

ROOM_NAME="$1"
VISIBILITY="${2:---private}"

# Load config
MATRIX_DIR="${MATRIX_DIR:-$HOME/matrix-synapse}"
if [ -f "$MATRIX_DIR/matrix-agents.env" ]; then
    source "$MATRIX_DIR/matrix-agents.env"
else
    echo "ERROR: Run setup.sh first"
    exit 1
fi

# Need an access token - use first available user
USER_FILE=$(ls "$MATRIX_DIR/users/"*.json 2>/dev/null | head -1)
if [ -z "$USER_FILE" ]; then
    echo "ERROR: No users found. Run create-user.sh first"
    exit 1
fi

ACCESS_TOKEN=$(python3 -c "import json; print(json.load(open('$USER_FILE'))['access_token'])")

IS_PUBLIC="false"
PRESET="private_chat"
if [ "$VISIBILITY" == "--public" ]; then
    IS_PUBLIC="true"
    PRESET="public_chat"
fi

echo "Creating room: $ROOM_NAME..."

RESPONSE=$(curl -s -X POST "$MATRIX_SERVER/_matrix/client/v3/createRoom" \
    -H "Authorization: Bearer $ACCESS_TOKEN" \
    -H "Content-Type: application/json" \
    -d "{
        \"name\": \"$ROOM_NAME\",
        \"room_alias_name\": \"$ROOM_NAME\",
        \"preset\": \"$PRESET\",
        \"visibility\": \"$([ "$IS_PUBLIC" == "true" ] && echo "public" || echo "private")\"
    }")

if echo "$RESPONSE" | grep -q "room_id"; then
    ROOM_ID=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['room_id'])")
    
    echo ""
    echo "=== Room Created ==="
    echo "Room ID: $ROOM_ID"
    echo "Alias: #$ROOM_NAME:$SERVER_NAME"
    echo ""
    
    # Save room info
    mkdir -p "$MATRIX_DIR/rooms"
    cat > "$MATRIX_DIR/rooms/$ROOM_NAME.json" << EOF
{
    "room_id": "$ROOM_ID",
    "alias": "#$ROOM_NAME:$SERVER_NAME",
    "name": "$ROOM_NAME"
}
EOF
    echo "Room info saved to: $MATRIX_DIR/rooms/$ROOM_NAME.json"
else
    echo "ERROR: $RESPONSE"
    exit 1
fi
