# RAG Document Assistant (Streamlit + LangChain + ChromaDB). CPU-only PyTorch.
# Models are NOT baked in: the embedding model downloads into /data/hf on first use,
# and the LLM runs in a separate Ollama container (see compose.yaml).
FROM python:3.11-slim@sha256:7032841967d07aa3353905945dc186901c89b6b319c61425f4439f677a4a8a34 AS build
ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
RUN python -m venv /opt/venv
ENV PATH=/opt/venv/bin:$PATH
COPY requirements.txt .
RUN pip install torch --index-url https://download.pytorch.org/whl/cpu \
    && pip install -r requirements.txt

FROM python:3.11-slim@sha256:7032841967d07aa3353905945dc186901c89b6b319c61425f4439f677a4a8a34 AS runtime
RUN useradd --uid 10001 --create-home --shell /usr/sbin/nologin app \
    && mkdir -p /data/raw /data/chroma /data/hf \
    && chown -R app:app /data
COPY --from=build /opt/venv /opt/venv
ENV PATH=/opt/venv/bin:$PATH \
    PYTHONUNBUFFERED=1 \
    CHROMA_DIR=/data/chroma \
    DATA_PATH=/data/raw \
    COLLECTION_NAME=documents \
    EMBEDDING_MODEL=BAAI/bge-small-en-v1.5 \
    LLM_MODEL=gemma3:4b \
    HF_HOME=/data/hf
WORKDIR /app
COPY --chown=app:app app.py ./
COPY --chown=app:app config ./config
COPY --chown=app:app src ./src
USER app
VOLUME /data
EXPOSE 8501
CMD ["streamlit", "run", "app.py", "--server.address=0.0.0.0", "--server.port=8501", "--server.headless=true", "--browser.gatherUsageStats=false"]
