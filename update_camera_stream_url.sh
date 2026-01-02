#!/bin/bash
# Script to update camera stream URLs in the database with Cloudflare tunnel URL
# Usage: ./update_camera_stream_url.sh <tunnel-url>

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if tunnel URL is provided
if [ -z "$1" ]; then
    # Try to read from saved file
    TUNNEL_URL_FILE="/tmp/cloudflare_tunnel_url.txt"
    if [ -f "$TUNNEL_URL_FILE" ]; then
        TUNNEL_URL=$(cat "$TUNNEL_URL_FILE")
        echo -e "${GREEN}Using saved tunnel URL: $TUNNEL_URL${NC}"
    else
        echo -e "${RED}Error: No tunnel URL provided${NC}"
        echo "Usage: $0 <tunnel-url>"
        echo "Example: $0 https://abc123.trycloudflare.com"
        exit 1
    fi
else
    TUNNEL_URL="$1"
fi

# Validate URL format
if [[ ! "$TUNNEL_URL" =~ ^https://[a-z0-9-]+\.trycloudflare\.com$ ]]; then
    echo -e "${RED}Error: Invalid Cloudflare tunnel URL format${NC}"
    echo "Expected format: https://xxx-xxx-xxx-xxx.trycloudflare.com"
    exit 1
fi

echo -e "${GREEN}=== Update Camera Stream URLs ===${NC}"
echo ""
echo "Tunnel URL: $TUNNEL_URL"
echo ""

# Load server configuration
SERVER_DIR="$(dirname "$0")/server"
if [ ! -f "$SERVER_DIR/.env" ]; then
    echo -e "${RED}Error: Server .env file not found at $SERVER_DIR/.env${NC}"
    echo "Make sure you're running this from the project root"
    exit 1
fi

# Source the .env file to get DATABASE_URL
set -a
source "$SERVER_DIR/.env"
set +a

if [ -z "$DATABASE_URL" ]; then
    echo -e "${RED}Error: DATABASE_URL not found in .env${NC}"
    exit 1
fi

echo -e "${YELLOW}This script will update camera stream URLs in the database.${NC}"
echo "It will replace the base URL for all camera streams with: $TUNNEL_URL"
echo ""
read -p "Continue? (y/n) " -n 1 -r
echo ""

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Aborted."
    exit 0
fi

# Create SQL update script
SQL_SCRIPT=$(cat <<EOF
-- Update camera stream URLs with new Cloudflare tunnel URL
UPDATE cameras 
SET stream_url = REPLACE(
    stream_url, 
    SUBSTRING(stream_url FROM 'https://[^/]+'),
    '$TUNNEL_URL'
)
WHERE stream_url IS NOT NULL 
  AND stream_url LIKE 'https://%';

-- Show updated cameras
SELECT id, name, stream_url FROM cameras WHERE stream_url IS NOT NULL;
EOF
)

# Execute SQL using psql
echo ""
echo -e "${GREEN}Updating database...${NC}"
echo "$SQL_SCRIPT" | psql "$DATABASE_URL"

if [ $? -eq 0 ]; then
    echo ""
    echo -e "${GREEN}Camera stream URLs updated successfully!${NC}"
    echo ""
    echo "Updated URLs will be in format:"
    echo "  $TUNNEL_URL/cam_entrance/index.m3u8"
    echo "  $TUNNEL_URL/cam_exit/index.m3u8"
    echo ""
else
    echo -e "${RED}Error updating database${NC}"
    exit 1
fi
