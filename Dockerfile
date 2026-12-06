FROM --platform=$BUILDPLATFORM quay.io/projectquay/golang:1.26 AS source
WORKDIR /src
ENV CGO_ENABLED=0
COPY kbot/go.mod kbot/go.sum ./
RUN go mod download
COPY kbot/ ./

FROM source AS test
ARG BUILDPLATFORM
ARG TARGETPLATFORM
RUN if [ "$TARGETPLATFORM" != "$BUILDPLATFORM" ]; then \
      echo "Run tests on a native $TARGETPLATFORM Docker host; emulation is disabled." >&2; \
      exit 1; \
    fi
CMD ["go", "test", "-count=1", "./..."]

FROM source AS build
ARG TARGETOS
ARG TARGETARCH
ARG TARGETVARIANT
RUN GOOS=$TARGETOS GOARCH=$TARGETARCH GOARM=${TARGETVARIANT#v} \
    go build -trimpath -o /out/kbot .

FROM scratch AS runtime
COPY --from=build /out/kbot /kbot
# The bot needs trusted CAs to connect to Telegram over HTTPS.
COPY --from=build /etc/pki/tls/certs/ca-bundle.crt /etc/ssl/certs/ca-certificates.crt
ENTRYPOINT ["/kbot"]
