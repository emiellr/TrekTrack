# syntax=docker/dockerfile:1

FROM alpine:3.21

ARG TARGETARCH
ARG BINARY_PATH=dist/linux/${TARGETARCH}/trektrack

LABEL org.opencontainers.image.title="TrekTrack" \
      org.opencontainers.image.description="Self-hosted Dutch mobile-first lunch balance and fruit reimbursement PWA (PocketBase + Flutter Web)" \
      org.opencontainers.image.source="https://github.com/emiellr/TrekTrack" \
      org.opencontainers.image.licenses="MIT"

RUN apk add --no-cache ca-certificates tzdata \
    && addgroup -g 1000 -S trektrack \
    && adduser -u 1000 -S -G trektrack -h /pb -s /sbin/nologin trektrack \
    && mkdir -p /pb/pb_data \
    && chown -R trektrack:trektrack /pb

WORKDIR /pb

COPY --chmod=0755 ${BINARY_PATH} /usr/local/bin/trektrack

USER trektrack

EXPOSE 8090

VOLUME ["/pb/pb_data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -q --spider http://127.0.0.1:8090/api/health || exit 1

ENTRYPOINT ["/usr/local/bin/trektrack"]
CMD ["serve", "--http=0.0.0.0:8090", "--dir=/pb/pb_data"]
