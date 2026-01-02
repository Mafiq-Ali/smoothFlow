# System Setup Guide

Complete guide for setting up the retail AI system from scratch.

---

## Prerequisites

### Hardware
- **Edge Device**: Jetson Orin Nano (8GB recommended) or Mac/Linux for development
- **IP Camera**: RTSP-enabled camera
- **Network**: Ethernet or WiFi (same network as cameras)
- **Storage**: 32GB+ SD card or SSD
- **Power**: 5V/4A for Jetson

### Software
- **Edge Device**: Ubuntu 20.04+ (JetPack 6.0 for Jetson), Python 3.10+
- **Server**: Node.js 18+, npm
- **Database**: PostgreSQL (Supabase recommended)

---

## Part 1: Server Setup (Backend + Frontend)

### 1.1 Clone Repository

```bash
git clone <repository-url>
cd edge_ai_retail_store_mono
```

### 1.2 Install Server Dependencies

```bash
cd server
npm install
```

### 1.3 Configure Environment Variables

Create `.env` file in `server/` directory:

```bash
# Database
DATABASE_URL=postgresql://user:password@host:5432/database

# Session & Auth
SESSION_SECRET=your-random-secret-key-change-this
EDGE_API_KEY=dev-edge-api-key-change-in-production

# OpenAI (for inventory image analysis)
OPENAI_API_KEY=sk-...

# reCAPTCHA (optional)
RECAPTCHA_SECRET_KEY=...
RECAPTCHA_SITE_KEY=...

# Environment
NODE_ENV=development
```

**Getting a Database:**
1. Sign up at [Supabase](https://supabase.com)
2. Create a new project
3. Copy connection string from Settings > Database
4. Use it as `DATABASE_URL`

### 1.4 Initialize Database

```bash
npm run db:push
```

### 1.5 Start Server

**Development:**
```bash
npm run dev
```

**Production:**
```bash
npm run build
npm start
```

Server runs on:
- Backend API: `http://localhost:5000`
- Frontend: `http://localhost:3001`

**Default login:**
- Username: `owner`
- Password: `owner123`

---

## Part 2: Edge Device Setup (Jetson)

### 2.1 Prepare Jetson (if new device)

1. Flash JetPack 6.0 to SD card using NVIDIA SDK Manager
2. Boot and complete initial setup

### 2.2 Update System

```bash
sudo apt update
sudo apt upgrade -y
```

### 2.3 Install System Dependencies

```bash
sudo apt install -y python3-pip python3-dev libopencv-dev python3-opencv git
```

### 2.4 Clone Repository

```bash
cd ~
git clone <repository-url> edge_ai_retail_store_mono
cd edge_ai_retail_store_mono/client
```

### 2.5 Install Python Dependencies

```bash
pip install -r requirements.txt
```

### 2.6 (Optional) GPU Acceleration

For faster inference on Jetson:

```bash
# Install ONNX Runtime GPU wheel for JetPack 6.0
pip install /path/to/onnxruntime_gpu-1.18.0-cp310-cp310-linux_aarch64.whl

# Update run_gpu.sh with your cuDNN path
nano run_gpu.sh
```

**Note**: GPU gives ~10-15 FPS vs CPU ~2-3 FPS

### 2.7 Configure Camera

Get your camera's RTSP URL:
- **Hikvision**: `rtsp://admin:password@192.168.1.100:554/h264Preview_01_main`
- **Dahua**: `rtsp://admin:password@192.168.1.100:554/cam/realmonitor?channel=1&subtype=0`

Test with:
```bash
ffplay rtsp://admin:password@192.168.1.100:554/stream
```

Edit `cameras.yaml`:

```bash
nano cameras.yaml
```

```yaml
location:
  id: 1
  name: "Store Downtown"

api:
  base_url: "https://your-server.vercel.app"  # Your deployed server
  key: "your-edge-api-key"                     # Must match server EDGE_API_KEY

cameras:
  - id: "cam_entrance"
    name: "Entrance Camera"
    rtsp_url: "rtsp://admin:password@192.168.1.100:554/stream"
    use_case: "face_recognition"
    enabled: true
    settings:
      target_width: 1280
      process_every_n_frames: 5
      quality_capture_duration: 0.8
      quality_frame_skip: 1
      similarity_threshold: 0.45
      cooldown_seconds: 5
      min_quality_score: 500
      min_detection_score: 0.75
```

**Important:**
- `location.id` must match a location in your database
- `api.base_url` must be your deployed server URL
- `api.key` must match server's `EDGE_API_KEY`

### 2.8 Test Configuration

```bash
# Validate config
python main.py --validate

# List cameras
python main.py --list

# Test with debug logs
python visitor_counter.py --camera cam_entrance --debug
```

---

## Part 3: Live Streaming Setup (Optional)

### 3.1 Install MediaMTX

```bash
wget https://github.com/bluenviron/mediamtx/releases/download/v1.5.0/mediamtx_v1.5.0_linux_amd64.tar.gz
tar -xzf mediamtx_v1.5.0_linux_amd64.tar.gz
```

### 3.2 Configure MediaMTX

Create `~/mediamtx.yml`:

```yaml
paths:
  cam_entrance:
    source: rtsp://admin:password@192.168.1.100:554/stream
    sourceOnDemandStartTimeout: 20s
    sourceOnDemandCloseAfter: 60s
```

### 3.3 Expose via Cloudflare Tunnel

```bash
cloudflared tunnel --url http://localhost:8888
```

Copy the generated URL and update camera stream URL in dashboard.

---

## Part 4: Production Deployment

### 4.1 Set Static IP (Recommended)

```bash
sudo nano /etc/netplan/01-netcfg.yaml
```

```yaml
network:
  version: 2
  ethernets:
    eth0:
      dhcp4: no
      addresses:
        - 192.168.1.50/24
      gateway4: 192.168.1.1
      nameservers:
        addresses: [8.8.8.8, 8.8.4.4]
```

```bash
sudo netplan apply
```

### 4.2 Create Systemd Services

See `run_services.md` for detailed service setup and management.

---

## Testing

### Test Face Recognition

1. Stand in front of camera
2. Wait ~5 seconds for detection
3. Check terminal logs for "NEW visitor #X enrolled"
4. Check dashboard Loyalty tab
5. Walk away and return after 5 seconds
6. Should recognize as "RETURNING visitor"

### Test Dashboard

1. Open `http://localhost:3001` (or your server URL)
2. Login with owner/owner123
3. Check tabs:
   - **Video**: Live camera feeds (if MediaMTX running)
   - **Loyalty**: Detected customers
   - **Analytics**: Statistics
   - **Inventory**: Store inventory management

---

## Multiple Cameras

Add to `cameras.yaml`:

```yaml
cameras:
  - id: "cam_entrance"
    name: "Entrance Camera"
    rtsp_url: "rtsp://admin:password@192.168.1.100:554/stream"
    use_case: "face_recognition"
    enabled: true
    settings:
      # ... settings ...

  - id: "cam_exit"
    name: "Exit Camera"
    rtsp_url: "rtsp://admin:password@192.168.1.101:554/stream"
    use_case: "face_recognition"
    enabled: true
    settings:
      # ... settings ...
```

Run all cameras:
```bash
python main.py
```

---

## Troubleshooting

### Edge Device

**"No face detected"** - Check camera angle/lighting, lower `MIN_DET_CONF` in `config.py`

**"Low quality score"** - Lower `MIN_QUALITY_SCORE` in `config.py`

**"API error"** - Verify `api.base_url` in `cameras.yaml` and `EDGE_API_KEY` match

**"Cannot open camera"** - Test with `ffplay rtsp://...`, verify network connectivity

**"Low FPS"** - Increase `PROCESS_EVERY_N_FRAMES` or lower `TARGET_WIDTH` in `config.py`

### Server

**"Database connection failed"** - Check `DATABASE_URL` in `.env`, run `npm run db:push`

**"OPENAI_API_KEY is not set"** - Only needed for inventory analysis

### Dashboard

**"Not authenticated"** - Clear browser cookies and log in again

**"Live stream not loading"** - Ensure MediaMTX is running

---

## Security Best Practices

- Change default passwords (camera, Jetson, API keys, dashboard)
- Always use HTTPS for `api.base_url` in production
- Keep system updated: `sudo apt update && sudo apt upgrade -y`
- Backup config: `cp cameras.yaml cameras.yaml.backup`

---

## Monitoring

```bash
htop                                              # CPU/Memory
tegrastats                                        # GPU (Jetson only)
sudo journalctl -u face-recognition.service -f    # Service logs
sudo journalctl -u mediamtx.service -f            # MediaMTX logs
```

---

## Updates

```bash
cd ~/edge_ai_retail_store_mono
git pull
cd client
pip install -r requirements.txt --upgrade
sudo systemctl restart face-recognition.service
sudo systemctl restart mediamtx.service
```

---

*For running services after setup, see `run_services.md`*
*For architecture details, see `ONBOARDING.md`*
