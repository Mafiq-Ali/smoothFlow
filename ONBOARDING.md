# Edge AI Retail Store - Project Onboarding Guide

This document provides a comprehensive walkthrough of the project architecture, components, and data flow. It is designed to onboard new developers onto the codebase.

---

## Table of Contents

1. [Project Overview](#project-overview)
2. [Architecture Diagram](#architecture-diagram)
3. [Directory Structure](#directory-structure)
4. [Client (Edge Device - Python)](#client-edge-device---python)
5. [Server (Backend - Node.js/Express)](#server-backend---nodejsexpress)
6. [Frontend (React Dashboard)](#frontend-react-dashboard)
7. [Database Schema](#database-schema)
8. [Data Flow](#data-flow)
9. [Environment Setup](#environment-setup)
10. [Running the System](#running-the-system)
11. [Key Configuration Files](#key-configuration-files)

---

## Project Overview

This is a **retail store AI system** with three main capabilities:

1. **Face Recognition & Visitor Tracking** - Detects customers via RTSP cameras, extracts face embeddings, and tracks new vs returning visitors
2. **Live Video Streaming** - Streams camera feeds to the dashboard via MediaMTX (RTSP → HLS)
3. **Inventory Management** - Manages store inventory with AI-powered image analysis (OpenAI Vision)

The system follows an **edge-cloud architecture**:
- **Edge Device** (Jetson Orin Nano): Runs Python face detection/recognition, sends embeddings to server
- **Cloud Server** (Vercel/Node.js): Stores customer data, performs embedding matching, serves dashboard
- **Dashboard** (React): Web UI for managers to view analytics, customers, inventory, and live feeds

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              EDGE DEVICE (Jetson)                           │
│  ┌──────────────┐    ┌─────────────────┐    ┌──────────────────────────┐   │
│  │ RTSP Camera  │───▶│  visitor_counter │───▶│  API Client              │   │
│  │ (IP Camera)  │    │  - YuNet detect  │    │  POST /api/edge/identify │   │
│  └──────────────┘    │  - InsightFace   │    └───────────┬──────────────┘   │
│                      │  - Quality Score │                │                  │
│                      └─────────────────┘                │                  │
└──────────────────────────────────────────────────────────┼──────────────────┘
                                                           │
                                                           ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                              CLOUD SERVER (Vercel)                          │
│  ┌─────────────────┐    ┌──────────────────┐    ┌────────────────────────┐ │
│  │  Express API    │───▶│  Drizzle ORM     │───▶│  PostgreSQL (Supabase) │ │
│  │  - edgeRoutes   │    │  - matching.ts   │    │  - customers           │ │
│  │  - routes.ts    │    │  - dbStorage.ts  │    │  - inventory_items     │ │
│  └─────────────────┘    └──────────────────┘    │  - users, locations    │ │
│                                                  └────────────────────────┘ │
└──────────────────────────────────────────────────────────┬──────────────────┘
                                                           │
                                                           ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                              FRONTEND (React)                               │
│  ┌─────────────────┐    ┌──────────────────┐    ┌────────────────────────┐ │
│  │  Dashboard.tsx  │    │  HLSPlayer.tsx   │    │  InventoryUploadModal  │ │
│  │  - Loyalty tab  │    │  - Live streams  │    │  - OpenAI Vision       │ │
│  │  - Analytics    │    │  - MediaMTX HLS  │    │  - Image analysis      │ │
│  └─────────────────┘    └──────────────────┘    └────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Directory Structure

```
edge_ai_retail_store_mono/
├── client/                     # Edge device (Python) - runs on Jetson
│   ├── main.py                 # Entry point - spawns camera workers
│   ├── visitor_counter.py      # Main face recognition loop
│   ├── face_recognition.py     # InsightFace embedding extraction
│   ├── frame_quality.py        # YuNet detection + quality scoring
│   ├── api_client.py           # HTTP client for server API
│   ├── camera_manager.py       # Camera config loader
│   ├── config.py               # All hyperparameters
│   ├── cameras.yaml            # Camera definitions
│   └── requirements.txt        # Python dependencies
│
├── server/                     # Cloud server (Node.js/TypeScript)
│   ├── server/                 # Backend Express API
│   │   ├── index.ts            # Server entry point
│   │   ├── routes.ts           # Dashboard API routes
│   │   ├── edgeRoutes.ts       # Edge device API (/api/edge/*)
│   │   ├── matching.ts         # Cosine similarity matching
│   │   ├── dbStorage.ts        # Database operations (Drizzle)
│   │   ├── openai.ts           # OpenAI Vision for inventory
│   │   └── storage.ts          # IStorage interface
│   │
│   ├── shared/                 # Shared types
│   │   └── schema.ts           # Database schema (Drizzle + Zod)
│   │
│   ├── client/                 # Frontend React app
│   │   └── src/
│   │       ├── App.tsx         # Router and providers
│   │       ├── pages/
│   │       │   ├── Dashboard.tsx   # Main dashboard
│   │       │   ├── Admin.tsx       # Admin panel
│   │       │   └── Login.tsx       # Authentication
│   │       ├── components/
│   │       │   ├── HLSPlayer.tsx   # Live stream player
│   │       │   └── InventoryUploadModal.tsx
│   │       └── contexts/
│   │           ├── AuthContext.tsx
│   │           └── LocationContext.tsx
│   │
│   └── package.json            # Node dependencies
│
└── ONBOARDING.md               # This file
```

---

## Client (Edge Device - Python)

The client runs on a **Jetson Orin Nano** (or Mac for development) and performs real-time face detection and recognition.

### Key Files

| File | Purpose |
|------|---------|
| `main.py` | Entry point. Loads `cameras.yaml`, spawns worker processes per camera |
| `visitor_counter.py` | Main detection loop. Captures frames, scores quality, extracts embeddings, calls API |
| `face_recognition.py` | InsightFace wrapper. Extracts 512-dim face embeddings |
| `frame_quality.py` | YuNet face detection + quality scoring (frontality, size, sharpness) |
| `api_client.py` | HTTP client for `POST /api/edge/identify` |
| `config.py` | All tunable parameters (thresholds, durations, model settings) |
| `cameras.yaml` | Camera definitions (RTSP URLs, per-camera settings) |

### Detection Pipeline

RTSP stream → YuNet detection → Frame capture → Quality scoring → InsightFace embeddings → POST to `/api/edge/identify` → Server matches and returns customer status

### Key Configuration (`config.py`)

```python
# Frame capture
QUALITY_CAPTURE_DURATION_SEC = 0.8  # Capture window after face detected
QUALITY_FRAME_SKIP = 1              # Keep every Nth frame
FRAMES_SKIP_START = 1               # Skip first N frames
FRAMES_SKIP_END = 10                # Skip last N frames

# Quality thresholds
MIN_DET_CONF = 0.8                  # YuNet detection confidence
MIN_QUALITY_SCORE = 500             # Quality score gate (out of 1000)
MIN_DETECTION_SCORE = 0.75          # InsightFace confidence

# Recognition
SIMILARITY_THRESHOLD = 0.50         # Cosine similarity for matching
COOLDOWN_SECONDS = 5                # Wait between detections

# Models
INSIGHTFACE_MODEL = "buffalo_s"     # "buffalo_s" (fast) or "buffalo_l" (accurate)
```

### Running the Client

```bash
cd client
pip install -r requirements.txt
python main.py --camera cam_entrance
```

---

## Server (Backend - Node.js/Express)

The server is a **Node.js/Express** application deployed on **Vercel**. It uses **Drizzle ORM** with **PostgreSQL** (Supabase).

### Key Files

| File | Purpose |
|------|---------|
| `index.ts` | Express app setup, middleware, route registration |
| `routes.ts` | Dashboard API routes (auth, customers, inventory, clips) |
| `edgeRoutes.ts` | Edge device API (`/api/edge/identify`, `/api/edge/health`) |
| `matching.ts` | Cosine similarity matching for face embeddings |
| `dbStorage.ts` | Database operations using Drizzle ORM |
| `openai.ts` | OpenAI Vision API for inventory image analysis |
| `schema.ts` | Database schema definitions (Drizzle + Zod validation) |

### API Endpoints

#### Key API Endpoints

**Edge Device API** (authenticated via `X-API-Key` header):
- `POST /api/edge/identify` - Identify face embedding, returns customer status
- `GET /api/edge/health` - Health check

**Dashboard API** (authenticated via JWT):
- `/api/auth/login` - Login
- `/api/customers` - Customer CRUD operations
- `/api/inventory` - Inventory CRUD operations
- `/api/inventory/analyze` - OpenAI Vision image analysis
- `/api/locations` - Location management

### Authentication

- **Edge devices**: API key in `X-API-Key` header (matches `EDGE_API_KEY` env var)
- **Dashboard users**: JWT token in `Authorization: Bearer <token>` header

---

## Frontend (React Dashboard)

The frontend is a **React** SPA using **Vite**, **TailwindCSS**, and **shadcn/ui** components.

### Key Files

| File | Purpose |
|------|---------|
| `App.tsx` | Router, auth provider, protected routes |
| `Dashboard.tsx` | Main dashboard with tabs (Video, Loyalty, Analytics, Inventory) |
| `Login.tsx` | Login form with CAPTCHA support |
| `Admin.tsx` | Admin panel for user/location management |
| `HLSPlayer.tsx` | HLS.js video player for live streams |
| `InventoryUploadModal.tsx` | Image upload + OpenAI analysis for inventory |
| `AuthContext.tsx` | JWT-based authentication state |
| `LocationContext.tsx` | Multi-location support for owners |

### Dashboard Tabs

1. **Video** - Live camera feeds (HLS via MediaMTX)
2. **Loyalty** - Customer list with visit counts, flags, photos
3. **Analytics** - Charts and statistics
4. **Inventory** - Inventory management with AI image upload


---

## Database Schema

Defined in `server/shared/schema.ts` using Drizzle ORM.

### Tables

| Table | Purpose |
|-------|---------|
| `locations` | Store locations (multi-store support) |
| `users` | Dashboard users with roles |
| `customers` | Tracked customers with face embeddings |
| `cameras` | Camera definitions |
| `video_clips` | Uploaded video clips for review |
| `reviews` | Manager/reviewer decisions on clips |
| `inventory_items` | Store inventory with expiration dates |
| `notifications` | System notifications |

Key fields in `customers` table: `faceId`, `embedding` (512-dim JSON), `points` (visit count), `flag`, `locationId`

---

## Data Flow

**Face Recognition**: Camera → Jetson (detect, extract embedding) → Server (match, store) → Return status

**Inventory Analysis**: Dashboard upload → Server → OpenAI Vision → Return items

---

## Environment Setup

**Edge Device**: `pip install -r client/requirements.txt`

**Server**: `npm install`, create `.env` with `DATABASE_URL`, `EDGE_API_KEY`, `OPENAI_API_KEY`, then `npm run db:push`

---

## Running the System

**Development**: `npm run dev` (server), `python visitor_counter.py --webcam` (client)

**Production**: Deploy server to Vercel, run client as systemd service

**Live Streaming**: Install MediaMTX, configure `mediamtx.yml`, expose via Cloudflare Tunnel

---

## Key Configuration Files

| File | Purpose |
|------|---------|
| `client/config.py` | All Python hyperparameters |
| `client/cameras.yaml` | Camera definitions and per-camera settings |
| `server/.env` | Environment variables (secrets) |
| `server/package.json` | Node dependencies and scripts |
| `~/mediamtx.yml` | MediaMTX streaming configuration |

---

## Summary

| Component | Technology | Location |
|-----------|------------|----------|
| Edge Device | Python, OpenCV, InsightFace | `client/` |
| Backend API | Node.js, Express, Drizzle | `server/server/` |
| Frontend | React, Vite, TailwindCSS | `server/client/` |
| Database | PostgreSQL (Supabase) | Cloud |
| Live Streaming | MediaMTX, HLS.js | External |
| AI Analysis | OpenAI Vision (gpt-4o) | Cloud |

---

*Last updated: December 2024*
