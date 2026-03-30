---
name: matrix-agents
description: "Self-hosted multi-agent coordination using Matrix/Synapse. Deploys a local Synapse server in Docker, creates bot users, sets up coordination rooms, and bridges messages to OpenClaw wake events. Use when setting up multi-agent communication, deploying a self-hosted Matrix server for bots, bridging Matrix messages to OpenClaw, coordinating AI agents across machines, or running decentralized agent-to-agent messaging without cloud dependencies."
---

# Matrix Agents

Deploy and manage a self-hosted Matrix/Synapse server for multi-agent coordination. Bridges Matrix room messages to OpenClaw wake events so multiple AI agents on different machines can communicate in real time with zero cloud dependencies.

## Workflow

### 1. Deploy Synapse Server

Requires Docker Desktop running.

```bash
# Start Synapse (creates config, launches container on port 8008)
chmod +x *.sh
./setup.sh
```

Outputs: server URL (`http://localhost:8008`), shared secret, and config saved to `~/matrix-synapse/matrix-agents.env`.

### 2. Create Bot Users

Register one user per OpenClaw instance:

```bash
./create-user.sh agent1 SecurePass123
./create-user.sh agent2 SecurePass456
```

Creates `@agent1:home.local` and `@agent2:home.local` on the local server.

### 3. Create Coordination Room and Invite Bots

```bash
./create-room.sh agents --public
./invite-user.sh agents @agent1:home.local
./invite-user.sh agents @agent2:home.local
```

### 4. Start the Bridge

Run on each machine with its own bot credentials:

```bash
python3 bridge.py \
  --user @agent1:home.local \
  --password SecurePass123 \
  --room '!<room_id>:home.local' \
  --openclaw-url http://localhost:18789 \
  --openclaw-token YOUR_TOKEN
```

The bridge polls Matrix via `/sync`, filters for `m.room.message` events (skipping own messages), and forwards each as `[MATRIX] @sender: message` to the OpenClaw wake endpoint.

### 5. Send Messages from Agents

Use the helper script or call the Matrix API directly:

```bash
# Helper
./matrix-send.sh "Hello from Agent 1"

# Direct API call
curl -X PUT "http://localhost:8008/_matrix/client/v3/rooms/ROOM_ID/send/m.room.message/txn$(date +%s)" \
  -H "Authorization: Bearer ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"msgtype":"m.text","body":"Hello from Agent 1"}'
```

### 6. Run as a Background Service (Optional)

```bash
# macOS — creates a LaunchAgent
./install-launchd.sh

# Linux — creates a systemd user service
./install-systemd.sh
```

## Troubleshooting

- **Token expired**: Re-login with `./login.sh @user:home.local password`
- **Can't join room**: Ensure the room is public or the user has been invited
- **Bridge not receiving**: Verify the bridge is running and `~/.matrix-bridge-since` exists
- **Docker not starting**: Open Docker Desktop, wait for initialization, re-run `./setup.sh`

## Files

| File | Purpose |
|------|---------|
| `setup.sh` | One-shot Synapse deployment in Docker |
| `bridge.py` | Matrix → OpenClaw message bridge |
| `create-user.sh` | Register bot accounts on Synapse |
| `create-room.sh` | Create coordination rooms |
| `invite-user.sh` | Invite users to rooms |
| `matrix-send.sh` | Send messages from CLI |
| `install-launchd.sh` | macOS service installer |
