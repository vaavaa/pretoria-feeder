# Frigate YouTube — детекция птиц на трансляции с кормушки

Открытый проект: подключаем **YouTube live** (стрим с кормушки) к **Frigate NVR** и получаем детекцию птиц (YOLOv9), зоны, алерты и запись.

Цепочка: **YouTube → youtube-proxy (streamlink + ffmpeg) → MediaMTX (RTSP) → Frigate (ONNX, детекция bird)**.

---

## Что нужно для запуска

- **Docker** и **Docker Compose**
- **Ссылка на YouTube** — live-трансляция или 24/7 канал с кормушкой (или любым потоком для теста)
- **Модель YOLOv9-s ONNX** — либо скачать скриптом (рекомендуется), либо собрать самому
- **GPU NVIDIA** (опционально): для Frigate (детекция) и для кодирования в youtube-proxy (NVENC). Без GPU можно запустить с CPU-кодированием и детекцией на CPU (медленнее).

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

### 3. Подготовить модель детекции (обязательно)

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

### 4. Запустить стек

```bash
docker compose up -d --build
```

- **Frigate UI:** http://localhost:5000 (или порт из `FRIGATE_HTTP_PORT`)
- **RTSP поток:** `rtsp://<IP_хоста>:8554/youtube` (порт из `MEDIAMTX_PORT`)

### 5. Проверить работу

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
                                        ▼
                               ┌─────────────────┐
                               │     Frigate     │  детекция (YOLOv9-s ONNX),
                               │  зоны, алерты,  │  запись, снимки
                               │  запись         │
                               └─────────────────┘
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

### Frigate (`config.yml`)

- **Камера:** `youtube_live`, источник — `rtsp://mediamtx:8554/youtube`.
- **Модель:** `/models/yolov9-s-640.onnx`, 640×640, класс **bird** (COCO).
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
├── config.yml            # Конфиг Frigate (камеры, зоны, модель, запись)
├── docker-compose.yml    # mediamtx, youtube-proxy, frigate
├── labelmap/
│   └── coco-80.txt       # Классы COCO (bird и др.)
├── models/               # Сюда класть yolov9-s-640.onnx
├── storage/              # Записи и данные Frigate
├── grab-frames/
│   ├── grab_from_youtube.sh       # Кадры из YouTube (yt-dlp + ffmpeg, макс. разрешение)
│   └── main.py                    # Захват по движению с RTSP (mediamtx)
├── scripts/
│   ├── download-yolov9-s-640.sh   # Скачать готовую ONNX-модель
│   └── build-yolov9-s-640.sh      # Собрать YOLOv9-s ONNX в Docker
└── youtube-proxy/
    ├── Dockerfile        # FFmpeg (NVENC) + streamlink
    └── start.sh          # Запуск streamlink → ffmpeg → RTSP
```

---

## Захват кадров для датасета

Скрипт **`grab-frames/grab_from_youtube.sh`** сохраняет по 1 кадру в секунду в максимальном качестве (требуется **yt-dlp** и ffmpeg):

```bash
cd grab-frames
./grab_from_youtube.sh "https://www.youtube.com/watch?v=VIDEO_ID" dataset
```

При обрывах на длинных live-стримах используйте режим «сначала в файл» — уже скачанная часть сохранится, затем из неё извлекутся кадры:

```bash
SAVE_FIRST=1 ./grab_from_youtube.sh "https://..." dataset
```

Альтернатива: **`main.py`** читает RTSP (`mediamtx`) и сохраняет кадры только при движении в ROI (под настройку кормушки).

---

## Частые проблемы

- **Нет картинки в Frigate** — проверьте, что стрим по `YOUTUBE_URL` реально в эфире и что youtube-proxy и mediamtx запущены (`docker compose ps`). Откройте RTSP в VLC: `rtsp://localhost:8554/youtube`.
- **Нет алертов по птицам** — проверьте зоны в настройках камеры (попадает ли птица в полигон). Можно временно снизить `min_score` для `bird` в `config.yml`.
- **youtube-proxy падает с GPU** — при отсутствии NVIDIA Container Toolkit задайте `VIDEO_ENCODER=x264` и уберите `gpus: all` у youtube-proxy.
- **Frigate не видит модель** — убедитесь, что в `models/` лежит файл `yolov9-s-640.onnx` (скрипт `download-yolov9-s-640.sh` создаёт его).

---

## Лицензия и вклад

Проект открытый; использование и доработка — на условиях репозитория. Предложения и pull request'ы приветствуются.
