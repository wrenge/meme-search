FROM python:3.12-slim-bookworm

ENV HF_HOME=/models PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 TOKENIZERS_PARALLELISM=false
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir torch==2.12.0 --index-url https://download.pytorch.org/whl/cpu && \
    pip install --no-cache-dir -r requirements.txt && \
    useradd --uid 1000 --create-home inference && mkdir /models && chown 1000:1000 /models
COPY server.py .
USER 1000:1000
EXPOSE 8000
CMD ["python", "server.py"]
