#!/bin/bash
set -e

# Create a Matrix user using the shared secret registration API

if [ -z "$1" ] || [ -z "$2" ]; then
    echo "Usage: $0 <username> <password> [--admin]"
    echo "Example: $0 mybot MyPassword123"
    exit 1
fi

USERNAME="$1"
PASSWORD="$2"
ADMIN="${3:---no-admin}"

# Load config
MATRIX_DIR="${MATRIX_DIR:-$HOME/matrix-synapse}"
if [ -f "$MATRIX_DIR/matrix-agents.env" ]; then
    source "$MATRIX_DIR/matrix-agents.env"
else
    echo "ERROR: Run setup.sh first"
    exit 1
fi

IS_ADMIN="false"
if [ "$ADMIN" == "--admin" ]; then
    IS_ADMIN="true"
fi

echo "Creating user @$USERNAME:$SERVER_NAME..."

# Get nonce
NONCE=$(curl -s "$MATRIX_SERVER/_synapse/admin/v1/register" | python3 -c "import sys,json; print(json.load(sys.stdin)['nonce'])")

# Generate HMAC
MAC=$(python3 -c "
import hmac, hashlib
nonce = '$NONCE'
user = '$USERNAME'
password = '$PASSWORD'
admin = 'admin' if $IS_ADMIN == 'true' else 'notadmin'
secret = '$SHARED_SECRET'

msg = nonce + '\x00' + user + '\x00' + password + '\x00' + admin
print(hmac.new(secret.encode(), msg.encode(), hashlib.sha1).hexdigest())
")

# Register
RESPONSE=$(curl -s -X POST "$MATRIX_SERVER/_synapse/admin/v1/register" \
    -H "Content-Type: application/json" \
    -d "{
        \"nonce\": \"$NONCE\",
        \"username\": \"$USERNAME\",
        \"password\": \"$PASSWORD\",
        \"admin\": $IS_ADMIN,
        \"mac\": \"$MAC\"
    }")

# Check result
if echo "$RESPONSE" | grep -q "access_token"; then
    USER_ID=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['user_id'])")
    ACCESS_TOKEN=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")
    
    echo ""
    echo "=== User Created ==="
    echo "User ID: $USER_ID"
    echo "Access Token: $ACCESS_TOKEN"
    echo ""
    
    # Save credentials
    mkdir -p "$MATRIX_DIR/users"
    cat > "$MATRIX_DIR/users/$USERNAME.json" << EOF
{
    "user_id": "$USER_ID",
    "password": "$PASSWORD",
    "access_token": "$ACCESS_TOKEN",
    "server": "$MATRIX_SERVER"
}
EOF
    echo "Credentials saved to: $MATRIX_DIR/users/$USERNAME.json"
else
    echo "ERROR: $RESPONSE"
    exit 1
fi
