# Running Services on Edge Device

This guide explains how to run the face recognition and live streaming services on an already-configured Jetson edge device.

---

## Prerequisites

- System already set up (see `SETUP.md`)
- `cameras.yaml` configured
- Server deployed and accessible
- Camera RTSP URLs working

---

## Manual Service Execution

### Service 1: Face Recognition Service

**Run single camera:**
```bash
cd ~/edge_ai_retail_store_mono/client
python main.py --camera cam_entrance
```

**Run all enabled cameras:**
```bash
cd ~/edge_ai_retail_store_mono/client
python main.py
```

**With GPU acceleration (Jetson):**
```bash
cd ~/edge_ai_retail_store_mono/client
./run_gpu.sh --camera cam_entrance
```

**Debug mode:**
```bash
python main.py --camera cam_entrance --debug
```

### Service 2: Live Streaming Service (MediaMTX + Cloudflare Tunnel)

**Automated Setup (Recommended):**

Use the provided script to start both MediaMTX and Cloudflare Tunnel in tmux:

```bash
cd ~/edge_ai_retail_store_mono
./run_live_stream_service.sh
```

This script will:
1. Start MediaMTX in tmux window 0
2. Start Cloudflare Tunnel in tmux window 1
3. Capture and display the tunnel URL
4. Save the URL to `/tmp/cloudflare_tunnel_url.txt`

Example output:
```
Cloudflare Tunnel URL: https://abc-def-ghi-jkl.trycloudflare.com

Camera HLS streams will be available at:
  https://abc-def-ghi-jkl.trycloudflare.com/cam_entrance/index.m3u8
  https://abc-def-ghi-jkl.trycloudflare.com/cam_exit/index.m3u8
```

**Update Database with Tunnel URL:**

```bash
# Automatically uses saved URL from /tmp/cloudflare_tunnel_url.txt
./update_camera_stream_url.sh

# Or specify URL manually
./update_camera_stream_url.sh https://abc-def-ghi-jkl.trycloudflare.com
```

**Manual Setup (Alternative):**

If you prefer to run services manually:

```bash
# Terminal 1 (or tmux window 0): Start MediaMTX
cd ~
./mediamtx

# Terminal 2 (or tmux window 1): Start Cloudflare Tunnel
cloudflared tunnel --url http://localhost:8888

# Copy the tunnel URL from output and update database manually
```

**Tmux Management:**

```bash
# Attach to tmux session
tmux attach -t live_stream

# Switch between windows
# Ctrl+B then 0 (MediaMTX)
# Ctrl+B then 1 (Cloudflare)

# Detach from tmux (services keep running)
# Ctrl+B then D

# Stop all services
tmux kill-session -t live_stream
```

---

## Systemd Services (Auto-Start on Boot)

For production, run services as systemd services that automatically start on boot and restart on failure.

### 1. Face Recognition Service

#### Create Service File

```bash
sudo nano /etc/systemd/system/face-recognition.service
```

**For CPU-only:**
```ini
[Unit]
Description=Face Recognition Service
After=network.target

[Service]
Type=simple
User=mafiq
WorkingDirectory=/home/mafiq/edge_ai_retail_store_mono/client
ExecStart=/usr/bin/python3 main.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

**For GPU (Jetson with cuDNN):**
```ini
[Unit]
Description=Face Recognition Service
After=network.target

[Service]
Type=simple
User=mafiq
WorkingDirectory=/home/mafiq/edge_ai_retail_store_mono/client
Environment="LD_LIBRARY_PATH=/home/mafiq/cudnn8/cudnn-linux-aarch64-8.9.5.30_cuda12-archive/lib"
ExecStart=/usr/bin/python3 main.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

**Adjust these values:**
- `User=mafiq` - your username
- `WorkingDirectory=/home/mafiq/edge_ai_retail_store_mono/client` - your project path
- `LD_LIBRARY_PATH=...` - your cuDNN path (only for GPU)
- `ExecStart=/usr/bin/python3 main.py` - add `--camera cam_entrance` for specific camera

#### Enable and Start

```bash
# Reload systemd
sudo systemctl daemon-reload

# Enable auto-start on boot
sudo systemctl enable face-recognition.service

# Start service now
sudo systemctl start face-recognition.service

# Check status
sudo systemctl status face-recognition.service
```

#### Service Management

```bash
# View real-time logs
sudo journalctl -u face-recognition.service -f

# View last 100 lines
sudo journalctl -u face-recognition.service -n 100

# Restart service
sudo systemctl restart face-recognition.service

# Stop service
sudo systemctl stop face-recognition.service

# Disable auto-start
sudo systemctl disable face-recognition.service
```

---

### 2. MediaMTX Live Streaming Service

#### Create Service File

```bash
sudo nano /etc/systemd/system/mediamtx.service
```

```ini
[Unit]
Description=MediaMTX RTSP to HLS Streaming Service
After=network.target

[Service]
Type=simple
User=mafiq
WorkingDirectory=/home/mafiq
ExecStart=/home/mafiq/mediamtx
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

**Adjust these values:**
- `User=mafiq` - your username
- `WorkingDirectory=/home/mafiq` - directory containing `mediamtx` binary and `mediamtx.yml`
- `ExecStart=/home/mafiq/mediamtx` - full path to mediamtx binary

#### Enable and Start

```bash
# Reload systemd
sudo systemctl daemon-reload

# Enable auto-start on boot
sudo systemctl enable mediamtx.service

# Start service now
sudo systemctl start mediamtx.service

# Check status
sudo systemctl status mediamtx.service
```

#### Service Management

```bash
# View real-time logs
sudo journalctl -u mediamtx.service -f

# View last 100 lines
sudo journalctl -u mediamtx.service -n 100

# Restart service
sudo systemctl restart mediamtx.service

# Stop service
sudo systemctl stop mediamtx.service

# Disable auto-start
sudo systemctl disable mediamtx.service
```

---

### 3. Cloudflare Tunnel Service (Optional)

If you need remote access to MediaMTX streams:

#### Create Service File

```bash
sudo nano /etc/systemd/system/cloudflare-tunnel.service
```

```ini
[Unit]
Description=Cloudflare Tunnel for MediaMTX
After=network.target mediamtx.service

[Service]
Type=simple
User=mafiq
ExecStart=/usr/local/bin/cloudflared tunnel --url http://localhost:8888
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

#### Enable and Start

```bash
sudo systemctl daemon-reload
sudo systemctl enable cloudflare-tunnel.service
sudo systemctl start cloudflare-tunnel.service
sudo systemctl status cloudflare-tunnel.service
```

**Note**: The tunnel URL will change on each restart. For persistent URLs, set up a named tunnel with Cloudflare.

---

## Quick Commands

### Start All Services

```bash
sudo systemctl start face-recognition.service
sudo systemctl start mediamtx.service
sudo systemctl start cloudflare-tunnel.service  # if using
```

### Stop All Services

```bash
sudo systemctl stop face-recognition.service
sudo systemctl stop mediamtx.service
sudo systemctl stop cloudflare-tunnel.service  # if using
```

### Restart All Services

```bash
sudo systemctl restart face-recognition.service
sudo systemctl restart mediamtx.service
sudo systemctl restart cloudflare-tunnel.service  # if using
```

### Check Status of All Services

```bash
sudo systemctl status face-recognition.service
sudo systemctl status mediamtx.service
sudo systemctl status cloudflare-tunnel.service  # if using
```

### View All Service Logs

```bash
# Face recognition
sudo journalctl -u face-recognition.service -f

# MediaMTX
sudo journalctl -u mediamtx.service -f

# Cloudflare tunnel
sudo journalctl -u cloudflare-tunnel.service -f
```

---

## Verification

### Verify Face Recognition is Running

```bash
# Check process
ps aux | grep python | grep main.py

# Check logs
sudo journalctl -u face-recognition.service -n 50

# Expected log output:
# "Initializing InsightFace model..."
# "Processing resolution: 1280x720"
# "Visitor counting started. Waiting for faces..."
```

### Verify MediaMTX is Running

```bash
# Check process
ps aux | grep mediamtx

# Check HLS stream is accessible
curl http://localhost:8888/cam_entrance/index.m3u8

# Should return HLS playlist
```

### Verify Cloudflare Tunnel is Running

```bash
# Check process
ps aux | grep cloudflared

# Check logs for tunnel URL
sudo journalctl -u cloudflare-tunnel.service -n 20 | grep trycloudflare.com
```

---

## Auto-Start on Boot Behavior

With systemd services enabled:

1. **Jetson boots up**
2. Network initializes (`After=network.target`)
3. **face-recognition.service** starts automatically
4. **mediamtx.service** starts automatically
5. **cloudflare-tunnel.service** starts automatically (if enabled)

If any service crashes:
- Systemd waits 10 seconds (`RestartSec=10`)
- Automatically restarts the service (`Restart=always`)

---

## Troubleshooting

### Service Won't Start

```bash
# Check service status
sudo systemctl status face-recognition.service

# View detailed logs
sudo journalctl -u face-recognition.service -n 100 --no-pager

# Test manually
cd ~/edge_ai_retail_store_mono/client
python main.py --camera cam_entrance
```

### Service Keeps Restarting

```bash
# Check logs for errors
sudo journalctl -u face-recognition.service -f

# Common issues:
# - Wrong WorkingDirectory path
# - Wrong User
# - Missing dependencies
# - Camera not accessible
# - API server not reachable
```

### Camera Not Detected

```bash
# Test RTSP stream
ffplay rtsp://admin:password@192.168.1.100:554/stream

# Check network connectivity
ping 192.168.1.100

# Verify cameras.yaml configuration
cat ~/edge_ai_retail_store_mono/client/cameras.yaml
```

### MediaMTX Not Streaming

```bash
# Check MediaMTX logs
sudo journalctl -u mediamtx.service -n 100

# Test RTSP source
ffplay rtsp://admin:password@192.168.1.100:554/stream

# Check mediamtx.yml configuration
cat ~/mediamtx.yml
```

---

## Performance Monitoring

```bash
# CPU and memory usage
htop

# GPU usage (Jetson only)
tegrastats

# Disk space
df -h

# Network usage
iftop
```

---

## Updating Services

After code changes:

```bash
# Pull latest code
cd ~/edge_ai_retail_store_mono
git pull

# Update Python dependencies
cd client
pip install -r requirements.txt --upgrade

# Restart services
sudo systemctl restart face-recognition.service
sudo systemctl restart mediamtx.service
```

---

*For initial setup, see `SETUP.md`*
*For architecture details, see `ONBOARDING.md`*
