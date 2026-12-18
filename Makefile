GO ?= go
DOCKER ?= docker
GOOS ?= $(shell $(GO) env GOHOSTOS)
GOARCH ?= $(shell $(GO) env GOHOSTARCH)
CHART := labs/kbot-cicd/helm
HELM ?= helm
REGISTRY ?= ghcr.io
REPOSITORY ?= vladtara/kbot
APP_VERSION := $(shell awk -F'"' '/^const version = / {print $$2}' kbot/cmd/root.go)
REVISION ?= $(shell git rev-parse HEAD)
VERSION ?= v$(APP_VERSION)-$(shell printf '%s' '$(REVISION)' | cut -c1-7)
IMAGE_TAG ?= $(REGISTRY)/$(REPOSITORY):$(VERSION)-$(GOOS)-$(GOARCH)
TEST_IMAGE_TAG ?= $(IMAGE_TAG)-test

# Use Docker Desktop's Linux-container mode on macOS and Windows.
PLATFORM ?= $(shell $(DOCKER) version --format '{{.Server.Os}}/{{.Server.Arch}}')
BINARY = kbot-$(GOOS)-$(GOARCH)$(if $(filter windows,$(GOOS)),.exe)

.DEFAULT_GOAL := build
.PHONY: build linux arm macos windows image test clean push chart image-ref

build:
	mkdir -p bin
	cd kbot && CGO_ENABLED=0 GOOS=$(GOOS) GOARCH=$(GOARCH) $(GO) build -trimpath -o ../bin/$(BINARY) .

linux:
	$(MAKE) build GOOS=linux

# ARM means Linux ARM64; other binary targets accept GOARCH=arm64 too.
arm:
	$(MAKE) build GOOS=linux GOARCH=arm64

macos:
	$(MAKE) build GOOS=darwin

windows:
	$(MAKE) build GOOS=windows

image-ref:
	printf '%s\n' "$(IMAGE_TAG)"

image:
	$(DOCKER) build --provenance=false --platform "$(GOOS)/$(GOARCH)" --tag "$(IMAGE_TAG)" \
	  --label "org.opencontainers.image.source=https://github.com/vladtara/nProject" \
	  --label "org.opencontainers.image.revision=$(REVISION)" .

push:
	$(DOCKER) push "$(IMAGE_TAG)"

chart:
	printf '%s\n' "$(APP_VERSION)" | grep -Eq '^[0-9]+[.][0-9]+[.][0-9]+$$'
	sed -i 's|^appVersion: .*|appVersion: "$(APP_VERSION)"|' $(CHART)/Chart.yaml
	sed -i 's|^  tag: .*|  tag: "$(VERSION)"|' $(CHART)/values.yaml
	sed -i 's|^  id: .*|  id: "$(IMAGE_ID)"|' $(CHART)/values.yaml
	$(HELM) lint --strict $(CHART)
	$(HELM) template kbot $(CHART) | grep -F 'image: "$(IMAGE_TAG)"'
	$(HELM) package $(CHART) --version "$(APP_VERSION)-g$(shell printf '%s' '$(REVISION)' | cut -c1-7)" --destination $(CHART)/../.state

# Tests execute on the Docker host CPU, without emulation.
test:
	$(DOCKER) build --platform "$(PLATFORM)" --target test --tag "$(TEST_IMAGE_TAG)" .
	$(DOCKER) run --rm --platform "$(PLATFORM)" "$(TEST_IMAGE_TAG)"

clean:
	$(DOCKER) info >/dev/null
	if $(DOCKER) image inspect "$(IMAGE_TAG)" >/dev/null 2>&1; then $(DOCKER) rmi "$(IMAGE_TAG)"; fi
	if $(DOCKER) image inspect "$(TEST_IMAGE_TAG)" >/dev/null 2>&1; then $(DOCKER) rmi "$(TEST_IMAGE_TAG)"; fi
	rm -f bin/kbot-linux-* bin/kbot-darwin-* bin/kbot-windows-*.exe
