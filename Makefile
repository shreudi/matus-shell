.PHONY: all build run generate fmt vet lint test clean qml-fmt qml-check qml-all

BIN_DIR := backend/bin
BINARY := $(BIN_DIR)/matus
GO := go -C backend

all: build

# --- Go backend ---

generate:
	@echo "Generating Wayland protocols..."
	$(GO) generate ./...

build:
	@mkdir -p $(BIN_DIR)
	@echo "Compiling shaders..."
	@./scripts/internal/compile-shaders.sh
	$(GO) build -o bin/matus ./cmd/matus

run: build
	$(BINARY) run -v -- -p $(CURDIR)/quickshell/shell.qml

fmt:
	$(GO) fmt ./...

vet:
	$(GO) vet ./...

lint: fmt vet
	@if command -v golangci-lint >/dev/null 2>&1; then \
		echo "Running golangci-lint..."; \
		golangci-lint run backend/...; \
	else \
		echo "golangci-lint not installed; go vet passed."; \
	fi

test:
	$(GO) test -v ./...
	@node scripts/dev/test-lyrics-layout.mjs

clean:
	rm -rf $(BIN_DIR)

# --- QML Quickshell ---

qml-fmt:
	./scripts/dev/fix.sh

qml-lint:
	./scripts/dev/check.sh

qml-check: qml-lint

qml-all: qml-fmt qml-lint
