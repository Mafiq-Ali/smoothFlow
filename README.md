# Edge AI Retail Store - Face Recognition System

A full-stack retail AI system for tracking store visitors using facial recognition. Edge devices (Jetson Orin Nano) detect faces and send embeddings to the cloud server for identification.

---

## Features

- **Face Recognition** - Detect and identify returning customers
- **Visit Tracking** - Track customer visit frequency and patterns
- **Live Video Streaming** - View camera feeds in real-time via dashboard
- **AI Inventory Management** - Manage inventory with OpenAI Vision image analysis
- **Multi-Location Support** - Separate customer databases per store
- **Role-Based Access** - Owner, Manager, Reviewer permissions

---

## Architecture

```
Edge Device (Jetson)          Cloud Server (Vercel)         Dashboard (React)
    |                                |                              |
    | RTSP Camera                    | Express API                  | Video Tab
    | YuNet Detection                | PostgreSQL                   | Loyalty Tab
    | InsightFace Embeddings         | Drizzle ORM                  | Analytics
    | POST /api/edge/identify        | Cosine Matching              | Inventory
    |                                |                              |
    +--------------------------------+------------------------------+
```

---

## Tech Stack

**Edge Device:**
- Python 3.10+
- OpenCV (YuNet face detection)
- InsightFace (embedding extraction)
- ONNX Runtime (CPU/GPU)

**Backend:**
- Node.js 18+, Express, TypeScript
- Drizzle ORM
- PostgreSQL (Supabase)

**Frontend:**
- React 18, Vite
- TailwindCSS, shadcn/ui
- HLS.js for live streaming

**Live Streaming:**
- MediaMTX (RTSP to HLS conversion)
- Cloudflare Tunnel (remote access)

---

## Documentation

- **[SETUP.md](SETUP.md)** - Complete setup guide for server and edge device
- **[run_services.md](run_services.md)** - Running services and systemd configuration
- **[ONBOARDING.md](ONBOARDING.md)** - Architecture and code walkthrough

---

## Quick Start

### 1. Server Setup

```bash
cd server
npm install
# Create .env with DATABASE_URL, EDGE_API_KEY, etc.
npm run db:push
npm run dev
```

### 2. Edge Device Setup

```bash
cd client
pip install -r requirements.txt
# Edit cameras.yaml with your camera RTSP URL and server URL
python main.py --validate
python main.py
```

### 3. Access Dashboard

Open `http://localhost:3001` and login with `owner/owner123`

---

## Auto-Start Services on Boot

For production deployment with auto-restart on Jetson boot:

```bash
# Create systemd service for face recognition
sudo nano /etc/systemd/system/face-recognition.service

# Create systemd service for MediaMTX
sudo nano /etc/systemd/system/mediamtx.service

# Enable and start
sudo systemctl enable face-recognition.service
sudo systemctl enable mediamtx.service
sudo systemctl start face-recognition.service
sudo systemctl start mediamtx.service
```

See [run_services.md](run_services.md) for complete systemd configuration.

---

## Project Structure

```
edge_ai_retail_store_mono/
├── client/                     # Edge device (Python)
│   ├── main.py                 # Entry point
│   ├── visitor_counter.py      # Face recognition loop
│   ├── face_recognition.py     # InsightFace wrapper
│   ├── frame_quality.py        # YuNet detection + quality scoring
│   ├── api_client.py           # HTTP client for server
│   ├── camera_manager.py       # Camera config loader
│   ├── config.py               # Hyperparameters
│   ├── cameras.yaml            # Camera definitions
│   └── requirements.txt        # Python dependencies
│
├── server/                     # Cloud server (Node.js)
│   ├── server/                 # Backend
│   │   ├── index.ts            # Server entry point
│   │   ├── routes.ts           # Dashboard API routes
│   │   ├── edgeRoutes.ts       # Edge device API
│   │   ├── matching.ts         # Cosine similarity
│   │   ├── dbStorage.ts        # Database operations
│   │   └── openai.ts           # OpenAI Vision integration
│   │
│   ├── shared/
│   │   └── schema.ts           # Database schema (Drizzle)
│   │
│   └── client/                 # Frontend (React)
│       └── src/
│           ├── App.tsx
│           ├── pages/Dashboard.tsx
│           └── components/
│
├── SETUP.md                    # Setup guide
├── run_services.md             # Service management
└── ONBOARDING.md               # Architecture guide
```

---

## Key Configuration Files

| File | Purpose |
|------|---------|
| `client/cameras.yaml` | Camera RTSP URLs and settings |
| `client/config.py` | Face recognition hyperparameters |
| `server/.env` | Server environment variables |
| `~/mediamtx.yml` | MediaMTX streaming configuration |

---

## License

MIT
