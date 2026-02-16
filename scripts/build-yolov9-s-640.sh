#!/bin/bash
# Сборка YOLOv9-s 640x640 ONNX для Frigate.
# Требует: Docker, ~5–15 мин и ~5–10 GB места.
# Результат: models/yolov9-s-640.onnx

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
MODELS_DIR="$PROJECT_DIR/models"
OUTPUT_FILE="yolov9-s-640.onnx"
IMAGE_TAG="yolov9-s-640-build"

echo "Build YOLOv9-s 640x640 ONNX"
echo "Output: $MODELS_DIR/$OUTPUT_FILE"
mkdir -p "$MODELS_DIR"

cd "$PROJECT_DIR"

# --progress=plain: полный вывод (в т.ч. cat export.log), иначе лог экспорта не виден.
# Для полностью чистой сборки: добавь --no-cache после docker build
docker build . --progress=plain --build-arg MODEL_SIZE=s --build-arg IMG_SIZE=640 -t "$IMAGE_TAG" -f- <<'DOCKERFILE'
FROM python:3.11 AS build
RUN apt-get update && apt-get install --no-install-recommends -y git libgl1 cmake build-essential && rm -rf /var/lib/apt/lists/*
COPY --from=ghcr.io/astral-sh/uv:0.8.0 /uv /bin/
WORKDIR /yolov9
RUN git clone --depth 1 https://github.com/WongKinYiu/yolov9.git .
RUN uv pip install --system -r requirements.txt
RUN uv pip install --system onnx==1.18.0 onnxruntime
ARG MODEL_SIZE
ARG IMG_SIZE
ADD https://github.com/WongKinYiu/yolov9/releases/download/v0.1/yolov9-${MODEL_SIZE}-converted.pt /yolov9/yolov9-${MODEL_SIZE}.pt
RUN sed -i "s/ckpt = torch.load(attempt_download(w), map_location='cpu')/ckpt = torch.load(attempt_download(w), map_location='cpu', weights_only=False)/g" models/experimental.py 2>/dev/null || true
RUN bash -c 'python3 export.py --weights ./yolov9-'"${MODEL_SIZE}"'.pt --imgsz '"${IMG_SIZE}"' --include onnx 2>&1 | tee /yolov9/export.log; EXIT=${PIPESTATUS[0]}; exit $EXIT'
RUN echo "=== FULL EXPORT LOG (see errors below) ===" && cat /yolov9/export.log
RUN echo "=== ONNX files in /yolov9 ===" && ls -la /yolov9/*.onnx 2>/dev/null || true
RUN F=$(find /yolov9 -name '*.onnx' -type f | head -1) && [ -n "$F" ] && cp "$F" /yolov9/yolov9-s-640.onnx || (echo "No ONNX - export likely failed inside script (check log above for ONNX export failure)" && exit 1)
FROM scratch
COPY --from=build /yolov9/export.log /export.log
COPY --from=build /yolov9/yolov9-s-640.onnx /yolov9-s-640.onnx
DOCKERFILE

cid=$(docker create "$IMAGE_TAG")
docker cp "$cid:/yolov9-s-640.onnx" "$MODELS_DIR/$OUTPUT_FILE"
docker cp "$cid:/export.log" "$MODELS_DIR/export.log"
docker rm "$cid"

echo "Done: $MODELS_DIR/$OUTPUT_FILE"
echo "Log:  $MODELS_DIR/export.log"
ls -la "$MODELS_DIR/$OUTPUT_FILE" "$MODELS_DIR/export.log"
