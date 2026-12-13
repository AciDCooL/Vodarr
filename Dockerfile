# Stage 1: Build Frontend
FROM node:22-slim AS frontend-builder
WORKDIR /app/frontend
COPY frontend/package*.json ./
RUN npm install
COPY frontend/ ./
RUN npm run build

# Stage 2: Build Python Dependencies (keeps build-essential/perl out of final image)
FROM python:3.11-slim AS backend-builder
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip "setuptools>=78.1.1" "wheel>=0.46.2" && pip install --no-cache-dir -r requirements.txt

# Stage 3: Clean Runtime Image
FROM python:3.11-slim
WORKDIR /app

# Apply latest OS security patches (e.g. openssl/libssl) and patch bundled pip/setuptools/wheel
RUN apt-get update && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir --upgrade pip "setuptools>=78.1.1" "wheel>=0.46.2"

# Copy virtualenv from Stage 2
COPY --from=backend-builder /opt/venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# Copy backend code
COPY iptv_vod_downloader/ ./iptv_vod_downloader/
COPY main.py .
COPY VERSION .

# Copy built frontend from Stage 1
COPY --from=frontend-builder /app/frontend/dist ./frontend/dist

# Environment variables
ENV IPTV_PORT=6767
ENV IPTV_CONFIG_DIR=/config
ENV IPTV_DOWNLOAD_DIR=/downloads

# Create volumes
VOLUME ["/config", "/downloads"]

# Expose port
EXPOSE 6767

# Start command
CMD ["python", "main.py"]
