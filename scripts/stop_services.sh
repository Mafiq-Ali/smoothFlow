#!/bin/bash
# Script to stop all Edge AI services

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Stopping Edge AI Services ===${NC}"
echo ""

# Check if services are installed
if ! systemctl list-unit-files | grep -q "face-recognition.service"; then
    echo -e "${YELLOW}Warning: Services not installed${NC}"
    echo "Nothing to stop."
    exit 0
fi

# Stop all services
echo -e "${GREEN}Stopping services...${NC}"

sudo systemctl stop face-recognition.service 2>/dev/null && echo "  ✓ Face recognition stopped" || echo "  - Face recognition already stopped"
sudo systemctl stop mediamtx.service 2>/dev/null && echo "  ✓ MediaMTX stopped" || echo "  - MediaMTX already stopped"
sudo systemctl stop cloudflare-tunnel.service 2>/dev/null && echo "  ✓ Cloudflare tunnel stopped" || echo "  - Cloudflare tunnel already stopped"

echo ""
echo -e "${GREEN}=== All Services Stopped ===${NC}"
echo ""
echo "To start services again, run:"
echo "  ./scripts/start_services.sh"
echo ""
