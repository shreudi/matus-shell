.PHONY: all build run install uninstall install-m3shapes generate fmt vet lint test clean qml-fmt qml-check qml-all

BIN_DIR := backend/bin
BINARY := $(BIN_DIR)/matus
GO := go -C backend

USER_LOCAL_DIR := $(HOME)/.local
USER_BIN_DIR := $(USER_LOCAL_DIR)/bin
USER_QS_DIR := $(HOME)/.config/quickshell/matus
USER_FONTS_DIR := $(USER_LOCAL_DIR)/share/fonts/matus
USER_M3SHAPES_DIR := $(USER_LOCAL_DIR)/lib/qt6/qml/M3Shapes
USER_M3SHAPES_LIB := $(USER_LOCAL_DIR)/lib/libm3shapes.so
USER_M3SHAPES_CMAKE_DIR := $(USER_LOCAL_DIR)/lib/cmake/M3Shapes
USER_M3SHAPES_INCLUDE_DIR := $(USER_LOCAL_DIR)/include/m3shapes
BUNDLED_FONTS := GoogleSansFlex.ttf TitanOne-Regular.ttf LucidPoster.ttf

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

install: build install-m3shapes
	@if [ -e "$(USER_QS_DIR)" ] && [ ! -L "$(USER_QS_DIR)" ]; then \
		echo "Error: $(USER_QS_DIR) exists and is not a symlink. Remove or back it up first." >&2; \
		exit 1; \
	fi
	@mkdir -p "$(USER_BIN_DIR)" "$(dir $(USER_QS_DIR))" "$(USER_FONTS_DIR)"
	@ln -sfn "$(CURDIR)/$(BINARY)" "$(USER_BIN_DIR)/matus"
	@ln -sfn "$(CURDIR)/quickshell" "$(USER_QS_DIR)"
	@for font in $(BUNDLED_FONTS); do \
		ln -sfn "$(CURDIR)/quickshell/assets/fonts/$$font" "$(USER_FONTS_DIR)/$$font"; \
	done
	@if command -v fc-cache >/dev/null 2>&1; then \
		echo "Refreshing font cache..."; \
		fc-cache -f; \
	fi
	@echo "Installed user-local symlinks:"
	@echo "  $(USER_BIN_DIR)/matus -> $(CURDIR)/$(BINARY)"
	@echo "  $(USER_QS_DIR) -> $(CURDIR)/quickshell"
	@for font in $(BUNDLED_FONTS); do \
		echo "  $(USER_FONTS_DIR)/$$font -> $(CURDIR)/quickshell/assets/fonts/$$font"; \
	done
	@echo "Ensure $(USER_BIN_DIR) is on your PATH."

uninstall:
	@if [ -L "$(USER_BIN_DIR)/matus" ] || [ -e "$(USER_BIN_DIR)/matus" ]; then \
		rm -f "$(USER_BIN_DIR)/matus"; \
	fi
	@if [ -L "$(USER_QS_DIR)" ]; then \
		rm -f "$(USER_QS_DIR)"; \
	elif [ -e "$(USER_QS_DIR)" ]; then \
		echo "Skipping $(USER_QS_DIR) (not a symlink)."; \
	fi
	@for font in $(BUNDLED_FONTS); do \
		if [ -L "$(USER_FONTS_DIR)/$$font" ] || [ -e "$(USER_FONTS_DIR)/$$font" ]; then \
			rm -f "$(USER_FONTS_DIR)/$$font"; \
		fi; \
	done
	@if [ -d "$(USER_FONTS_DIR)" ]; then \
		rmdir "$(USER_FONTS_DIR)" 2>/dev/null || true; \
	fi
	@if [ -d "$(USER_M3SHAPES_DIR)" ]; then \
		rm -rf "$(USER_M3SHAPES_DIR)"; \
	fi
	@rm -f "$(USER_M3SHAPES_LIB)" "$(USER_M3SHAPES_LIB)".*
	@if [ -d "$(USER_M3SHAPES_CMAKE_DIR)" ]; then \
		rm -rf "$(USER_M3SHAPES_CMAKE_DIR)"; \
	fi
	@if [ -d "$(USER_M3SHAPES_INCLUDE_DIR)" ]; then \
		rm -rf "$(USER_M3SHAPES_INCLUDE_DIR)"; \
	fi
	@for dir in "$(USER_LOCAL_DIR)/lib/cmake" "$(USER_LOCAL_DIR)/include" "$(USER_LOCAL_DIR)/lib/qt6/qml" "$(USER_LOCAL_DIR)/lib/qt6" "$(USER_LOCAL_DIR)/lib"; do \
		if [ -d "$$dir" ]; then rmdir "$$dir" 2>/dev/null || true; fi; \
	done
	@if command -v fc-cache >/dev/null 2>&1; then \
		fc-cache -f; \
	fi
	@echo "Uninstalled user-local matus-shell symlinks and M3Shapes."

install-m3shapes:
	@./scripts/internal/install-m3shapes.sh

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
