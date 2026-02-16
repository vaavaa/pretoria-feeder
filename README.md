# Frigate YouTube — детекция птиц на трансляции с кормушки

![Прямой эфир Frigate — кормушка, детекция птиц](read-me-pic.png)

Открытый проект: подключаем **YouTube live** (стрим с кормушки) к **Frigate NVR** и получаем детекцию птиц (YOLOv9), зоны, алерты и запись.

Цепочка: **YouTube → youtube-proxy (streamlink + ffmpeg) → MediaMTX (RTSP) → Frigate** (детекция: встроенный **ONNX** или внешний **YOLO-World** через API в формате Deepstack).

---

## Что нужно для запуска

- **Docker** и **Docker Compose**
- **Ссылка на YouTube** — live-трансляция или 24/7 канал с кормушкой (или любым потоком для теста)
- **Детекция:** по умолчанию используется микросервис **YOLO-World** (open-vocabulary, класс `bird`). Альтернатива — встроенный Frigate ONNX (нужна модель YOLOv9-s, см. ниже).
- **GPU NVIDIA** (опционально): для Frigate и для кодирования в youtube-proxy (NVENC). Без GPU можно запустить с CPU-кодированием и детекцией на CPU (медленнее).

---

## Быстрый старт (рабочая версия у себя)

### 1. Клонировать репозиторий

```bash
git clone <URL_РЕПОЗИТОРИЯ> frigate-youtube
cd frigate-youtube
```

### 2. Настроить окружение

```bash
cp .env.example .env
```

Отредактировать **`.env`**:

- **`YOUTUBE_URL`** — ссылка на стрим или видео. Пример:  
  `YOUTUBE_URL=https://www.youtube.com/watch?v=VIDEO_ID`
- При необходимости поменять порты **`MEDIAMTX_PORT`**, **`FRIGATE_HTTP_PORT`** и **`TZ`**.
- Для **YOLO-World** (по умолчанию): при необходимости задать **`YOLO_WORLD_CLASSES`** (например `bird,squirrel`), **`YOLO_WORLD_IMGSZ`** (640 быстрее/точнее, 320 — быстрее), **`YOLO_WORLD_MODEL`** (по умолчанию `yolov8s-worldv2.pt`).

### 3. Детекция: YOLO-World (по умолчанию) или ONNX

**Вариант A — YOLO-World (рекомендуется для птиц)**  
Камера `youtube_live` в `config.yml` настроена на детектор **`yolo_world`**. Сервис **yolo-world-detector** при первом запуске сам скачает модель Ultralytics (`yolov8s-worldv2.pt`). Дополнительные шаги не нужны.

**Вариант B — встроенный ONNX (YOLOv9)**  
Чтобы использовать встроенный детектор Frigate, в `config.yml` в секции камеры `youtube_live` → `detect` укажите **`detector: onnx`**. Тогда нужна модель в `models/` (шаг 4 ниже).

### 4. Подготовить модель ONNX (только при использовании детектора `onnx`)

Frigate ожидает файл **`models/yolov9-s-640.onnx`**. Проще всего скачать готовую модель:

```bash
./scripts/download-yolov9-s-640.sh
```

Если папка `models/` была создана от root (Docker), один раз исправьте права:

```bash
sudo chown -R $(whoami) ./models
./scripts/download-yolov9-s-640.sh
```

Альтернатива — собрать модель из исходников YOLOv9 (дольше, нужен Docker):

```bash
./scripts/build-yolov9-s-640.sh
```

### 5. Запустить стек

```bash
docker compose up -d --build
```

- **Frigate UI:** http://localhost:5000 (или порт из `FRIGATE_HTTP_PORT`)
- **RTSP поток:** `rtsp://<IP_хоста>:8554/youtube` (порт из `MEDIAMTX_PORT`)

### 6. Проверить работу

1. В Frigate должна появиться камера **youtube_live** и идти поток.
2. В **Review → Alerts / Detections** — алерты по объекту **bird** в зоне (зоны заданы в `config.yml`).
3. При необходимости подстройте зоны в настройках камеры под ваш кадр.

---

## Архитектура

```
YouTube Live
     │
     ▼
┌─────────────────┐   stdout    ┌──────────────┐
│  youtube-proxy  │────────────▶│   ffmpeg     │  (NVENC или libx264)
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
           │ yolo-world-      │  │     Frigate     │  зоны, алерты,
           │ detector        │◀─│  (Deepstack     │  запись, снимки
           │ (YOLO-World,    │  │   api_url)      │
           │  API Deepstack) │  └─────────────────┘
           └─────────────────┘  Альтернатива: детектор onnx (YOLOv9-s в /models)
```

---

## Конфигурация

### Переменные окружения (`.env`)

| Переменная | Описание |
|------------|----------|
| `YOUTUBE_URL` | Ссылка на YouTube-стрим или видео (обязательно). |
| `RTSP_URL` | Куда отдаёт поток youtube-proxy. По умолчанию `rtsp://mediamtx:8554/youtube`. |
| `VIDEO_ENCODER` | `auto` (NVENC при наличии GPU), `nvenc` или `x264`. |
| `MEDIAMTX_PORT` | Порт RTSP на хосте (по умолчанию 8554). |
| `FRIGATE_HTTP_PORT` | Порт веб-интерфейса Frigate (по умолчанию 5000). |
| `TZ` | Часовой пояс для Frigate. |
| **YOLO-World детектор** | |
| `YOLO_WORLD_PORT` | Порт сервиса на хосте (по умолчанию 8000). |
| `YOLO_WORLD_MODEL` | Модель Ultralytics (по умолчанию `yolov8s-worldv2.pt`). |
| `YOLO_WORLD_CLASSES` | Классы через запятую (по умолчанию `bird`). |
| `YOLO_WORLD_IMGSZ` | Размер входа модели: 320 / 416 / 640 (меньше — быстрее). |

### Frigate (`config.yml`)

- **Камера:** `youtube_live`, источник — `rtsp://mediamtx:8554/youtube`.
- **Детекторы:** два — **`onnx`** (встроенный, нужен файл `/models/yolov9-s-640.onnx`) и **`yolo_world`** (микросервис с API в формате Deepstack). У камеры в `detect.detector` по умолчанию указан **`yolo_world`**.
- **Зоны** (пример): `main-feeder`, `left-feeder`, `right-feeder` — координаты подстраиваются под ваш кадр в UI.
- **Запись и алерты:** включены, хранение по дням и режимам задаётся в `config.yml`.

При смене разрешения/источника или добавлении камер нужно править `config.yml` и перезапускать Frigate.

---

## Без GPU (только CPU)

- В **docker-compose** у сервисов `youtube-proxy` и `frigate` уберите или закомментируйте строки с **`gpus: all`** (и при необходимости блоки `deploy.resources.reservations.devices` для frigate).
- В **`.env`** поставьте **`VIDEO_ENCODER=x264`**, чтобы кодирование шло через CPU.
- Frigate будет использовать детектор ONNX на CPU (медленнее, но работает). Образ `stable-tensorrt` подойдёт и без GPU.

---

## Структура проекта

```
.
├── .env.example          # Пример переменных окружения
├── config.yml            # Конфиг Frigate (камеры, зоны, детекторы, запись)
├── docker-compose.yml    # mediamtx, youtube-proxy, yolo-world-detector, frigate
├── labelmap/
│   └── coco-80.txt       # Классы COCO (для детектора onnx)
├── models/               # YOLOv9-s ONNX (только при detector: onnx)
├── storage/              # Записи и данные Frigate
├── scripts/
│   ├── download-yolov9-s-640.sh   # Скачать готовую ONNX-модель
│   └── build-yolov9-s-640.sh      # Собрать YOLOv9-s ONNX в Docker
├── yolo-world-detector/  # Микросервис детекции (API в формате Deepstack)
│   ├── app/
│   │   └── main.py       # FastAPI: POST /v1/vision/detection
│   ├── Dockerfile
│   ├── requirements.txt
│   └── README.md
└── youtube-proxy/
    ├── Dockerfile        # FFmpeg (NVENC) + streamlink
    └── start.sh          # Запуск streamlink → ffmpeg → RTSP
```

---

## Частые проблемы

- **Нет картинки в Frigate** — проверьте, что стрим по `YOUTUBE_URL` реально в эфире и что youtube-proxy и mediamtx запущены (`docker compose ps`). Откройте RTSP в VLC: `rtsp://localhost:8554/youtube`.
- **Нет алертов по птицам** — проверьте зоны в настройках камеры (попадает ли птица в полигон). Можно временно снизить `min_score` для `bird` в `config.yml`.
- **youtube-proxy падает с GPU** — при отсутствии NVIDIA Container Toolkit задайте `VIDEO_ENCODER=x264` и уберите `gpus: all` у youtube-proxy.
- **Детектор YOLO-World:** при первом запуске контейнер скачивает модель (~50 МБ). Проверка: `curl http://localhost:8000/health` (порт из `YOLO_WORLD_PORT`). Если используете детектор **onnx**, убедитесь, что в `models/` лежит `yolov9-s-640.onnx` (скрипт `download-yolov9-s-640.sh`).

---

## Лицензия и вклад

Проект открытый; использование и доработка — на условиях репозитория. Предложения и pull request’ы приветствуются.
