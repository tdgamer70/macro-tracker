# Portable container for the AI proxy — works on Render (Docker), Google Cloud
# Run, Fly.io, or any container host. Binds the host-provided $PORT.
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
ENV PORT=8000
CMD ["sh", "-c", "uvicorn app:app --host 0.0.0.0 --port ${PORT:-8000}"]
