#!/bin/bash
# Script to install systemd services for auto-start on boot
# This creates and enables services for:
# 1. Face Recognition (main.py)
# 2. MediaMTX (RTSP to HLS streaming)
# 3. Cloudflare Tunnel (remote access)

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

echo -e "${BLUE}=== Systemd Services Installation ===${NC}"
echo ""
echo "This script will install and enable the following services:"
echo "  1. face-recognition.service - Face recognition system"
echo "  2. mediamtx.service - RTSP to HLS streaming"
echo "  3. cloudflare-tunnel.service - Remote access tunnel"
echo ""
echo -e "${YELLOW}These services will auto-start on boot and restart on failure.${NC}"
echo ""

# Check if running as root
if [ "$EUID" -eq 0 ]; then
    echo -e "${RED}Error: Do not run this script as root${NC}"
    echo "Run as normal user. The script will use sudo when needed."
    exit 1
fi

# Prompt for sudo password upfront
echo "This script requires sudo access to create systemd services."
sudo -v || exit 1

# Keep sudo alive
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo ""
echo -e "${GREEN}Gathering system information...${NC}"

# Get current user
CURRENT_USER=$(whoami)
echo "  User: $CURRENT_USER"

# Detect Python path - prefer venv if it exists
if [ -f "$HOME/zmisc/.venv/bin/python3" ]; then
    PYTHON_PATH="$HOME/zmisc/.venv/bin/python3"
    echo "  Python: $PYTHON_PATH (virtual environment)"
else
    PYTHON_PATH=$(which python3)
    echo "  Python: $PYTHON_PATH (system)"
    echo -e "${YELLOW}  Warning: Using system Python. Install dependencies with: pip install -r requirements.txt${NC}"
fi

# Detect MediaMTX path
MEDIAMTX_PATH=$(which mediamtx 2>/dev/null || echo "$HOME/mediamtx")
if [ ! -f "$MEDIAMTX_PATH" ]; then
    echo -e "${RED}Error: MediaMTX not found${NC}"
    echo "Expected at: $MEDIAMTX_PATH"
    exit 1
fi
echo "  MediaMTX: $MEDIAMTX_PATH"

# Check for MediaMTX config
MEDIAMTX_CONFIG="$HOME/mediamtx.yml"
if [ ! -f "$MEDIAMTX_CONFIG" ]; then
    echo -e "${YELLOW}Warning: MediaMTX config not found at $MEDIAMTX_CONFIG${NC}"
fi

# Detect cloudflared path
CLOUDFLARED_PATH=$(which cloudflared 2>/dev/null)
if [ -z "$CLOUDFLARED_PATH" ]; then
    echo -e "${YELLOW}Warning: cloudflared not found. Cloudflare tunnel service will be skipped.${NC}"
fi

# Check for cuDNN (GPU support)
CUDNN_PATH=""
if [ -d "$HOME/cudnn8/cudnn-linux-aarch64-8.9.5.30_cuda12-archive/lib" ]; then
    CUDNN_PATH="$HOME/cudnn8/cudnn-linux-aarch64-8.9.5.30_cuda12-archive/lib"
    echo "  cuDNN: $CUDNN_PATH (GPU enabled)"
else
    echo "  cuDNN: Not found (CPU only)"
fi

# Check cameras.yaml
CAMERAS_CONFIG="$PROJECT_ROOT/client/cameras.yaml"
if [ ! -f "$CAMERAS_CONFIG" ]; then
    echo -e "${RED}Error: cameras.yaml not found at $CAMERAS_CONFIG${NC}"
    exit 1
fi

# Get camera ID from cameras.yaml
CAMERA_ID=$(grep -A 1 "cameras:" "$CAMERAS_CONFIG" | grep "id:" | head -1 | awk '{print $3}' | tr -d '"')
if [ -z "$CAMERA_ID" ]; then
    CAMERA_ID="cam_entrance"
fi
echo "  Camera ID: $CAMERA_ID"

# Check if services are already installed
SERVICES_INSTALLED=false
if systemctl list-unit-files | grep -q "face-recognition.service"; then
    SERVICES_INSTALLED=true
    echo ""
    echo -e "${YELLOW}Note: Services are already installed.${NC}"
    echo "This will update the service configurations."
fi

echo ""
if [ "$SERVICES_INSTALLED" = true ]; then
    read -p "Continue with update? (y/n) " -n 1 -r
else
    read -p "Continue with installation? (y/n) " -n 1 -r
fi
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    if [ "$SERVICES_INSTALLED" = true ]; then
        echo "Update cancelled."
    else
        echo "Installation cancelled."
    fi
    exit 0
fi

echo ""
if [ "$SERVICES_INSTALLED" = true ]; then
    echo -e "${GREEN}Updating systemd service files...${NC}"
else
    echo -e "${GREEN}Creating systemd service files...${NC}"
fi

# =============================================================================
# 1. Face Recognition Service
# =============================================================================

echo "  Creating face-recognition.service..."

SERVICE_FILE="/etc/systemd/system/face-recognition.service"

if [ -n "$CUDNN_PATH" ]; then
    # GPU version with cuDNN
    sudo tee "$SERVICE_FILE" > /dev/null <<EOF
[Unit]
Description=Face Recognition Service
After=network.target
Wants=network-online.target

[Service]
Type=simple
User=$CURRENT_USER
WorkingDirectory=$PROJECT_ROOT/client
Environment="LD_LIBRARY_PATH=$CUDNN_PATH"
ExecStart=$PYTHON_PATH main.py --camera $CAMERA_ID
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
else
    # CPU version
    sudo tee "$SERVICE_FILE" > /dev/null <<EOF
[Unit]
Description=Face Recognition Service
After=network.target
Wants=network-online.target

[Service]
Type=simple
User=$CURRENT_USER
WorkingDirectory=$PROJECT_ROOT/client
ExecStart=$PYTHON_PATH main.py --camera $CAMERA_ID
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
fi

# =============================================================================
# 2. MediaMTX Service
# =============================================================================

echo "  Creating mediamtx.service..."

SERVICE_FILE="/etc/systemd/system/mediamtx.service"

sudo tee "$SERVICE_FILE" > /dev/null <<EOF
[Unit]
Description=MediaMTX RTSP to HLS Streaming Service
After=network.target
Wants=network-online.target

[Service]
Type=simple
User=$CURRENT_USER
WorkingDirectory=$(dirname $MEDIAMTX_CONFIG)
ExecStart=$MEDIAMTX_PATH
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# =============================================================================
# 3. Cloudflare Tunnel Service (if cloudflared is available)
# =============================================================================

if [ -n "$CLOUDFLARED_PATH" ]; then
    echo "  Creating cloudflare-tunnel.service..."
    
    SERVICE_FILE="/etc/systemd/system/cloudflare-tunnel.service"
    
    sudo tee "$SERVICE_FILE" > /dev/null <<EOF
[Unit]
Description=Cloudflare Tunnel for MediaMTX
After=network.target mediamtx.service
Wants=network-online.target

[Service]
Type=simple
User=$CURRENT_USER
ExecStart=$CLOUDFLARED_PATH tunnel --url http://localhost:8888
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
fi

echo ""
echo -e "${GREEN}Reloading systemd daemon...${NC}"
sudo systemctl daemon-reload

echo ""
if [ "$SERVICES_INSTALLED" = true ]; then
    echo -e "${GREEN}Re-enabling services...${NC}"
else
    echo -e "${GREEN}Enabling services...${NC}"
fi

# Enable services (safe to run multiple times)
sudo systemctl enable face-recognition.service 2>/dev/null
echo "  ✓ face-recognition.service enabled"

sudo systemctl enable mediamtx.service 2>/dev/null
echo "  ✓ mediamtx.service enabled"

if [ -n "$CLOUDFLARED_PATH" ]; then
    sudo systemctl enable cloudflare-tunnel.service 2>/dev/null
    echo "  ✓ cloudflare-tunnel.service enabled"
fi

echo ""
if [ "$SERVICES_INSTALLED" = true ]; then
    echo -e "${BLUE}=== Update Complete ===${NC}"
    echo ""
    echo -e "${GREEN}Services have been updated and re-enabled.${NC}"
    echo "They will automatically start on boot and restart on failure."
    echo ""
    echo -e "${YELLOW}Note: You may need to restart running services to apply changes:${NC}"
    echo "  sudo systemctl restart face-recognition.service"
    echo "  sudo systemctl restart mediamtx.service"
    if [ -n "$CLOUDFLARED_PATH" ]; then
        echo "  sudo systemctl restart cloudflare-tunnel.service"
    fi
else
    echo -e "${BLUE}=== Installation Complete ===${NC}"
    echo ""
    echo -e "${GREEN}Services have been installed and enabled.${NC}"
    echo "They will automatically start on boot and restart on failure."
fi
echo ""
echo -e "${YELLOW}To start services now:${NC}"
echo "  sudo systemctl start face-recognition.service"
echo "  sudo systemctl start mediamtx.service"
if [ -n "$CLOUDFLARED_PATH" ]; then
    echo "  sudo systemctl start cloudflare-tunnel.service"
fi
echo ""
echo -e "${YELLOW}To check service status:${NC}"
echo "  sudo systemctl status face-recognition.service"
echo "  sudo systemctl status mediamtx.service"
if [ -n "$CLOUDFLARED_PATH" ]; then
    echo "  sudo systemctl status cloudflare-tunnel.service"
fi
echo ""
echo -e "${YELLOW}To view logs:${NC}"
echo "  sudo journalctl -u face-recognition.service -f"
echo "  sudo journalctl -u mediamtx.service -f"
if [ -n "$CLOUDFLARED_PATH" ]; then
    echo "  sudo journalctl -u cloudflare-tunnel.service -f"
fi
echo ""
echo -e "${YELLOW}To stop services:${NC}"
echo "  sudo systemctl stop face-recognition.service"
echo "  sudo systemctl stop mediamtx.service"
if [ -n "$CLOUDFLARED_PATH" ]; then
    echo "  sudo systemctl stop cloudflare-tunnel.service"
fi
echo ""
echo -e "${YELLOW}To disable auto-start:${NC}"
echo "  sudo systemctl disable face-recognition.service"
echo "  sudo systemctl disable mediamtx.service"
if [ -n "$CLOUDFLARED_PATH" ]; then
    echo "  sudo systemctl disable cloudflare-tunnel.service"
fi
echo ""
echo -e "${GREEN}Note:${NC} The Cloudflare tunnel URL changes on each restart."
echo "Use scripts/run_live_stream_service.sh to automatically update the database."
echo ""
