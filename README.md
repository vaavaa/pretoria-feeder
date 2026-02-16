# Frigate YouTube — Bird Detection on Feeder Live Stream

Connect **YouTube live** to **Frigate NVR**: bird detection (YOLOv9 ONNX), zones, alerts, recording.  
Pipeline: **YouTube → streamlink/ffmpeg → MediaMTX (RTSP) → Frigate**.

---

## Documentation (choose language)

| Language | Readme |
|----------|--------|
| **English** | [README-en.md](README-en.md) — full setup, config, troubleshooting |
| **Русский** | [README-ru.md](README-ru.md) — полная инструкция на русском |

---

## Branches

| Branch | Description |
|--------|-------------|
| **main** (this branch) | Frigate + YouTube → RTSP; detection via **YOLOv9-s ONNX** (COCO, class `bird`). |
| **[feature/yolo-world-detector](https://github.com/vaavaa/pretoria-feeder/tree/feature/yolo-world-detector)** | Same pipeline + **YOLO-World** microservice: open-vocabulary detection (e.g. `bird`, `squirrel`), Deepstack-format API. |

Switch to `feature/yolo-world-detector` if you want the optional YOLO-World detector instead of or alongside ONNX.

---

## Keywords (for search indexing)

**frigate** **frigate nvr** **youtube live** **youtube stream** **rtsp** **streamlink** **mediamtx** **bird detection** **yolo** **yolov9** **onnx** **object detection** **feeder cam** **bird feeder** **live stream** **docker** **docker compose** **nvr** **home surveillance** **nvenc** **ffmpeg** **coco**

---

## Quick links

- **Frigate:** [frigate.video](https://frigate.video/)
- **MediaMTX:** RTSP/WebRTC server
