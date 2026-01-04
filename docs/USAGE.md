# Daily Usage Guide

Complete guide for operating the Edge AI Retail Store system.

---

## Quick Start

### First Time Setup

Run this once to install services:

```bash
cd ~/zmisc/edge_ai_retail_store_mono
./scripts/install_services.sh
```

### Start Everything

```bash
./scripts/start_services.sh
```

This starts all services and updates the database automatically.

### Stop Everything

```bash
./scripts/stop_services.sh
```

---

## Managing Services

### Start Services

```bash
cd ~/zmisc/edge_ai_retail_store_mono
./scripts/start_services.sh
```

**What this does:**
- Starts face recognition
- Starts MediaMTX (video streaming)
- Starts Cloudflare tunnel (remote access)
- Captures tunnel URL
- Updates database with stream URL

**When to use:** After reboot, or when services are stopped.

### Stop Services

```bash
cd ~/zmisc/edge_ai_retail_store_mono
./scripts/stop_services.sh
```

**What this does:**
- Stops all three services cleanly

**When to use:** Before system shutdown, or when troubleshooting.

### Restart Services

```bash
cd ~/zmisc/edge_ai_retail_store_mono
./scripts/stop_services.sh
./scripts/start_services.sh
```

**When to use:** After changing configuration, or if services are misbehaving.

### Auto-Start on Boot

Services automatically start when the system boots. No action needed.

To verify:
```bash
sudo systemctl status face-recognition.service
```

Should show: `Active: active (running)`

---

## Checking System Health

### Quick Health Check

Run this single command to check everything:

```bash
echo "=== Service Status ==="
sudo systemctl is-active face-recognition.service mediamtx.service cloudflare-tunnel.service

echo -e "\n=== Recent Detections ==="
sudo journalctl -u face-recognition.service --since "5 minutes ago" --no-pager | grep -E "NEW|RETURNING" | tail -5

echo -e "\n=== Tunnel URL ==="
cat /tmp/cloudflare_tunnel_url.txt

echo -e "\n=== Stream Test ==="
curl -I http://localhost:8888/cam_entrance/index.m3u8 2>&1 | head -1
```

**Expected output:**
```
=== Service Status ===
active
active
active

=== Recent Detections ===
NEW visitor #123 enrolled
RETURNING visitor #45

=== Tunnel URL ===
https://xxx-xxx-xxx-xxx.trycloudflare.com

=== Stream Test ===
HTTP/1.1 200 OK
```

### Check Individual Services

```bash
# Check if running
sudo systemctl status face-recognition.service
sudo systemctl status mediamtx.service
sudo systemctl status cloudflare-tunnel.service
```

**Status meanings:**
- `active (running)` = Working normally ✅
- `inactive (dead)` = Stopped ⏸️
- `failed` = Crashed ❌

---

## Viewing Logs

### Live Logs (Follow Mode)

**Face recognition:**
```bash
sudo journalctl -u face-recognition.service -f
```

**Video streaming:**
```bash
sudo journalctl -u mediamtx.service -f
```

**Cloudflare tunnel:**
```bash
sudo journalctl -u cloudflare-tunnel.service -f
```

Press `Ctrl+C` to stop viewing.

### Recent Logs

**Last 50 lines:**
```bash
sudo journalctl -u face-recognition.service -n 50
```

**Last hour:**
```bash
sudo journalctl -u face-recognition.service --since "1 hour ago"
```

**Search for detections:**
```bash
sudo journalctl -u face-recognition.service -n 100 --no-pager | grep -E "NEW|RETURNING"
```

### What Good Logs Look Like

**Face recognition:**
```
✅ API connection successful
✅ Connected to camera
✅ NEW visitor #123 enrolled
✅ RETURNING visitor #45
```

**MediaMTX:**
```
✅ configuration loaded from /home/mafiq/mediamtx.yml
✅ [HLS] listener opened on 0.0.0.0:8888
✅ [RTSP] listener opened on :8554
```

**Cloudflare tunnel:**
```
✅ https://xxx-xxx-xxx-xxx.trycloudflare.com
✅ Registered tunnel connection
```

### What Bad Logs Look Like

**Face recognition:**
```
❌ Lost connection - Camera or network issues
❌ API not reachable - Server connection problem
❌ Cannot connect to camera - Camera offline
```

---

## Verifying Everything Works

### 1. Services Are Running

```bash
sudo systemctl is-active face-recognition.service mediamtx.service cloudflare-tunnel.service
```

All should show `active`.

### 2. Face Recognition is Detecting

Walk in front of the camera, then check:

```bash
sudo journalctl -u face-recognition.service -n 20 --no-pager | grep -E "NEW|RETURNING"
```

Should show recent detections within 5-10 seconds.

### 3. Video Stream is Working

**Test locally:**
```bash
curl -I http://localhost:8888/cam_entrance/index.m3u8
```

Should return `HTTP/1.1 200 OK`.

**Test via tunnel:**
```bash
TUNNEL_URL=$(cat /tmp/cloudflare_tunnel_url.txt)
curl -I $TUNNEL_URL/cam_entrance/index.m3u8
```

Should return `HTTP/2 200`.

### 4. Dashboard Shows Data

1. Open dashboard in web browser
2. Go to **Video** tab → Should see live camera feed
3. Go to **Loyalty** tab → Should see customer entries
4. Walk in front of camera → New entry appears within 10 seconds

---

## Common Tasks

### Get Current Tunnel URL

```bash
cat /tmp/cloudflare_tunnel_url.txt
```

### Restart After Config Change

If you edited `cameras.yaml`:

```bash
sudo systemctl restart face-recognition.service
```

### Check Camera Connection

```bash
sudo journalctl -u face-recognition.service -n 20 | grep -E "camera|Connected"
```

Look for `Connected to camera`.

### Test Camera Manually

```bash
cd ~/zmisc/edge_ai_retail_store_mono/client
python main.py --camera cam_entrance
```

Press `Ctrl+C` to stop.

---

## Troubleshooting

### Service Won't Start

**Check status:**
```bash
sudo systemctl status face-recognition.service
```

**View errors:**
```bash
sudo journalctl -u face-recognition.service -n 50
```

**Common fixes:**
- Check camera IP in `cameras.yaml`
- Verify internet connection
- Restart: `./scripts/stop_services.sh && ./scripts/start_services.sh`

### No Video in Dashboard

**Check services:**
```bash
sudo systemctl status mediamtx.service cloudflare-tunnel.service
```

**Get tunnel URL:**
```bash
cat /tmp/cloudflare_tunnel_url.txt
```

**Fix:**
```bash
./scripts/stop_services.sh
./scripts/start_services.sh
```

This updates the database with the new tunnel URL.

### Face Recognition Not Detecting

**Check logs:**
```bash
sudo journalctl -u face-recognition.service -f
```

**Common causes:**
- Camera view blocked or too dark
- Person too far from camera (>10 feet)
- Person not facing camera
- Camera disconnected

**Fix:**
- Adjust camera angle/lighting
- Check camera power and network
- Restart service: `sudo systemctl restart face-recognition.service`

### Camera Connection Lost

**Check camera is reachable:**
```bash
ping 10.0.0.227  # Replace with your camera IP
```

**Test RTSP stream:**
```bash
ffplay rtsp://admin:password@10.0.0.227:554/stream
```

**Fix:**
- Use ethernet instead of WiFi
- Check camera power supply
- Verify camera is on same network

---

## Advanced

### Disable Auto-Start

```bash
sudo systemctl disable face-recognition.service
sudo systemctl disable mediamtx.service
sudo systemctl disable cloudflare-tunnel.service
```

### Re-Enable Auto-Start

```bash
sudo systemctl enable face-recognition.service
sudo systemctl enable mediamtx.service
sudo systemctl enable cloudflare-tunnel.service
```

### View All Configuration

```bash
cat ~/zmisc/edge_ai_retail_store_mono/client/cameras.yaml
```

---

## Command Reference

| Task | Command |
|------|---------|
| Start all services | `./scripts/start_services.sh` |
| Stop all services | `./scripts/stop_services.sh` |
| Check status | `sudo systemctl status face-recognition.service` |
| View live logs | `sudo journalctl -u face-recognition.service -f` |
| Get tunnel URL | `cat /tmp/cloudflare_tunnel_url.txt` |
| Quick health check | See "Quick Health Check" section above |

---

*For initial setup on a new device, see [CONFIGURE_FROM_SCRATCH.md](CONFIGURE_FROM_SCRATCH.md)*
