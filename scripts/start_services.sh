#!/bin/bash
# Unified script to start all services and update database with Cloudflare tunnel URL
# This script starts systemd services and automatically updates the database

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Get script directory and project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$PROJECT_ROOT/.env.streaming"

echo -e "${BLUE}=== Starting Edge AI Services ===${NC}"
echo ""

# Check if services are installed
if ! systemctl list-unit-files | grep -q "face-recognition.service"; then
    echo -e "${RED}Error: Services not installed${NC}"
    echo "Run ./scripts/install_services.sh first"
    exit 1
fi

# Load database configuration
if [ -f "$ENV_FILE" ]; then
    set -a
    source "$ENV_FILE"
    set +a
else
    echo -e "${YELLOW}Warning: .env.streaming not found${NC}"
    echo "Database URL will not be updated automatically"
fi

# Start all services
echo -e "${GREEN}Starting services...${NC}"

sudo systemctl start face-recognition.service
echo "  ✓ Face recognition started"

sudo systemctl start mediamtx.service
echo "  ✓ MediaMTX started"

sudo systemctl start cloudflare-tunnel.service
echo "  ✓ Cloudflare tunnel started"

echo ""
echo -e "${GREEN}Waiting for Cloudflare tunnel to establish...${NC}"
sleep 8

# Extract tunnel URL from logs
TUNNEL_URL=""
for i in {1..10}; do
    TUNNEL_URL=$(sudo journalctl -u cloudflare-tunnel.service --since "30 seconds ago" | grep -oP 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -1)
    if [ ! -z "$TUNNEL_URL" ]; then
        break
    fi
    sleep 1
done

if [ -z "$TUNNEL_URL" ]; then
    echo -e "${RED}Error: Could not capture Cloudflare Tunnel URL${NC}"
    echo "Check logs with: sudo journalctl -u cloudflare-tunnel.service -n 50"
    exit 1
fi

# Save URL to file
echo "$TUNNEL_URL" > /tmp/cloudflare_tunnel_url.txt

# Build the full stream URL
CAMERA_PATH="${CAMERA_PATH:-cam_entrance}"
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
        CAMERA_ID="${CAMERA_ID:-1}"
        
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
            echo "  ./scripts/update_camera_stream_url.sh \"$TUNNEL_URL\""
        fi
    else
        echo -e "${YELLOW}Warning: psql not installed. Cannot update database automatically.${NC}"
        echo "Install with: sudo apt install postgresql-client"
        echo ""
        echo "Or update manually with:"
        echo "  ./scripts/update_camera_stream_url.sh \"$TUNNEL_URL\""
    fi
else
    echo -e "${YELLOW}Note: DATABASE_URL not configured in .env.streaming${NC}"
    echo "To enable automatic database updates, create .env.streaming with:"
    echo "  DATABASE_URL=postgresql://user:password@host:port/database"
    echo "  CAMERA_ID=1"
    echo "  CAMERA_PATH=cam_entrance"
    echo ""
    echo "Or update manually with:"
    echo "  ./scripts/update_camera_stream_url.sh \"$TUNNEL_URL\""
fi

echo ""
echo -e "${GREEN}Management commands:${NC}"
echo "  Check status:  sudo systemctl status face-recognition.service"
echo "  View logs:     sudo journalctl -u face-recognition.service -f"
echo "  Stop services: sudo systemctl stop face-recognition.service mediamtx.service cloudflare-tunnel.service"
echo ""
echo "Tunnel URL saved to: /tmp/cloudflare_tunnel_url.txt"
echo ""
