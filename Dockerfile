# ============================================================================
# RED-KITSUME-V1 - Alpine-based Docker Image
# ============================================================================
FROM python:3.11-alpine3.19

LABEL maintainer="Security Research Team" \
      org.opencontainers.image.title="RED-KITSUME-V1" \
      org.opencontainers.image.description="Advanced Cyber Security Threat Detection Tool" \
      org.opencontainers.image.version="1.0.0" \
      org.opencontainers.image.licenses="MIT"

# ---- System dependencies ----
# gcc/musl-dev for building Python wheels (numpy, pandas, scapy, cryptography)
# libffi-dev, openssl-dev for cryptography
# freetype-dev, libpng-dev, jpeg-dev for matplotlib/Pillow
# tcpdump, iproute2, net-tools for network analysis
# bash, curl for install & healthcheck
RUN apk add --no-cache --virtual .build-deps \
        gcc \
        musl-dev \
        libffi-dev \
        openssl-dev \
        freetype-dev \
        libpng-dev \
        jpeg-dev \
        zlib-dev \
        python3-dev \
    && apk add --no-cache \
        bash \
        curl \
        ca-certificates \
        tzdata \
        tcpdump \
        iproute2 \
        net-tools \
        libstdc++ \
        libgcc \
        freetype \
        libpng \
        jpeg \
        zlib \
        libffi \
        openssl \
    && update-ca-certificates

# ---- Working directory ----
WORKDIR /app

# ---- Install Python dependencies ----
COPY requirements.txt /app/requirements.txt

RUN pip install --no-cache-dir --upgrade pip setuptools wheel \
    && pip install --no-cache-dir -r /app/requirements.txt \
    && apk del .build-deps \
    && rm -rf /root/.cache /tmp/*

# ---- Copy application code ----
COPY red_kitsume.py /app/red_kitsume.py
COPY requirements-check.py /app/requirements-check.py
COPY test-commands.py /app/test-commands.py
COPY config.example.json /app/config.example.json

# ---- Create non-root user for security ----
RUN addgroup -S rkitsume \
    && adduser -S -G rkitsume -h /home/rkitsume rkitsume \
    && mkdir -p /app/.red_kitsume /app/red_kitsume_reports /app/red_kitsume_temp \
    && chown -R rkitsume:rkitsume /app /home/rkitsume

# ---- Networking capabilities (pcap needs raw sockets) ----
# Note: To use scapy packet capture, run container with:
#   docker run --cap-add=NET_RAW --cap-add=NET_ADMIN ...
# or:
#   docker run --network host --privileged ...

USER rkitsume

# ---- Environment defaults ----
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONIOENCODING=utf-8 \
    MPLBACKEND=Agg \
    RED_KITSUME_CONFIG=/app/.red_kitsume/config.json

# ---- Expose web dashboard port ----
EXPOSE 8080

# ---- Healthcheck ----
HEALTHCHECK --interval=30s --timeout=10s --start-period=20s --retries=3 \
    CMD python3 -c "import requests; requests.get('http://localhost:8080/api/status', timeout=5)" \
        || exit 1

# ---- Default entrypoint ----
ENTRYPOINT ["python3", "/app/red_kitsume.py"]

# ---- Default command (help) ----
CMD ["--help"]
