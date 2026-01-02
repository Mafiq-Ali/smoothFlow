#!/bin/bash
# Script to start MediaMTX and Cloudflare Tunnel for live streaming
# This script runs both services in tmux and captures the Cloudflare tunnel URL

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
TMUX_SESSION="live_stream"
MEDIAMTX_PATH="${MEDIAMTX_PATH:-$(which mediamtx 2>/dev/null || echo $HOME/mediamtx)}"
MEDIAMTX_CONFIG="${MEDIAMTX_CONFIG:-$HOME/mediamtx.yml}"
CLOUDFLARE_PORT="${CLOUDFLARE_PORT:-8888}"
TUNNEL_URL_FILE="/tmp/cloudflare_tunnel_url.txt"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env.streaming"

# Load environment variables from .env.streaming if it exists
if [ -f "$ENV_FILE" ]; then
    set -a
    source "$ENV_FILE"
    set +a
fi

# Database configuration (can be overridden by .env.streaming)
DATABASE_URL="${DATABASE_URL:-}"
CAMERA_ID="${CAMERA_ID:-1}"
CAMERA_PATH="${CAMERA_PATH:-cam_entrance}"

echo -e "${GREEN}=== Live Streaming Service Setup ===${NC}"
echo ""

# Check if tmux is installed
if ! command -v tmux &> /dev/null; then
    echo -e "${RED}Error: tmux is not installed${NC}"
    echo "Install with: sudo apt install tmux"
    exit 1
fi

# Check if cloudflared is installed
if ! command -v cloudflared &> /dev/null; then
    echo -e "${RED}Error: cloudflared is not installed${NC}"
    echo "Install with: wget https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb"
    echo "              sudo dpkg -i cloudflared-linux-amd64.deb"
    exit 1
fi

# Check if MediaMTX exists
if [ ! -f "$MEDIAMTX_PATH" ]; then
    echo -e "${RED}Error: MediaMTX not found at $MEDIAMTX_PATH${NC}"
    echo "Set MEDIAMTX_PATH environment variable or install MediaMTX"
    exit 1
fi

# Check if MediaMTX config exists
if [ ! -f "$MEDIAMTX_CONFIG" ]; then
    echo -e "${YELLOW}Warning: MediaMTX config not found at $MEDIAMTX_CONFIG${NC}"
    echo "Make sure to create mediamtx.yml with your camera configuration"
fi

# Kill existing tmux session if it exists
if tmux has-session -t "$TMUX_SESSION" 2>/dev/null; then
    echo -e "${YELLOW}Killing existing tmux session: $TMUX_SESSION${NC}"
    tmux kill-session -t "$TMUX_SESSION"
    sleep 2
fi

# Create new tmux session with MediaMTX
echo -e "${GREEN}Starting MediaMTX in tmux...${NC}"
tmux new-session -d -s "$TMUX_SESSION" -n "mediamtx"
# Change to directory containing mediamtx.yml config file
tmux send-keys -t "$TMUX_SESSION:mediamtx" "cd $(dirname $MEDIAMTX_CONFIG)" C-m
tmux send-keys -t "$TMUX_SESSION:mediamtx" "$MEDIAMTX_PATH" C-m

# Wait for MediaMTX to start
echo "Waiting for MediaMTX to initialize..."
sleep 3

# Create new window for Cloudflare tunnel
echo -e "${GREEN}Starting Cloudflare Tunnel in tmux...${NC}"
tmux new-window -t "$TMUX_SESSION" -n "cloudflare"
tmux send-keys -t "$TMUX_SESSION:cloudflare" "cloudflared tunnel --url http://localhost:$CLOUDFLARE_PORT 2>&1 | tee /tmp/cloudflare_tunnel.log" C-m

# Wait for tunnel to establish and capture URL
echo "Waiting for Cloudflare Tunnel to establish..."
sleep 5

# Extract tunnel URL from logs
TUNNEL_URL=""
for i in {1..10}; do
    if [ -f /tmp/cloudflare_tunnel.log ]; then
        TUNNEL_URL=$(grep -oP 'https://[a-z0-9-]+\.trycloudflare\.com' /tmp/cloudflare_tunnel.log | head -1)
        if [ ! -z "$TUNNEL_URL" ]; then
            break
        fi
    fi
    sleep 1
done

if [ -z "$TUNNEL_URL" ]; then
    echo -e "${RED}Error: Could not capture Cloudflare Tunnel URL${NC}"
    echo "Check logs with: tmux attach -t $TMUX_SESSION"
    exit 1
fi

# Save URL to file
echo "$TUNNEL_URL" > "$TUNNEL_URL_FILE"

# Build the full stream URL
STREAM_URL="$TUNNEL_URL/$CAMERA_PATH/index.m3u8"

echo ""
echo -e "${GREEN}=== Services Started Successfully ===${NC}"
echo ""
echo -e "${GREEN}Cloudflare Tunnel URL:${NC} ${YELLOW}$TUNNEL_URL${NC}"
echo -e "${GREEN}Camera Stream URL:${NC} ${YELLOW}$STREAM_URL${NC}"
echo ""

# Update database if DATABASE_URL is configured
if [ ! -z "$DATABASE_URL" ]; then
    echo -e "${GREEN}Updating database with stream URL...${NC}"
    
    # Check if psql is available
    if command -v psql &> /dev/null; then
        # Update the camera stream URL in the database
        UPDATE_RESULT=$(PGPASSWORD="" psql "$DATABASE_URL" -t -c "
            UPDATE cameras 
            SET stream_url = '$STREAM_URL' 
            WHERE id = $CAMERA_ID
            RETURNING id, name, stream_url;
        " 2>&1)
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}Database updated successfully!${NC}"
            echo "  Camera ID: $CAMERA_ID"
            echo "  Stream URL: $STREAM_URL"
        else
            echo -e "${RED}Failed to update database:${NC}"
            echo "$UPDATE_RESULT"
            echo ""
            echo "You can manually update with:"
            echo "  UPDATE cameras SET stream_url = '$STREAM_URL' WHERE id = $CAMERA_ID;"
        fi
    else
        echo -e "${YELLOW}Warning: psql not installed. Cannot update database automatically.${NC}"
        echo "Install with: sudo apt install postgresql-client"
        echo ""
        echo "Manual SQL to run:"
        echo "  UPDATE cameras SET stream_url = '$STREAM_URL' WHERE id = $CAMERA_ID;"
    fi
else
    echo -e "${YELLOW}Note: DATABASE_URL not configured in .env.streaming${NC}"
    echo "To enable automatic database updates, create .env.streaming with:"
    echo "  DATABASE_URL=postgresql://user:password@host:port/database"
    echo "  CAMERA_ID=1"
    echo "  CAMERA_PATH=cam_entrance"
fi

echo ""
echo -e "${GREEN}Management commands:${NC}"
echo "  Attach to tmux session:  tmux attach -t $TMUX_SESSION"
echo "  Switch windows:          Ctrl+B then 0 (MediaMTX) or 1 (Cloudflare)"
echo "  Detach from tmux:        Ctrl+B then D"
echo "  Stop services:           tmux kill-session -t $TMUX_SESSION"
echo ""
echo "Tunnel URL saved to: $TUNNEL_URL_FILE"
echo ""
