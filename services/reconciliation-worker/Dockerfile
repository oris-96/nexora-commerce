FROM python:3.13-slim-trixie AS build

WORKDIR /build

COPY requirements.txt ./

RUN python -m pip install \
    --no-cache-dir \
    --target /opt/dependencies \
    -r requirements.txt


FROM python:3.13-slim-trixie AS runtime

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV PYTHONPATH=/opt/dependencies

WORKDIR /app

RUN python -m pip uninstall -y pip \
    && rm -rf /usr/local/lib/python3.13/ensurepip \
    && groupadd --gid 10001 app \
    && useradd \
        --uid 10001 \
        --gid 10001 \
        --no-create-home \
        app

COPY --from=build \
    --chown=10001:10001 \
    /opt/dependencies /opt/dependencies

COPY --chown=10001:10001 src ./src

USER 10001:10001

CMD ["python", "src/main.py"]