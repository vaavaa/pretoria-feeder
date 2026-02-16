"""
YOLO-World детектор с API в формате Deepstack для Frigate.
Принимает изображение, прогоняет YOLO-World (классы задаются через env),
делает NMS и возвращает ответ в формате Deepstack.
Оптимизации: inference в пуле потоков, декодирование через OpenCV, настраиваемый imgsz.
"""
import asyncio
import os
from contextlib import asynccontextmanager

import cv2
import numpy as np
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.responses import JSONResponse

# Классы и модель загружаются при старте
MODEL = None
CLASSES: list[str] = []
IMGSZ = 640  # размер входа модели (меньше = быстрее, больше = точнее)


def get_classes() -> list[str]:
    """Классы для детекции из env (через запятую), по умолчанию bird."""
    raw = os.getenv("YOLO_WORLD_CLASSES", "bird")
    return [s.strip().lower() for s in raw.split(",") if s.strip()]


def load_model():
    global MODEL, CLASSES, IMGSZ
    from ultralytics import YOWorld

    model_name = os.getenv("YOLO_WORLD_MODEL", "yolov8s-worldv2.pt")
    CLASSES = get_classes()
    IMGSZ = int(os.getenv("YOLO_WORLD_IMGSZ", "640"))
    MODEL = YOWorld(model_name)
    MODEL.set_classes(CLASSES)


@asynccontextmanager
async def lifespan(app: FastAPI):
    load_model()
    yield


app = FastAPI(
    title="YOLO-World Detector",
    description="Deepstack-compatible object detection API using YOLO-World",
    version="0.1.0",
    lifespan=lifespan,
)


def bytes_to_bgr(raw: bytes) -> np.ndarray:
    """Декодирование изображения из bytes в BGR (один проход, без PIL)."""
    arr = np.frombuffer(raw, dtype=np.uint8)
    img = cv2.imdecode(arr, cv2.IMREAD_COLOR)
    if img is None:
        raise ValueError("Invalid image data")
    return img


def _run_inference(img_bgr: np.ndarray, min_confidence: float):
    """Синхронный inference (вызывается из пула потоков)."""
    return MODEL.predict(
        img_bgr,
        conf=min_confidence,
        imgsz=IMGSZ,
        verbose=False,
        stream=False,
    )


def deepstack_predictions(boxes: np.ndarray, scores: np.ndarray, class_ids: np.ndarray) -> list[dict]:
    """Конвертация выхода YOLO в формат Deepstack."""
    n = len(boxes)
    if n == 0:
        return []
    out = []
    for i in range(n):
        x1, y1, x2, y2 = boxes[i]
        cid = int(class_ids[i])
        label = CLASSES[cid] if cid < len(CLASSES) else "object"
        out.append({
            "x_min": int(round(x1)),
            "y_min": int(round(y1)),
            "x_max": int(round(x2)),
            "y_max": int(round(y2)),
            "label": label,
            "confidence": float(scores[i]),
        })
    return out


@app.post("/v1/vision/detection")
async def vision_detection(
    image: UploadFile = File(..., description="Image file"),
    min_confidence: float = Form(0.25, description="Minimum confidence threshold"),
):
    """
    Deepstack-совместимый endpoint: один файл изображения и опционально min_confidence.
    Возвращает { "success": true, "predictions": [ { label, confidence, x_min, y_min, x_max, y_max } ] }.
    """
    if MODEL is None:
        raise HTTPException(status_code=503, detail="Model not loaded")

    try:
        raw = await image.read()
        img_bgr = bytes_to_bgr(raw)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Invalid image: {e}")

    # Inference в отдельном потоке — не блокируем event loop, выше пропускная способность
    results = await asyncio.to_thread(_run_inference, img_bgr, min_confidence)

    predictions = []
    for r in results:
        if r.boxes is None or len(r.boxes) == 0:
            continue
        xyxy = r.boxes.xyxy.cpu().numpy()
        conf = r.boxes.conf.cpu().numpy()
        cls = r.boxes.cls.cpu().numpy()
        predictions.extend(deepstack_predictions(xyxy, conf, cls))

    return JSONResponse(content={
        "success": True,
        "predictions": predictions,
    })


@app.get("/health")
async def health():
    return {"status": "ok", "model_loaded": MODEL is not None, "classes": CLASSES}


@app.get("/")
async def root():
    return {"service": "yolo-world-detector", "docs": "/docs"}
