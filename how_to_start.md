# How to Start - Quick Start Guide

This guide walks you through getting the system running from scratch.

---

## Prerequisites

### Hardware
- **Edge Device**: Jetson Orin Nano (or Mac/Linux for development)
- **Camera**: IP camera with RTSP stream support
- **Server**: Any machine with Node.js 18+ (or use Vercel for deployment)

### Software
- **Edge Device**: Python 3.10+, pip
- **Server**: Node.js 18+, npm
- **Database**: PostgreSQL (we use Supabase)

---

## Step 1: Clone the Repository

```bash
git clone <repository-url>
cd edge_ai_retail_store_mono
```

---

## Step 2: Set Up the Server (Backend + Frontend)

### 2.1 Install Dependencies

```bash
cd server
npm install
```

### 2.2 Configure Environment Variables

Create a `.env` file in the `server/` directory:

```bash
# Database
DATABASE_URL=postgresql://user:password@host:5432/database

# Session & Auth
SESSION_SECRET=your-random-secret-key-change-this
EDGE_API_KEY=dev-edge-api-key-change-in-production

# OpenAI (for inventory image analysis)
OPENAI_API_KEY=sk-...

# reCAPTCHA (optional, for login security)
RECAPTCHA_SECRET_KEY=...
RECAPTCHA_SITE_KEY=...

# Environment
NODE_ENV=development
```

**Getting a Database:**
1. Sign up at [Supabase](https://supabase.com)
2. Create a new project
3. Copy the connection string from Settings → Database
4. Use it as `DATABASE_URL`

### 2.3 Initialize Database

```bash
npm run db:push
```

This creates all tables defined in `server/shared/schema.ts`.

### 2.4 Start the Development Server

```bash
npm run dev
```

This starts:
- **Backend API** on `http://localhost:5000`
- **Frontend** on `http://localhost:3001`

Open `http://localhost:3001` in your browser. You should see the login page.

**Default credentials:**
- Username: `owner`
- Password: `owner123`

---

## Step 3: Set Up the Edge Device (Face Recognition)

### 3.1 Install Python Dependencies

```bash
cd client
pip install -r requirements.txt
```

**For Jetson Orin Nano with GPU:**
See `client/requirements.txt` for cuDNN 8 setup instructions, then:
```bash
./run_gpu.sh --debug
```

### 3.2 Configure Camera

Edit `client/cameras.yaml`:

```yaml
location:
  id: 1
  name: "Store Downtown"

api:
  base_url: "http://localhost:5000"  # Change to your server URL
  key: "dev-edge-api-key"            # Must match EDGE_API_KEY in server .env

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

**Don't have an RTSP camera?** Use your webcam for testing:
```bash
python visitor_counter.py --webcam --debug
```

### 3.3 Test the Connection

```bash
# Validate configuration
python main.py --validate

# List configured cameras
python main.py --list
```

### 3.4 Run Face Recognition

```bash
# Run specific camera
python main.py --camera cam_entrance

# Or run all enabled cameras
python main.py
```

The system will detect faces, extract embeddings, and send them to the server for identification.

---

## Step 4: View the Dashboard

Open `http://localhost:3001` and log in.

### Dashboard Tabs

1. **Video** - Live camera feeds (requires MediaMTX setup, see below)
2. **Loyalty** - List of detected customers with visit counts
3. **Analytics** - Charts and statistics
4. **Inventory** - Manage store inventory

Go to the **Loyalty** tab to see detected customers with photos, visit counts, and timestamps.

---

## Step 5: (Optional) Set Up Live Streaming

To view live camera feeds in the dashboard, you need MediaMTX.

### 5.1 Install MediaMTX

```bash
# Download from https://github.com/bluenviron/mediamtx/releases
wget https://github.com/bluenviron/mediamtx/releases/download/v1.5.0/mediamtx_v1.5.0_linux_amd64.tar.gz
tar -xzf mediamtx_v1.5.0_linux_amd64.tar.gz
```

### 5.2 Configure MediaMTX

Create `~/mediamtx.yml`:

```yaml
paths:
  cam_entrance:
    source: rtsp://admin:password@192.168.1.100:554/stream
    sourceOnDemandStartTimeout: 20s
    sourceOnDemandCloseAfter: 60s
```

### 5.3 Run MediaMTX

```bash
./mediamtx
```

MediaMTX converts RTSP to HLS at `http://localhost:8888/cam_entrance`

### 5.4 Expose via Cloudflare Tunnel (for remote access)

```bash
cloudflared tunnel --url http://localhost:8888
```

Copy the generated URL (e.g., `https://abc123.trycloudflare.com`) and update the camera stream URL in the dashboard.

---

## Step 6: Test the Full System

### Test Face Recognition

1. Stand in front of the camera
2. Wait for detection (~5 seconds)
3. Check the terminal logs:
   ```
   Face detected (conf=0.95)! Starting capture...
   Captured 12 frames
   Best frame score: 850/1000
   → NEW visitor #1 enrolled
   ```
4. Check the dashboard **Loyalty** tab - you should see yourself listed

Walk away and return after 5 seconds. The system should recognize you as a returning visitor.

---

## Troubleshooting

### Edge Device Issues

**"No face detected"** - Check camera angle/lighting, lower `MIN_DET_CONF` in `config.py`

**"Low quality score"** - Lower `MIN_QUALITY_SCORE` in `config.py`

**"API error"** - Verify `api.base_url` in `cameras.yaml` and `EDGE_API_KEY` match

### Server Issues

**"Database connection failed"** - Check `DATABASE_URL` in `.env`, run `npm run db:push`

**"OPENAI_API_KEY is not set"** - Only needed for inventory analysis

### Dashboard Issues

**"Not authenticated"** - Clear browser cookies and log in again

**"Live stream not loading"** - Ensure MediaMTX is running

---

## Quick Commands Reference

```bash
# Server
cd server
npm run dev              # Development mode
npm run build            # Build for production
npm start                # Run production build
npm run db:push          # Update database schema

# Edge Device
cd client
python main.py --list                    # List cameras
python main.py --validate                # Validate config
python main.py --camera cam_entrance     # Run specific camera
python visitor_counter.py --webcam       # Test with webcam
python visitor_counter.py --webcam --debug  # Debug mode
```

---

*For detailed architecture and code walkthrough, see `ONBOARDING.md`*
