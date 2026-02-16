# Frigate YouTube — Bird Detection on Feeder Live Stream

![Frigate live — bird feeder, bird detection](read-me-pic.png)

Open-source project: connect **YouTube live** (feeder stream) to **Frigate NVR** and get bird detection (YOLOv9), zones, alerts, and recording.

Pipeline: **YouTube → youtube-proxy (streamlink + ffmpeg) → MediaMTX (RTSP) → Frigate** (detection: built-in **ONNX** or external **YOLO-World** via Deepstack-format API).

---

## Requirements

- **Docker** and **Docker Compose**
- **YouTube URL** — live stream or 24/7 feeder channel (or any stream for testing)
- **Detection:** by default the **YOLO-World** microservice is used (open-vocabulary, class `bird`). Alternative: built-in Frigate ONNX (requires YOLOv9-s model, see below).
- **NVIDIA GPU** (optional): for Frigate and for encoding in youtube-proxy (NVENC). Without GPU you can run with CPU encoding and CPU detection (slower).

---

## Quick Start

### 1. Clone the repository

```bash
git clone <REPO_URL> frigate-youtube
cd frigate-youtube
```

### 2. Configure environment

```bash
cp .env.example .env
```

Edit **`.env`**:

- **`YOUTUBE_URL`** — stream or video URL. Example:  
  `YOUTUBE_URL=https://www.youtube.com/watch?v=VIDEO_ID`
- Optionally change **`MEDIAMTX_PORT`**, **`FRIGATE_HTTP_PORT`**, and **`TZ`**.
- For **YOLO-World** (default): optionally set **`YOLO_WORLD_CLASSES`** (e.g. `bird,squirrel`), **`YOLO_WORLD_IMGSZ`** (640 faster/accurate, 320 — faster), **`YOLO_WORLD_MODEL`** (default `yolov8s-worldv2.pt`).

### 3. Detection: YOLO-World (default) or ONNX

**Option A — YOLO-World (recommended for birds)**  
Camera `youtube_live` in `config.yml` is set to detector **`yolo_world`**. The **yolo-world-detector** service downloads the Ultralytics model (`yolov8s-worldv2.pt`) on first run. No extra steps.

**Option B — Built-in ONNX (YOLOv9)**  
To use Frigate’s built-in detector, in `config.yml` under camera `youtube_live` → `detect` set **`detector: onnx`**. Then you need the model in `models/` (step 4 below).

### 4. Prepare ONNX model (only when using `onnx` detector)

Frigate expects **`models/yolov9-s-640.onnx`**. Easiest: download the pre-built model:

```bash
./scripts/download-yolov9-s-640.sh
```

If `models/` was created by root (Docker), fix permissions once:

```bash
sudo chown -R $(whoami) ./models
./scripts/download-yolov9-s-640.sh
```

Alternative — build the model from YOLOv9 source (takes longer, requires Docker):

```bash
./scripts/build-yolov9-s-640.sh
```

### 5. Start the stack

```bash
docker compose up -d --build
```

- **Frigate UI:** http://localhost:5000 (or port from `FRIGATE_HTTP_PORT`)
- **RTSP stream:** `rtsp://<host_IP>:8554/youtube` (port from `MEDIAMTX_PORT`)

### 6. Verify

1. In Frigate, camera **youtube_live** should appear and show the stream.
2. In **Review → Alerts / Detections** — alerts for **bird** in the zones (zones are defined in `config.yml`).
3. Adjust zones in the camera settings to match your frame if needed.

---

## Architecture

```
YouTube Live
     │
     ▼
┌─────────────────┐   stdout    ┌──────────────┐
│  youtube-proxy  │────────────▶│   ffmpeg     │  (NVENC or libx264)
│  (streamlink)   │             │  scale+fps   │
└─────────────────┘             └──────┬───────┘
                                        │ RTSP
                                        ▼
                               ┌─────────────────┐
                               │    MediaMTX     │  rtsp://.../youtube
                               └────────┬────────┘
                                        │
                    ┌──────────────────┼──────────────────┐
                    ▼                  ▼                  ▼
           ┌─────────────────┐  ┌─────────────────┐
           │ yolo-world-      │  │     Frigate     │  zones, alerts,
           │ detector        │◀─│  (Deepstack     │  recording, snapshots
           │ (YOLO-World,    │  │   api_url)      │
           │  Deepstack API) │  └─────────────────┘
           └─────────────────┘  Alternative: onnx detector (YOLOv9-s in /models)
```

---

## Configuration

### Environment variables (`.env`)

| Variable | Description |
|----------|-------------|
| `YOUTUBE_URL` | YouTube stream or video URL (required). |
| `RTSP_URL` | Where youtube-proxy publishes the stream. Default `rtsp://mediamtx:8554/youtube`. |
| `VIDEO_ENCODER` | `auto` (NVENC if GPU present), `nvenc`, or `x264`. |
| `MEDIAMTX_PORT` | RTSP port on host (default 8554). |
| `FRIGATE_HTTP_PORT` | Frigate web UI port (default 5000). |
| `TZ` | Timezone for Frigate. |
| **YOLO-World detector** | |
| `YOLO_WORLD_PORT` | Service port on host (default 8000). |
| `YOLO_WORLD_MODEL` | Ultralytics model (default `yolov8s-worldv2.pt`). |
| `YOLO_WORLD_CLASSES` | Comma-separated classes (default `bird`). |
| `YOLO_WORLD_IMGSZ` | Model input size: 320 / 416 / 640 (smaller — faster). |

### Frigate (`config.yml`)

- **Camera:** `youtube_live`, source — `rtsp://mediamtx:8554/youtube`.
- **Detectors:** two — **`onnx`** (built-in, needs `/models/yolov9-s-640.onnx`) and **`yolo_world`** (microservice with Deepstack-format API). Camera `detect.detector` is **`yolo_world`** by default.
- **Zones** (example): `main-feeder`, `left-feeder`, `right-feeder` — adjust coordinates in the UI to your frame.
- **Recording and alerts:** enabled; retention by day and mode is set in `config.yml`.

When changing resolution/source or adding cameras, edit `config.yml` and restart Frigate.

---

## CPU-only (no GPU)

- In **docker-compose**, remove or comment **`gpus: all`** for `youtube-proxy` and `frigate` (and any `deploy.resources.reservations.devices` for frigate if needed).
- In **`.env`** set **`VIDEO_ENCODER=x264`** so encoding uses CPU.
- Frigate will use the ONNX detector on CPU (slower but works). The `stable-tensorrt` image works without GPU too.

---

## Project structure

```
.
├── .env.example          # Environment variables example
├── config.yml            # Frigate config (cameras, zones, detectors, recording)
├── docker-compose.yml    # mediamtx, youtube-proxy, yolo-world-detector, frigate
├── labelmap/
│   └── coco-80.txt       # COCO classes (for onnx detector)
├── models/               # YOLOv9-s ONNX (only when detector: onnx)
├── storage/              # Frigate recordings and data
├── scripts/
│   ├── download-yolov9-s-640.sh   # Download pre-built ONNX model
│   └── build-yolov9-s-640.sh      # Build YOLOv9-s ONNX in Docker
├── yolo-world-detector/  # Detection microservice (Deepstack-format API)
│   ├── app/
│   │   └── main.py       # FastAPI: POST /v1/vision/detection
│   ├── Dockerfile
│   ├── requirements.txt
│   └── README.md
└── youtube-proxy/
    ├── Dockerfile        # FFmpeg (NVENC) + streamlink
    └── start.sh          # streamlink → ffmpeg → RTSP
```

---

## Troubleshooting

- **No picture in Frigate** — ensure the stream at `YOUTUBE_URL` is actually live and that youtube-proxy and mediamtx are running (`docker compose ps`). Open RTSP in VLC: `rtsp://localhost:8554/youtube`.
- **No bird alerts** — check zones in camera settings (does the bird fall inside the polygon). You can temporarily lower `min_score` for `bird` in `config.yml`.
- **youtube-proxy fails with GPU** — if NVIDIA Container Toolkit is missing, set `VIDEO_ENCODER=x264` and remove `gpus: all` from youtube-proxy.
- **YOLO-World detector:** on first run the container downloads the model (~50 MB). Check: `curl http://localhost:8000/health` (port from `YOLO_WORLD_PORT`). If using **onnx** detector, ensure `models/yolov9-s-640.onnx` exists (script `download-yolov9-s-640.sh`).

---

## License and contributions

Project is open source; use and modifications under the repository terms. Suggestions and pull requests welcome.
