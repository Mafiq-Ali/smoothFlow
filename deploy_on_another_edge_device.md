# Deploy on Another Edge Device

This guide explains how to deploy the face recognition system on a new Jetson Orin Nano or similar edge device.

---

## Prerequisites

### Hardware Requirements
- **Jetson Orin Nano** (8GB recommended) or similar ARM64/x86_64 device
- **IP Camera** with RTSP support
- **Network**: Ethernet or WiFi connection to the same network as cameras
- **Storage**: 32GB+ SD card or SSD
- **Power**: 5V/4A power supply for Jetson

### Software Requirements
- **OS**: Ubuntu 20.04+ (JetPack 6.0 for Jetson)
- **Python**: 3.10+
- **Git**: For cloning the repository

---

## Step 1: Prepare the Edge Device

### 1.1 Flash Jetson Orin Nano (if new device)

Download JetPack 6.0 and flash to SD card using NVIDIA SDK Manager.

### 1.2 Update System

```bash
sudo apt update
sudo apt upgrade -y
```

### 1.3 Install System Dependencies

```bash
sudo apt install -y python3-pip python3-dev libopencv-dev python3-opencv git
```

---

## Step 2: Clone the Repository

```bash
cd ~
git clone <repository-url> edge_ai_retail_store_mono
cd edge_ai_retail_store_mono/client
```

---

## Step 3: Install Python Dependencies

### 3.1 Install Base Dependencies

```bash
pip install -r requirements.txt
```

### 3.2 (Optional) GPU Acceleration for Jetson

For faster inference on Jetson Orin Nano:

```bash
# Install ONNX Runtime GPU (JetPack 6.0)
# Download from Jetson Zoo or use pre-built wheel
pip install /path/to/onnxruntime_gpu-1.18.0-cp310-cp310-linux_aarch64.whl

# Set up cuDNN 8 (required for ONNX Runtime GPU)
export LD_LIBRARY_PATH=/home/mafiq/cudnn8/cudnn-linux-aarch64-8.9.5.30_cuda12-archive/lib:$LD_LIBRARY_PATH

# Or use the wrapper script
chmod +x run_gpu.sh
./run_gpu.sh --debug
```

**Note**: GPU acceleration is optional. The system works on CPU but will be slower (~2-3 FPS vs ~10-15 FPS).

---

## Step 4: Configure the System

### 4.1 Get Camera RTSP URL

Find your camera's RTSP URL. Common formats:
- **Hikvision**: `rtsp://admin:password@192.168.1.100:554/h264Preview_01_main`
- **Dahua**: `rtsp://admin:password@192.168.1.100:554/cam/realmonitor?channel=1&subtype=0`
- **Generic**: `rtsp://username:password@ip:port/stream`

Test the stream with VLC or ffplay:
```bash
ffplay rtsp://admin:password@192.168.1.100:554/stream
```

### 4.2 Edit `cameras.yaml`

```bash
nano cameras.yaml
```

Update the configuration:

```yaml
# Location this device belongs to
location:
  id: 1                              # Must match location ID in database
  name: "Store Downtown"

# API Configuration
api:
  base_url: "https://your-server.vercel.app"  # Your deployed server URL
  key: "your-edge-api-key"                     # Must match EDGE_API_KEY on server

# Camera definitions
cameras:
  - id: "cam_entrance"
    name: "Entrance Camera"
    rtsp_url: "rtsp://admin:password@192.168.1.100:554/stream"
    use_case: "face_recognition"
    enabled: true
    
    settings:
      target_width: 1280              # Frame processing width
      process_every_n_frames: 5       # Process every 5th frame (~3 FPS)
      quality_capture_duration: 0.8   # Capture window after detection
      quality_frame_skip: 1           # Keep every frame during capture
      similarity_threshold: 0.45      # Matching threshold (lower = more matches)
      cooldown_seconds: 5             # Wait between detections
      min_quality_score: 500          # Minimum quality to proceed (out of 1000)
      min_detection_score: 0.75       # Minimum InsightFace confidence
```

**Important:**
- `location.id` must match a location in your database
- `api.base_url` must be your deployed server URL (not localhost)
- `api.key` must match `EDGE_API_KEY` environment variable on the server


---

## Step 5: Test the Setup

### 5.1 Validate Configuration

```bash
python main.py --validate
```

Expected output:
```
✅ Configuration is valid

Location: Store Downtown (ID: 1)
API: https://your-server.vercel.app

Cameras:
  [cam_entrance] Entrance Camera
      Status: ✓ enabled
      Use case: face_recognition
      RTSP: 192.168.1.100:554/stream
```

### 5.2 Test Camera Connection

```bash
python main.py --list
```

### 5.3 Test API Connection

```bash
# Run in debug mode to see detailed logs
python visitor_counter.py --camera cam_entrance --debug
```

Watch for:
- ✅ `Initializing InsightFace model...`
- ✅ `Processing resolution: 1280x720`
- ✅ `Visitor counting started. Waiting for faces...`

If you see errors:
- **"Could not connect to server"**: Check `api.base_url` and network
- **"Invalid API key"**: Check `api.key` matches server `EDGE_API_KEY`
- **"Cannot open camera"**: Check RTSP URL and network connectivity

---

## Step 6: Run as a Service (Production)

For production deployment, run the system as a systemd service so it auto-starts on boot.

### 6.1 Create Service File

```bash
sudo nano /etc/systemd/system/face-recognition.service
```

Add the following:

```ini
[Unit]
Description=Face Recognition Service
After=network.target

[Service]
Type=simple
User=mafiq
WorkingDirectory=/home/mafiq/edge_ai_retail_store_mono/client
Environment="LD_LIBRARY_PATH=/home/mafiq/cudnn8/cudnn-linux-aarch64-8.9.5.30_cuda12-archive/lib"
ExecStart=/usr/bin/python3 main.py --camera cam_entrance
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

**Adjust:**
- `User=mafiq` → your username
- `WorkingDirectory=...` → your project path
- `LD_LIBRARY_PATH=...` → your cuDNN path (if using GPU)
- `--camera cam_entrance` → your camera ID

### 6.2 Enable and Start Service

```bash
# Reload systemd
sudo systemctl daemon-reload

# Enable service (auto-start on boot)
sudo systemctl enable face-recognition.service

# Start service
sudo systemctl start face-recognition.service

# Check status
sudo systemctl status face-recognition.service
```

### 6.3 View Logs

```bash
# Real-time logs
sudo journalctl -u face-recognition.service -f

# Last 100 lines
sudo journalctl -u face-recognition.service -n 100
```

### 6.4 Stop/Restart Service

```bash
# Stop
sudo systemctl stop face-recognition.service

# Restart
sudo systemctl restart face-recognition.service

# Disable auto-start
sudo systemctl disable face-recognition.service
```

---

## Step 7: Network Configuration

### 7.1 Static IP (Recommended)

Set a static IP for the Jetson to ensure consistent connectivity:

```bash
sudo nano /etc/netplan/01-netcfg.yaml
```

Example configuration:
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

Apply:
```bash
sudo netplan apply
```


---

## Step 8: Monitoring and Maintenance

### 8.1 Monitor System

```bash
htop                                              # CPU/Memory
tegrastats                                        # GPU (Jetson only)
sudo journalctl -u face-recognition.service -f    # Service logs
```

### 8.3 Update the System

```bash
cd ~/edge_ai_retail_store_mono
git pull
cd client
pip install -r requirements.txt --upgrade
sudo systemctl restart face-recognition.service
```

---

## Step 9: Multiple Cameras (Optional)

To run multiple cameras on the same device:

### 9.1 Add Cameras to `cameras.yaml`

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

### 9.2 Run All Cameras

```bash
# Run all enabled cameras
python main.py

# Or run specific cameras
python main.py --camera cam_entrance --camera cam_exit
```

### 9.3 Update Service File

```bash
sudo nano /etc/systemd/system/face-recognition.service
```

Change:
```ini
ExecStart=/usr/bin/python3 main.py  # Runs all enabled cameras
```

---

## Troubleshooting

### Camera Connection Issues

**"Cannot open camera"** - Test with `ffplay rtsp://...` and verify network connectivity

### Performance Issues

**"Low FPS"** - Increase `PROCESS_EVERY_N_FRAMES` or lower `TARGET_WIDTH` in `config.py`

**"High memory"** - Reduce `QUALITY_CAPTURE_DURATION_SEC` or lower `TARGET_WIDTH`

### API Connection Issues

**"Could not connect to server"** - Test with `curl -H "X-API-Key: ..." https://your-server.vercel.app/api/edge/health`

### Service Not Starting

Check logs with `sudo journalctl -u face-recognition.service -n 100` or test manually

---

## Security Best Practices

- Change default passwords (camera, Jetson, API keys)
- Always use HTTPS for `api.base_url`
- Keep system updated: `sudo apt update && sudo apt upgrade -y`
- Backup config: `cp cameras.yaml cameras.yaml.backup`

---

*For initial setup and testing, see `how_to_start.md`*
*For architecture details, see `ONBOARDING.md`*
