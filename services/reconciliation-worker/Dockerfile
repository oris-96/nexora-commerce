FROM python:3.15-slim-trixie@sha256:0f67aa500f18586fe4e9bb124c4431661e28e5254fddab76027fc8b8fc751b8a AS build

WORKDIR /build

COPY requirements.txt ./

RUN python -m pip install \
    --no-cache-dir \
    --target /opt/dependencies \
    -r requirements.txt


FROM cgr.dev/chainguard/python:latest@sha256:7a4e243d92ce8af16120ca813b7ce38df49cc2c1c1e90d7a605b32a7c12f9146 AS runtime

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV PYTHONPATH=/opt/dependencies

WORKDIR /app

COPY --from=build \
    --chown=10001:10001 \
    /opt/dependencies /opt/dependencies

COPY --chown=10001:10001 src ./src

USER 10001:10001

CMD ["src/main.py"]
