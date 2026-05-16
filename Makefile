ZIG     ?= zig
BIN     := zig-out/bin/lc3vm
ROMS    := roms

.PHONY: all build run hello 2048 rogue test clean help

all: build ## Build the VM (default)

build: $(BIN) ## Build the VM

$(BIN): build.zig build.zig.zon $(wildcard src/*.zig)
	$(ZIG) build

run: hello ## Alias for `make hello`

hello: build ## Run roms/hello.obj
	$(BIN) $(ROMS)/hello.obj

2048: build ## Run roms/2048.obj
	$(BIN) $(ROMS)/2048.obj

rogue: build ## Run roms/rogue.obj
	$(BIN) $(ROMS)/rogue.obj

test: ## Run unit tests in src/cpu.zig
	$(ZIG) test src/cpu.zig

clean: ## Remove build artifacts
	rm -rf zig-out .zig-cache

help: ## Show this message
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'
