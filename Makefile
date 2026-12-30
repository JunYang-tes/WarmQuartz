# Aurora Face — Garmin Connect IQ watch face
#
# Common targets:
#   make build                       syntax/type-check build (SDK default target)
#   make build DEVICE=fenix7         build for a specific device (needs device files)
#   make key                         create developer_key.der if missing
#   make run DEVICE=fenix7           build for DEVICE and open the simulator
#   make build RELEASE=1 DEVICE=fenix7   release build for installation
#   make clean                       remove bin/
#
# Useful variables: SDK=/path/to/sdk  OUT=bin/AuroraFace.prg  KEY=developer_key.der
#                   TYPE_CHECK=3      DEVICE=fenix7            RELEASE=1

SHELL := /bin/bash
.DEFAULT_GOAL := build

SDK ?=
OUT ?= bin/AuroraFace.prg
KEY ?= developer_key.der
DEVICE ?= fenix7
TYPE_CHECK ?= 3
RELEASE ?= 0

BUILD_ARGS := --out "$(OUT)" --key "$(KEY)" --type-check "$(TYPE_CHECK)"
ifneq ($(strip $(SDK)),)
BUILD_ARGS += --sdk "$(SDK)"
endif
ifeq ($(RELEASE),1)
BUILD_ARGS += --release
endif
ifneq ($(filter command line environment,$(origin DEVICE)),)
BUILD_ARGS += --device "$(DEVICE)"
endif

RUN_ARGS := --out "$(OUT)" --key "$(KEY)" --type-check "$(TYPE_CHECK)"
ifneq ($(strip $(SDK)),)
RUN_ARGS += --sdk "$(SDK)"
endif

.PHONY: build key run clean help

build:
	@./scripts/build.sh $(BUILD_ARGS)

key:
	@./scripts/build.sh --key "$(KEY)" --key-only

run:
	@./scripts/run.sh $(RUN_ARGS) "$(DEVICE)"

clean:
	@./scripts/build.sh --clean

help:
	@echo "Aurora Face — make targets"
	@echo "  make build [DEVICE=<id>] [RELEASE=1]   Build the watch face"
	@echo "  make key                               Create the developer key if missing"
	@echo "  make run [DEVICE=<id>]                 Build for DEVICE and run in simulator"
	@echo "  make clean                             Remove bin/"
	@echo ""
	@echo "Variables: SDK=<sdk dir>  OUT=$(OUT)  KEY=$(KEY)"
	@echo "           DEVICE=$(DEVICE)  TYPE_CHECK=$(TYPE_CHECK)  RELEASE=$(RELEASE)"
