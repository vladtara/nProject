GO ?= go
DOCKER ?= docker
GOOS ?= $(shell $(GO) env GOHOSTOS)
GOARCH ?= $(shell $(GO) env GOHOSTARCH)
IMAGE_TAG ?= kbot:local
TEST_IMAGE_TAG ?= $(IMAGE_TAG)-test

# Use Docker Desktop's Linux-container mode on macOS and Windows.
PLATFORM ?= $(shell $(DOCKER) version --format '{{.Server.Os}}/{{.Server.Arch}}')
BINARY = kbot-$(GOOS)-$(GOARCH)$(if $(filter windows,$(GOOS)),.exe)

.DEFAULT_GOAL := build
.PHONY: build linux arm macos windows image test clean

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

image:
	$(DOCKER) build --platform "$(PLATFORM)" --tag "$(IMAGE_TAG)" .

# Tests execute on the Docker host CPU, without emulation.
test:
	$(DOCKER) build --platform "$(PLATFORM)" --target test --tag "$(TEST_IMAGE_TAG)" .
	$(DOCKER) run --rm --platform "$(PLATFORM)" "$(TEST_IMAGE_TAG)"

clean:
	$(DOCKER) info >/dev/null
	if $(DOCKER) image inspect "$(IMAGE_TAG)" >/dev/null 2>&1; then $(DOCKER) rmi "$(IMAGE_TAG)"; fi
	if $(DOCKER) image inspect "$(TEST_IMAGE_TAG)" >/dev/null 2>&1; then $(DOCKER) rmi "$(TEST_IMAGE_TAG)"; fi
	rm -f bin/kbot-linux-* bin/kbot-darwin-* bin/kbot-windows-*.exe
