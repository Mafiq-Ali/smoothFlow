# Configure New Edge Device from Scratch

Complete setup guide for deploying the system on a new Jetson Orin Nano edge device.

---

## What You'll Need

### Hardware
- **Jetson Orin Nano** (8GB recommended)
- **IP Camera** with RTSP support
- **MicroSD card** (64GB+ recommended) or SSD
- **Power supply** (5V/4A for Jetson)
- **Ethernet cable** or WiFi adapter
- **Monitor, keyboard, mouse** (for initial setup)

### Information You'll Need
- Camera IP address and credentials
- Server URL (dashboard URL)
- API key (from server setup)
- Location ID (from dashboard)

---

## Step 1: Prepare the Jetson

### 1.1 Flash JetPack OS

1. Download **JetPack 6.0** from NVIDIA website
2. Use **NVIDIA SDK Manager** to flash the Jetson
3. Follow on-screen instructions to complete OS installation
4. Boot the Jetson and complete initial Ubuntu setup

### 1.2 Connect to Network

**Option A: Ethernet (Recommended)**
- Plug in ethernet cable
- Network should connect automatically

**Option B: WiFi**
```bash
# Connect to WiFi
nmcli device wifi connect "YourNetworkName" password "YourPassword"
```

### 1.3 Update System

```bash
sudo apt update
sudo apt upgrade -y
```

---

## Step 2: Install Required Software

### 2.1 Install Python and Dependencies

```bash
# Install Python 3.10+
sudo apt install -y python3 python3-pip python3-venv

# Install system dependencies
sudo apt install -y git curl wget tmux postgresql-client

# Install OpenCV dependencies
sudo apt install -y libopencv-dev python3-opencv
```

### 2.2 Install MediaMTX (for live streaming)

```bash
# Download MediaMTX
cd ~
wget https://github.com/bluenviron/mediamtx/releases/download/v1.9.3/mediamtx_v1.9.3_linux_arm64v8.tar.gz

# Extract
tar -xzf mediamtx_v1.9.3_linux_arm64v8.tar.gz

# Move to bin directory
mkdir -p ~/bin
mv mediamtx ~/bin/
chmod +x ~/bin/mediamtx

# Add to PATH
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

### 2.3 Install Cloudflare Tunnel

```bash
# Download cloudflared
wget https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-arm64.deb

# Install
sudo dpkg -i cloudflared-linux-arm64.deb
```

### 2.4 Install cuDNN (for GPU acceleration)

```bash
# Download cuDNN 8.9.5 for CUDA 12
cd ~
mkdir -p cudnn8
cd cudnn8

# Download from NVIDIA (requires login)
# https://developer.nvidia.com/cudnn
# Select: cuDNN v8.9.5 for CUDA 12.x (ARM64)

# Extract
tar -xf cudnn-linux-aarch64-8.9.5.30_cuda12-archive.tar.xz

# Verify
ls cudnn-linux-aarch64-8.9.5.30_cuda12-archive/lib/
```

---

## Step 3: Clone and Setup Project

### 3.1 Clone Repository

```bash
cd ~
mkdir -p zmisc
cd zmisc
git clone <repository-url> edge_ai_retail_store_mono
cd edge_ai_retail_store_mono
```

### 3.2 Create Python Virtual Environment

```bash
# Create venv
cd ~/zmisc
python3 -m venv .venv

# Activate venv
source .venv/bin/activate

# Install dependencies
cd edge_ai_retail_store_mono/client
pip install -r requirements.txt
```

### 3.3 Download Face Recognition Models

```bash
# Create models directory
mkdir -p ~/zmisc/models/insightface

# Models will be auto-downloaded on first run
# Or manually download from InsightFace model zoo
```

---

## Step 4: Configure the System

### 4.1 Configure Camera Settings

Edit `client/cameras.yaml`:

```bash
cd ~/zmisc/edge_ai_retail_store_mono/client
nano cameras.yaml
```

**Example configuration:**

```yaml
api:
  base_url: "https://your-dashboard-url.com"
  key: "your-api-key-from-server"

location:
  id: 1  # Your location ID from dashboard

cameras:
  - id: cam_entrance
    name: "Entrance Camera"
    rtsp_url: "rtsp://admin:password@192.168.1.100:554/h264Preview_01_main"
    use_case: face_recognition
    enabled: true
    settings:
      target_width: 1280
      process_every_n_frames: 5
      quality_capture_duration: 0.8
      similarity_threshold: 0.40
      cooldown_seconds: 5
      min_quality_score: 500
      min_detection_score: 0.75
```

**Important settings to update:**
- `api.base_url` - Your dashboard URL
- `api.key` - API key from server `.env` file
- `location.id` - Location ID from dashboard
- `rtsp_url` - Your camera's RTSP URL with credentials

**Finding your camera's RTSP URL:**
- Check camera manual or manufacturer website
- Common format: `rtsp://username:password@camera-ip:554/stream`
- Test with VLC: Media > Open Network Stream

### 4.2 Configure MediaMTX

Create `~/mediamtx.yml`:

```bash
nano ~/mediamtx.yml
```

**Add configuration:**

```yaml
logLevel: info
logDestinations: [stdout]

paths:
  cam_entrance:
    source: rtsp://admin:password@192.168.1.100:554/h264Preview_01_main
    sourceOnDemand: yes
    sourceOnDemandCloseAfter: 10s
```

**Update:**
- `source` - Same RTSP URL as in `cameras.yaml`
- Path name (`cam_entrance`) should match camera ID

### 4.3 Configure Streaming Database Update

Create `.env.streaming` in project root:

```bash
cd ~/zmisc/edge_ai_retail_store_mono
nano .env.streaming
```

**Add:**

```bash
# Supabase Database Configuration
DATABASE_URL=postgresql://postgres.xxx:password@aws-x-region.pooler.supabase.com:6543/postgres

# Camera ID to update (from cameras.yaml)
CAMERA_ID=1

# Camera path in MediaMTX (from mediamtx.yml)
CAMERA_PATH=cam_entrance
```

**Get DATABASE_URL:**
- From your server's `.env` file, or
- From Supabase dashboard: Settings > Database > Connection string

---

## Step 5: Test the System

### 5.1 Test Face Recognition

```bash
cd ~/zmisc/edge_ai_retail_store_mono/client
source ~/zmisc/.venv/bin/activate
python main.py --camera cam_entrance
```

**What to look for:**
- `Connecting to camera...` - Attempting connection
- `Connected to camera` - Success!
- `API connection successful` - Server reachable
- Detection logs when faces appear

Press `Ctrl+C` to stop.

### 5.2 Test Live Streaming

```bash
cd ~/zmisc/edge_ai_retail_store_mono
./scripts/run_live_stream_service.sh
```

**What to look for:**
- MediaMTX starts successfully
- Cloudflare tunnel URL is displayed
- Database updated with stream URL

**Test the stream:**
- Copy the stream URL from output
- Open in VLC: Media > Open Network Stream
- Paste URL (ends with `.m3u8`)

Press `Ctrl+C` or use `tmux kill-session -t live_stream` to stop.

---

## Step 6: Install Auto-Start Services

Once testing is successful, install systemd services for automatic startup:

```bash
cd ~/zmisc/edge_ai_retail_store_mono
./scripts/install_services.sh
```

**This will:**
1. Detect your system configuration
2. Create systemd service files
3. Enable services to start on boot
4. Configure auto-restart on failure

**Start services now:**
```bash
sudo systemctl start face-recognition.service
sudo systemctl start mediamtx.service
sudo systemctl start cloudflare-tunnel.service
```

**Check status:**
```bash
sudo systemctl status face-recognition.service
```

---

## Step 7: Verify Dashboard Access

### 7.1 Check Stream in Dashboard

1. Open your dashboard in a web browser
2. Log in with your credentials
3. Go to **Video** tab
4. You should see the live camera feed

### 7.2 Check Face Recognition

1. Walk in front of the camera
2. Go to **Loyalty** tab in dashboard
3. You should see new customer entries appear

---

## Configuration Reference

### Camera Settings Explained

| Setting | Description | Default | Adjust If... |
|---------|-------------|---------|--------------|
| `target_width` | Frame resize width | 1280 | Lower for faster processing, higher for better quality |
| `process_every_n_frames` | Skip frames | 5 | Lower for more detections, higher for better performance |
| `quality_capture_duration` | Capture window (seconds) | 0.8 | Increase if people walk fast |
| `similarity_threshold` | Face matching threshold | 0.40 | Lower = more matches, higher = fewer matches |
| `cooldown_seconds` | Wait between detections | 5 | Adjust based on foot traffic |
| `min_quality_score` | Quality gate (0-1000) | 500 | Lower to accept more faces, higher for better quality |
| `min_detection_score` | Detection confidence | 0.75 | Lower to detect more faces, higher for accuracy |

### Tuning Tips

**Too many duplicate detections:**
- Increase `cooldown_seconds` (try 10-15)
- Increase `similarity_threshold` (try 0.45-0.50)

**Missing customers:**
- Decrease `similarity_threshold` (try 0.35-0.40)
- Decrease `min_quality_score` (try 400)
- Decrease `process_every_n_frames` (try 3)

**System too slow:**
- Increase `process_every_n_frames` (try 7-10)
- Decrease `target_width` (try 960)

---

## Troubleshooting

### Camera Won't Connect

**Check camera is reachable:**
```bash
ping 192.168.1.100  # Replace with your camera IP
```

**Test RTSP stream:**
```bash
# Install VLC on Jetson
sudo apt install vlc

# Test stream
vlc rtsp://admin:password@192.168.1.100:554/stream
```

**Common issues:**
- Wrong IP address
- Wrong RTSP port (try 554, 8554, 7447)
- Wrong credentials
- Camera on different network/VLAN

### Server Not Reachable

**Test connection:**
```bash
curl https://your-dashboard-url.com/api/edge/health \
  -H "X-API-Key: your-api-key"
```

Should return: `{"status":"ok"}`

**Common issues:**
- Wrong API URL in `cameras.yaml`
- Wrong API key
- Firewall blocking connection
- Server not running

### GPU Not Working

**Check CUDA:**
```bash
nvidia-smi
```

Should show GPU information.

**Check cuDNN path:**
```bash
ls ~/cudnn8/cudnn-linux-aarch64-8.9.5.30_cuda12-archive/lib/
```

Should show library files.

**Verify in logs:**
```bash
sudo journalctl -u face-recognition.service -n 50 | grep -i cuda
```

### Models Not Downloading

**Check internet connection:**
```bash
ping google.com
```

**Manually download models:**
```bash
cd ~/zmisc/models/insightface
# Download from InsightFace model zoo
# https://github.com/deepinsight/insightface/tree/master/model_zoo
```

---

## Next Steps

Once setup is complete:

1. **Monitor the system** - See [USAGE.md](USAGE.md) for daily operations
2. **Adjust settings** - Fine-tune thresholds in `cameras.yaml`
3. **Add more cameras** - Add additional camera entries in `cameras.yaml`
4. **Set up alerts** - Configure notifications in dashboard

---

## Quick Reference

### File Locations

| File | Location | Purpose |
|------|----------|---------|
| Camera config | `~/zmisc/edge_ai_retail_store_mono/client/cameras.yaml` | Camera settings |
| MediaMTX config | `~/mediamtx.yml` | Streaming configuration |
| Database config | `~/zmisc/edge_ai_retail_store_mono/.env.streaming` | DB credentials |
| Service logs | `sudo journalctl -u face-recognition.service` | System logs |

### Key Commands

| Task | Command |
|------|---------|
| Test face recognition | `cd client && python main.py --camera cam_entrance` |
| Test streaming | `./scripts/run_live_stream_service.sh` |
| Install services | `./scripts/install_services.sh` |
| Check status | `sudo systemctl status face-recognition.service` |
| View logs | `sudo journalctl -u face-recognition.service -f` |

---

*For daily operations, see [USAGE.md](USAGE.md)*
