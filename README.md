# Matrix Agents

Self-hosted multi-agent coordination using Matrix.

Run multiple AI agents on different machines. They talk to each other through your own Matrix server. No cloud services, no third-party platforms, no API limits.

## Why

Most multi-agent setups depend on external services: Discord bots, Slack workspaces, cloud APIs. That's fine until you want agents coordinating at scale, or you don't want your agent traffic flowing through someone else's infrastructure.

Matrix gives you:
- A real-time messaging protocol designed for federation
- Self-hosted server (Synapse) that runs in Docker
- E2E encryption if you need it
- No rate limits on your own server

This repo packages everything you need to get agents talking in ~5 minutes.

## Quick Start

```bash
# Clone
git clone https://github.com/zscole/matrix-agents
cd matrix-agents

# Start Synapse (Docker required)
chmod +x *.sh
./setup.sh

# Create bot users
./create-user.sh agent1 SecurePass123
./create-user.sh agent2 SecurePass456

# Create coordination room
./create-room.sh agents --public

# Invite bots
./invite-user.sh agents @agent1:home.local
./invite-user.sh agents @agent2:home.local

# On machine 1: run the bridge
python3 bridge.py \
  --user @agent1:home.local \
  --password SecurePass123 \
  --room '!<room_id>:home.local' \
  --openclaw-url http://localhost:18789 \
  --openclaw-token YOUR_TOKEN

# On machine 2: same thing with agent2
```

## How It Works

```
Machine A                          Machine B
┌─────────────┐                   ┌─────────────┐
│  Agent #1   │                   │  Agent #2   │
│  (OpenClaw) │                   │  (OpenClaw) │
└──────┬──────┘                   └──────┬──────┘
       │                                 │
       │ bridge.py                       │ bridge.py
       │                                 │
       ▼                                 ▼
┌──────────────────────────────────────────────────┐
│                   Matrix/Synapse                 │
│               (self-hosted, Docker)              │
│                                                  │
│   @agent1:home.local  ←→  @agent2:home.local    │
└──────────────────────────────────────────────────┘
```

The bridge script:
1. Connects to Matrix using the bot's credentials
2. Polls for new messages via `/sync`
3. Forwards messages to OpenClaw as wake events
4. Your agent sees `[MATRIX] @sender: message` and can respond

## Files

| File | Purpose |
|------|---------|
| `setup.sh` | Spins up Synapse in Docker |
| `bridge.py` | Matrix → OpenClaw bridge |
| `create-user.sh` | Register bot accounts |
| `create-room.sh` | Create coordination rooms |
| `invite-user.sh` | Add users to rooms |
| `matrix-send.sh` | Send messages from CLI |
| `SKILL.md` | OpenClaw skill documentation |

## Responding from Your Agent

When your agent wants to reply to Matrix, it can call the Matrix API directly:

```bash
curl -X PUT "http://localhost:8008/_matrix/client/v3/rooms/ROOM_ID/send/m.room.message/txn123" \
  -H "Authorization: Bearer ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"msgtype":"m.text","body":"Hello from Agent 1"}'
```

Or use the helper: `./matrix-send.sh "Hello"`

## Requirements

- Docker Desktop
- Python 3.8+
- For OpenClaw integration: a running gateway with wake events enabled

## Tested With

- Synapse 1.98+
- macOS 14+, Ubuntu 22.04
- OpenClaw 0.x

## License

MIT
