#!/usr/bin/env python3
"""
Matrix-to-OpenClaw Bridge

Polls a Matrix room for new messages and forwards them to OpenClaw as wake events.
Your OpenClaw agent receives the messages and can respond via the Matrix API.
"""

import argparse
import json
import os
import sys
import time
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import URLError, HTTPError
from urllib.parse import urlencode

DEFAULT_POLL_INTERVAL = 2  # seconds
SINCE_FILE = Path.home() / ".matrix-bridge-since"


def matrix_request(server: str, endpoint: str, token: str = None, method: str = "GET", data: dict = None):
    """Make a request to the Matrix API."""
    url = f"{server}/_matrix/client/v3{endpoint}"
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    
    body = json.dumps(data).encode() if data else None
    req = Request(url, data=body, headers=headers, method=method)
    
    try:
        with urlopen(req, timeout=30) as resp:
            return json.loads(resp.read().decode())
    except HTTPError as e:
        error_body = e.read().decode()
        raise Exception(f"Matrix API error {e.code}: {error_body}")


def matrix_login(server: str, user: str, password: str) -> str:
    """Login to Matrix and return access token."""
    # Extract localpart from full user ID if needed
    localpart = user.split(":")[0].lstrip("@") if ":" in user else user
    
    data = {
        "type": "m.login.password",
        "user": localpart,
        "password": password
    }
    result = matrix_request(server, "/login", method="POST", data=data)
    return result["access_token"]


def openclaw_wake(url: str, token: str, text: str):
    """Send a wake event to OpenClaw."""
    wake_url = f"{url.rstrip('/')}/api/wake"
    headers = {
        "Content-Type": "application/json",
        "Authorization": f"Bearer {token}"
    }
    data = json.dumps({"text": text}).encode()
    req = Request(wake_url, data=data, headers=headers, method="POST")
    
    try:
        with urlopen(req, timeout=10) as resp:
            return resp.status == 200
    except Exception as e:
        print(f"Wake failed: {e}", file=sys.stderr)
        return False


def get_since_token() -> str:
    """Load the since token from disk."""
    if SINCE_FILE.exists():
        return SINCE_FILE.read_text().strip()
    return None


def save_since_token(token: str):
    """Save the since token to disk."""
    SINCE_FILE.write_text(token)


def poll_messages(server: str, token: str, room_id: str, since: str = None):
    """Poll for new messages in a room."""
    params = {"dir": "f", "limit": "50"}
    if since:
        params["from"] = since
    
    endpoint = f"/rooms/{room_id}/messages?{urlencode(params)}"
    result = matrix_request(server, endpoint, token)
    
    messages = []
    for event in result.get("chunk", []):
        if event.get("type") == "m.room.message":
            sender = event.get("sender", "unknown")
            body = event.get("content", {}).get("body", "")
            if body:
                messages.append((sender, body))
    
    return messages, result.get("end")


def sync_once(server: str, token: str, since: str = None, timeout: int = 30000):
    """Do a single /sync call."""
    params = {"timeout": str(timeout)}
    if since:
        params["since"] = since
    # Only get room messages, skip presence/typing
    params["filter"] = json.dumps({
        "presence": {"types": []},
        "room": {
            "ephemeral": {"types": []},
            "state": {"types": []},
            "timeline": {"types": ["m.room.message"]}
        }
    })
    
    endpoint = f"/sync?{urlencode(params)}"
    return matrix_request(server, endpoint, token)


def run_bridge(args):
    """Main bridge loop."""
    print(f"Matrix Bridge starting...")
    print(f"  Server: {args.server}")
    print(f"  User: {args.user}")
    print(f"  Room: {args.room}")
    print(f"  OpenClaw: {args.openclaw_url}")
    print()
    
    # Login
    print("Logging in to Matrix...")
    token = matrix_login(args.server, args.user, args.password)
    print(f"  Logged in as {args.user}")
    
    # Get initial sync token
    since = get_since_token()
    if not since:
        print("  Getting initial sync token...")
        result = sync_once(args.server, token, timeout=0)
        since = result.get("next_batch")
        save_since_token(since)
    
    print(f"  Since token: {since[:20]}...")
    print()
    print("Polling for messages... (Ctrl+C to stop)")
    print()
    
    # Main loop
    while True:
        try:
            result = sync_once(args.server, token, since, timeout=30000)
            since = result.get("next_batch", since)
            save_since_token(since)
            
            # Process room messages
            rooms = result.get("rooms", {}).get("join", {})
            for room_id, room_data in rooms.items():
                if args.room and room_id != args.room:
                    continue
                
                events = room_data.get("timeline", {}).get("events", [])
                for event in events:
                    if event.get("type") != "m.room.message":
                        continue
                    
                    sender = event.get("sender", "unknown")
                    body = event.get("content", {}).get("body", "")
                    
                    # Skip own messages
                    if args.user in sender:
                        continue
                    
                    if not body:
                        continue
                    
                    # Format and forward
                    wake_text = f"[MATRIX] {sender}: {body}"
                    print(f"  -> {wake_text[:80]}{'...' if len(wake_text) > 80 else ''}")
                    
                    if openclaw_wake(args.openclaw_url, args.openclaw_token, wake_text):
                        print(f"     Forwarded to OpenClaw")
                    else:
                        print(f"     Failed to forward")
            
        except KeyboardInterrupt:
            print("\nShutting down...")
            break
        except Exception as e:
            print(f"Error: {e}", file=sys.stderr)
            time.sleep(5)


def main():
    parser = argparse.ArgumentParser(description="Matrix-to-OpenClaw bridge")
    parser.add_argument("--server", default="http://localhost:8008", help="Matrix server URL")
    parser.add_argument("--user", required=True, help="Matrix user ID (@user:server)")
    parser.add_argument("--password", required=True, help="Matrix password")
    parser.add_argument("--room", help="Room ID to monitor (optional, monitors all if not set)")
    parser.add_argument("--openclaw-url", required=True, help="OpenClaw gateway URL")
    parser.add_argument("--openclaw-token", required=True, help="OpenClaw gateway token")
    
    args = parser.parse_args()
    run_bridge(args)


if __name__ == "__main__":
    main()
