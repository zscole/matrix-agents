#!/bin/bash
set -e

# Install Matrix bridge as a macOS LaunchAgent

MATRIX_DIR="${MATRIX_DIR:-$HOME/matrix-synapse}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ -z "$1" ] || [ -z "$2" ] || [ -z "$3" ] || [ -z "$4" ]; then
    echo "Usage: $0 <matrix-user> <matrix-password> <openclaw-url> <openclaw-token> [room-id]"
    echo ""
    echo "Example:"
    echo "  $0 @mybot:home.local MyPass123 http://localhost:18789 abc123"
    exit 1
fi

MATRIX_USER="$1"
MATRIX_PASS="$2"
OPENCLAW_URL="$3"
OPENCLAW_TOKEN="$4"
ROOM_ID="${5:-}"

PLIST_NAME="com.matrix-agents.bridge"
PLIST_PATH="$HOME/Library/LaunchAgents/$PLIST_NAME.plist"

# Build arguments
BRIDGE_ARGS="--user $MATRIX_USER --password $MATRIX_PASS --openclaw-url $OPENCLAW_URL --openclaw-token $OPENCLAW_TOKEN"
if [ -n "$ROOM_ID" ]; then
    BRIDGE_ARGS="$BRIDGE_ARGS --room $ROOM_ID"
fi

cat > "$PLIST_PATH" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$PLIST_NAME</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/python3</string>
        <string>$SCRIPT_DIR/bridge.py</string>
        <string>--user</string>
        <string>$MATRIX_USER</string>
        <string>--password</string>
        <string>$MATRIX_PASS</string>
        <string>--openclaw-url</string>
        <string>$OPENCLAW_URL</string>
        <string>--openclaw-token</string>
        <string>$OPENCLAW_TOKEN</string>
EOF

if [ -n "$ROOM_ID" ]; then
cat >> "$PLIST_PATH" << EOF
        <string>--room</string>
        <string>$ROOM_ID</string>
EOF
fi

cat >> "$PLIST_PATH" << EOF
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$HOME/.matrix-bridge.log</string>
    <key>StandardErrorPath</key>
    <string>$HOME/.matrix-bridge.log</string>
</dict>
</plist>
EOF

# Load the agent
launchctl unload "$PLIST_PATH" 2>/dev/null || true
launchctl load "$PLIST_PATH"

echo "LaunchAgent installed and started!"
echo "  Plist: $PLIST_PATH"
echo "  Logs: ~/.matrix-bridge.log"
echo ""
echo "Commands:"
echo "  Stop:    launchctl unload $PLIST_PATH"
echo "  Start:   launchctl load $PLIST_PATH"
echo "  Logs:    tail -f ~/.matrix-bridge.log"
