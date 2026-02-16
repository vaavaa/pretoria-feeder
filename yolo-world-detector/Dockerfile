# YOLO-World детектор: FastAPI + Ultralytics, API в формате Deepstack для Frigate
FROM python:3.11-slim

WORKDIR /app

# Системные зависимости для OpenCV/Ultralytics (в slim-образах Bookworm пакет переименован)
RUN apt-get update && apt-get install -y --no-install-recommends \
    libgl1 \
    libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app/ ./app/

# Порт API (Deepstack-совместимый сервис)
ENV PORT=8000
EXPOSE ${PORT}

# Модель и классы задаются через env при запуске
ENV YOLO_WORLD_MODEL=yolov8s-worldv2.pt
ENV YOLO_WORLD_CLASSES=bird

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
