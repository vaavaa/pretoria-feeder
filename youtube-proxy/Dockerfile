# FFmpeg с поддержкой NVENC/NVDEC (GPU) + streamlink
# Требует: установленный NVIDIA Container Toolkit на хосте и проброс GPU в docker-compose.
FROM jrottenberg/ffmpeg:7.0-nvidia

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash \
    ca-certificates \
    python3 \
    python3-pip \
    python3-venv \
    && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir --upgrade pip \
    && /opt/venv/bin/pip install --no-cache-dir streamlink

ENV PATH="/opt/venv/bin:${PATH}"

WORKDIR /app
COPY start.sh /app/start.sh
RUN chmod +x /app/start.sh

ENTRYPOINT ["/app/start.sh"]
