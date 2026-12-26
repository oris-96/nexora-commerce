FROM alpine:3.23@sha256:469c9ea410b9215eaee7976ba6c0639039b444be8e5d638f7abbada189971eb2

LABEL org.opencontainers.image.title="nexora-security-validation"
LABEL org.opencontainers.image.description="Artifact used to validate secure publishing controls"

RUN apk upgrade --no-cache

COPY --chown=65532:65532 validation.txt /validation.txt

USER 65532:65532

CMD ["/bin/cat", "/validation.txt"]