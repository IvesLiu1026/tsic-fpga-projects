SHELL := /bin/bash

RTL_PLAY_SMOKE_ARGS ?= --headless --smoke --frames 16 --uncapped

.PHONY: help asset assets asset-check test frames rtl-play rtl-play-smoke \
	rtl-play-full-spec rtl-play-full-spec-smoke \
	build source-hash sram flash

help:
	@printf '%s\n' \
		'SPIDER SURVIVAL targets' \
		'  make asset           Rebuild deterministic indexed sprite atlases' \
		'  make asset-check     Verify generated atlases and ROMs are current' \
		'  make test            Run asset, state, timing, and full-video RTL tests' \
		'  make frames          Render deterministic RTL scene frames' \
		'  make rtl-play        Run the Verilator + SDL virtual board' \
		'  make rtl-play-smoke  Run its deterministic headless smoke test' \
		'  make rtl-play-full-spec  Run exact timing/debounce virtual board' \
		'  make build           Run official Gowin synthesis and P&R' \
		'  make source-hash     Hash the exact production source manifest' \
		'  make sram            Program the built bitstream to volatile SRAM' \
		'  make flash           Print the guarded manual Flash command only'

asset assets:
	./scripts/build_assets.sh

asset-check:
	./scripts/build_assets.sh --check

test:
	./run-rtl-tests.sh

frames:
	@if [[ -x ./scripts/render_rtl_frames.sh ]]; then \
		./scripts/render_rtl_frames.sh; \
	else \
		printf '%s\n' 'ERROR: RTL frame script is not available or executable:' \
			'  ./scripts/render_rtl_frames.sh' >&2; \
		exit 1; \
	fi

rtl-play:
	@if [[ -x ./scripts/run_rtl_play.sh ]]; then \
		./scripts/run_rtl_play.sh; \
	elif [[ -x ./run-rtl-play.sh ]]; then \
		./run-rtl-play.sh; \
	else \
		printf '%s\n' 'ERROR: RTL-play launcher is not available or executable.' \
			'Expected ./scripts/run_rtl_play.sh or ./run-rtl-play.sh.' >&2; \
		exit 1; \
	fi

rtl-play-smoke:
	@if [[ -x ./scripts/run_rtl_play.sh ]]; then \
		./scripts/run_rtl_play.sh $(RTL_PLAY_SMOKE_ARGS); \
	elif [[ -x ./run-rtl-play.sh ]]; then \
		./run-rtl-play.sh $(RTL_PLAY_SMOKE_ARGS); \
	else \
		printf '%s\n' 'ERROR: RTL-play launcher is not available or executable.' \
			'Expected ./scripts/run_rtl_play.sh or ./run-rtl-play.sh.' >&2; \
		exit 1; \
	fi

rtl-play-full-spec:
	./scripts/run_rtl_play_full_spec.sh

rtl-play-full-spec-smoke:
	./scripts/run_rtl_play_full_spec.sh $(RTL_PLAY_SMOKE_ARGS)

build:
	./build-fpga.sh

source-hash:
	./scripts/hash_production_sources.sh

sram:
	./program-sram.sh

# Never make non-volatile programming an implicit Make action.  The guarded
# script must be invoked directly with its literal confirmation flag.
flash:
	@printf '%s\n' 'Flash is intentionally not programmed by Make.' \
		'Run manually: ./program-flash.sh --confirm-flash'
