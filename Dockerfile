FROM python:3.11-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    yosys \
    verilator \
    git \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY . /app

RUN pip install --no-cache-dir -e .

CMD ["python3", "rtl_mutator.py"]
