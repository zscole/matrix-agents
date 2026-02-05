#!/bin/bash
set -e

# Invite a user to a Matrix room

if [ -z "$1" ] || [ -z "$2" ]; then
    echo "Usage: $0 <room-name> <user-id>"
    echo "Example: $0 bot-coordination @mybot:home.local"
    exit 1
fi

ROOM_NAME="$1"
USER_ID="$2"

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
    echo "ERROR: Room not found. Run create-room.sh first"
    exit 1
fi
ROOM_ID=$(python3 -c "import json; print(json.load(open('$ROOM_FILE'))['room_id'])")

# Get access token from room creator (first user)
USER_FILE=$(ls "$MATRIX_DIR/users/"*.json 2>/dev/null | head -1)
ACCESS_TOKEN=$(python3 -c "import json; print(json.load(open('$USER_FILE'))['access_token'])")

echo "Inviting $USER_ID to $ROOM_NAME..."

RESPONSE=$(curl -s -X POST "$MATRIX_SERVER/_matrix/client/v3/rooms/$ROOM_ID/invite" \
    -H "Authorization: Bearer $ACCESS_TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"user_id\": \"$USER_ID\"}")

if [ -z "$RESPONSE" ] || [ "$RESPONSE" == "{}" ]; then
    echo "Invited successfully!"
else
    echo "Response: $RESPONSE"
fi
