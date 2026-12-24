BINDGEN_INSTALL_ROOT := $(CURDIR)/.build/go-bindgen

OS   := $(shell uname -s)
ARCH := $(shell uname -m)

ifeq ($(OS),Darwin)
  LIB_NAME := librgblibuniffi.dylib
else
  LIB_NAME := librgblibuniffi.so
endif

.PHONY: all build-lib generate build test-electrum-patch test-load clean

all: build-lib generate

## Build the native library from the rgb-lib submodule
build-lib:
	@echo "==> Building rgb-lib uniffi ($(OS)/$(ARCH))..."
	bash scripts/patch-bdk-electrum.sh rgb-lib/bindings/uniffi
	cd rgb-lib/bindings/uniffi && cargo build --release --locked
	mkdir -p lib
	cp rgb-lib/bindings/uniffi/target/release/$(LIB_NAME) lib/
ifeq ($(OS),Darwin)
	install_name_tool -id @rpath/$(LIB_NAME) lib/$(LIB_NAME)
endif
	@echo "==> Native library ready: lib/$(LIB_NAME)"

## Generate Go bindings from the UDL file
generate: build-lib
	@echo "==> Installing uniffi-bindgen-go..."
	bash scripts/install-go-bindgen.sh rgb-lib/bindings/uniffi "$(BINDGEN_INSTALL_ROOT)"
	@echo "==> Generating Go bindings..."
	(cd rgb-lib/bindings/uniffi && "$(BINDGEN_INSTALL_ROOT)/bin/uniffi-bindgen-go" src/rgb-lib.udl --out-dir /tmp/go-bindings)
	cp $$(find /tmp/go-bindings -name "rgb_lib.go" | head -1) rgb_lib.go
	cp $$(find /tmp/go-bindings -name "rgb_lib.h"  | head -1) rgb_lib.h
	python3 scripts/add-cgo-ldflags.py rgb_lib.go
	@echo "==> Bindings ready: rgb_lib.go rgb_lib.h"

## Build and verify the Go package
build:
	CGO_ENABLED=1 go build ./...

## Test the bdk_electrum patch against a fake Electrum server
test-electrum-patch:
	bash scripts/patch-bdk-electrum.sh rgb-lib/bindings/uniffi
	cd tests/electrum-batches && cargo test --locked

## Execute package initialization and native calls without a wallet or network
test-load:
	bash scripts/test-native-load.sh

## Update the submodule to latest upstream
update-submodule:
	git submodule update --remote rgb-lib
	@echo "==> Submodule updated to: $$(git -C rgb-lib rev-parse --short HEAD)"

clean:
	rm -f lib/librgblibuniffi.*
	rm -rf rgb-lib/bindings/uniffi/target
