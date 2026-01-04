# Edge AI Retail Store - Face Recognition System

AI-powered customer tracking system for retail stores using facial recognition on edge devices.

---

## What This System Does

This system helps retail store owners understand their customers better by:

1. **Tracking Visitors** - Automatically detects and identifies customers using cameras
2. **Loyalty Insights** - Shows which customers are returning and how often
3. **Live Monitoring** - View camera feeds remotely through a web dashboard
4. **Inventory Management** - Track store inventory with AI assistance

---

## System Overview

The system has two main parts:

### Edge Device (Jetson Orin Nano)
- Runs in your store
- Connects to IP cameras
- Detects faces and sends data to cloud
- Streams live video

### Cloud Dashboard (Web Browser)
- Access from anywhere
- View customer analytics
- Watch live camera feeds
- Manage inventory

---

## Documentation

### For Daily Use
📖 **[USAGE.md](docs/USAGE.md)** - How to start, stop, and monitor the system

**Quick commands:**
```bash
# Check if system is running
sudo systemctl status face-recognition.service

# View logs
sudo journalctl -u face-recognition.service -f

# Restart services
sudo systemctl restart face-recognition.service
```

### For New Setup
🔧 **[CONFIGURE_FROM_SCRATCH.md](docs/CONFIGURE_FROM_SCRATCH.md)** - Complete setup guide for new edge device

**Covers:**
- Hardware requirements
- Software installation
- Camera configuration
- Testing and troubleshooting

---

## Quick Start (If Already Configured)

### Check System Status
```bash
sudo systemctl status face-recognition.service
sudo systemctl status mediamtx.service
sudo systemctl status cloudflare-tunnel.service
```

### Start Services
```bash
sudo systemctl start face-recognition.service
sudo systemctl start mediamtx.service
sudo systemctl start cloudflare-tunnel.service
```

### View Logs
```bash
sudo journalctl -u face-recognition.service -f
```

---

## Project Structure

```
edge_ai_retail_store_mono/
├── client/                     # Edge device code (Python)
│   ├── main.py                 # Main entry point
│   ├── cameras.yaml            # Camera configuration
│   └── config.py               # System settings
│
├── server/                     # Cloud server (Node.js)
│   ├── server/                 # Backend API
│   └── client/                 # Web dashboard
│
├── scripts/                    # Utility scripts
│   ├── install_services.sh     # Install auto-start services
│   ├── start_services.sh       # Start all services + update DB
│   └── stop_services.sh        # Stop all services
│
└── docs/                       # Documentation
    ├── USAGE.md                # Daily operations guide
    └── CONFIGURE_FROM_SCRATCH.md  # Setup guide
```

---

## Key Features

✅ **Automatic Face Detection** - Detects customers as they enter
✅ **Returning Customer Recognition** - Identifies repeat visitors
✅ **Live Video Streaming** - Remote camera access via web
✅ **Auto-Restart** - Services automatically restart if they crash
✅ **Internet Outage Recovery** - Continues working during brief outages
✅ **Multi-Camera Support** - Connect multiple cameras
✅ **Privacy-Focused** - Face data stored as mathematical embeddings

---

## Hardware Requirements

- **Edge Device**: Jetson Orin Nano (8GB recommended)
- **Camera**: IP camera with RTSP support
- **Network**: Ethernet or WiFi connection
- **Storage**: 64GB+ microSD card or SSD
- **Power**: 5V/4A power supply

---

## Configuration Files

| File | Location | Purpose |
|------|----------|---------|
| Camera settings | `client/cameras.yaml` | Camera IPs, credentials, detection settings |
| MediaMTX config | `~/mediamtx.yml` | Live streaming configuration |
| Database config | `.env.streaming` | Database connection for stream URLs |

---

## Common Tasks

### Check if System is Running
```bash
sudo systemctl status face-recognition.service
```

### Restart After Configuration Change
```bash
sudo systemctl restart face-recognition.service
```

### Start All Services
```bash
./scripts/start_services.sh
```

### Stop All Services
```bash
./scripts/stop_services.sh
```

### View Recent Activity
```bash
sudo journalctl -u face-recognition.service -n 50
```

---

## Troubleshooting

**Services not running?**
```bash
sudo systemctl status face-recognition.service
sudo journalctl -u face-recognition.service -n 50
```

**Camera not connecting?**
- Check camera power and network
- Verify IP address in `client/cameras.yaml`
- Test with VLC: `rtsp://camera-ip:554/stream`

**No video in dashboard?**
```bash
# Check streaming services
sudo systemctl status mediamtx.service
sudo systemctl status cloudflare-tunnel.service

# Update stream URL
./scripts/run_live_stream_service.sh
```

---

## Support

For detailed guides, see:
- **[USAGE.md](docs/USAGE.md)** - Daily operations
- **[CONFIGURE_FROM_SCRATCH.md](docs/CONFIGURE_FROM_SCRATCH.md)** - Initial setup

---

## Tech Stack

| Component | Technology |
|-----------|------------|
| Edge Device | Python, OpenCV, InsightFace |
| Backend | Node.js, Express, PostgreSQL |
| Frontend | React, TailwindCSS |
| Streaming | MediaMTX, Cloudflare Tunnel |
| Database | Supabase (PostgreSQL) |

---

## License

MIT
