#!/bin/bash
set -e

# Send a message to a Matrix room

if [ -z "$1" ]; then
    echo "Usage: $0 <message> [room-name]"
    echo "Example: $0 'Hello from the command line'"
    exit 1
fi

MESSAGE="$1"
ROOM_NAME="${2:-bot-coordination}"

# Load config
MATRIX_DIR="${MATRIX_DIR:-$HOME/matrix-synapse}"
if [ -f "$MATRIX_DIR/matrix-agents.env" ]; then
    source "$MATRIX_DIR/matrix-agents.env"
else
    echo "ERROR: Run setup.sh first"
    exit 1
fi

# Get room ID
ROOM_FILE="$MATRIX_DIR/rooms/$ROOM_NAME.json"
if [ ! -f "$ROOM_FILE" ]; then
    echo "ERROR: Room '$ROOM_NAME' not found"
    exit 1
fi
ROOM_ID=$(python3 -c "import json; print(json.load(open('$ROOM_FILE'))['room_id'])")

# Get access token (first user)
USER_FILE=$(ls "$MATRIX_DIR/users/"*.json 2>/dev/null | head -1)
if [ -z "$USER_FILE" ]; then
    echo "ERROR: No users found"
    exit 1
fi
ACCESS_TOKEN=$(python3 -c "import json; print(json.load(open('$USER_FILE'))['access_token'])")

# Send message
TXN_ID=$(date +%s%N)
RESPONSE=$(curl -s -X PUT "$MATRIX_SERVER/_matrix/client/v3/rooms/$ROOM_ID/send/m.room.message/$TXN_ID" \
    -H "Authorization: Bearer $ACCESS_TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"msgtype\": \"m.text\", \"body\": \"$MESSAGE\"}")

if echo "$RESPONSE" | grep -q "event_id"; then
    echo "Message sent!"
else
    echo "Error: $RESPONSE"
    exit 1
fi
