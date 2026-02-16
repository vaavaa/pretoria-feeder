# YOLO-World Detector (Deepstack API)

Микросервис для детекции объектов через YOLO-World с API в формате Deepstack. Используется Frigate как внешний детектор: в конфиге указывается `type: deepstack` и `api_url: http://yolo-world-detector:8000/v1/vision/detection`.

## Возможности

- Принимает изображение по `POST /v1/vision/detection` (формат Deepstack: файл `image`, опционально `min_confidence`).
- Прогоняет репараметризованный YOLO-World (классы задаются через `YOLO_WORLD_CLASSES`, по умолчанию `bird`).
- NMS выполняется внутри Ultralytics.
- Ответ в формате Deepstack: `{ "success": true, "predictions": [ { "label", "confidence", "x_min", "y_min", "x_max", "y_max" } ] }`.

## Переменные окружения

| Переменная | Описание | По умолчанию |
|------------|----------|--------------|
| `YOLO_WORLD_MODEL` | Имя или путь к модели (Ultralytics) | `yolov8s-worldv2.pt` |
| `YOLO_WORLD_CLASSES` | Классы через запятую | `bird` |

## Сборка и запуск

Из корня репозитория:

```bash
docker compose build yolo-world-detector
docker compose up -d yolo-world-detector
```

Проверка здоровья: `GET http://localhost:8000/health`. Документация API: `http://localhost:8000/docs`.

## Использование с Frigate

В `config.yml` добавлен детектор `yolo_world` и камера `youtube_live` настроена на него (`detect.detector: yolo_world`). Чтобы вернуться на встроенный ONNX, замените на `detector: onnx`.
