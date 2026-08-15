SHELL := /bin/bash

RTL_BUILD := build/rtl-tests
FRAME_BUILD := build/rtl-frames
FRAME_SIM := $(RTL_BUILD)/rtl_frame_dump_tb
ASSET_TOOL := fpga/tools/build_sprite_atlases.py
SCENE ?= play
FRAME_OUT ?= $(FRAME_BUILD)/bit-nut-$(SCENE).ppm

GAME_INC := -Ifpga/src/game
STATE_SOURCES := \
	fpga/src/game/bit_nut_state.v
VIDEO_SOURCES := \
	fpga/platform/common/bin2bcd_seq.v \
	$(STATE_SOURCES) \
	fpga/src/video/bit_nut_hud_bcd.v \
	fpga/src/video/bit_nut_palette.v \
	fpga/src/video/bit_nut_index_rom.v \
	fpga/src/video/bit_nut_renderer.v \
	fpga/src/video/bit_nut_sprite_overlay.v \
	fpga/src/video/bit_nut_video_timing_640x480.v \
	fpga/src/video/bit_nut_video_core.v

.PHONY: help assets asset-check test browser-test sim rtl-test rtl-frame rtl-frame-all \
	rtl-play-build rtl-play rtl-play-smoke \
	rtl-play-full-spec-build rtl-play-full-spec rtl-play-full-spec-smoke \
	fpga-build fpga-build-5btn \
	report verify-build \
	clean-derived

help:
	@echo "BIT NUT RUSH commands"
	@echo "  make assets           Rebuild transparent shared-palette sprite atlases"
	@echo "  make asset-check      Byte-check PNG and 4-bpp ROM freshness"
	@echo "  make sim              Browser version (open the printed URL)"
	@echo "  make test             Browser + RTL units + virtual-board smoke"
	@echo "  make rtl-frame-all    Render and verify thirteen real RTL scenes"
	@echo "  make rtl-play         Fast interactive three-button RTL virtual board"
	@echo "  make rtl-play-full-spec  Full 800x525 + real debounce virtual board"
	@echo "  make fpga-build       Official Gowin 3-button synth/P&R/bitstream"
	@echo "  make fpga-build-5btn  Preserved five-button reference profile"
	@echo "  make report           Re-check the latest Gowin P&R report"
	@echo "  make verify-build     Check production source + .fs SHA-256"

assets:
	/usr/bin/python3 "$(ASSET_TOOL)"

asset-check:
	/usr/bin/python3 "$(ASSET_TOOL)" --check

test: asset-check browser-test rtl-test rtl-play-smoke rtl-play-full-spec-smoke

browser-test:
	node --check sim/model.js
	node --check sim/game.js
	node tests/simulator_smoke.cjs

sim:
	./run-sim.sh

rtl-test: asset-check
	mkdir -p "$(RTL_BUILD)"
	iverilog -g2012 -Wall $(GAME_INC) \
		-o "$(RTL_BUILD)/input_mapper_tb" \
		fpga/src/game/bit_nut_input_mapper.v \
		fpga/tests/input_mapper_tb.v
	vvp "$(RTL_BUILD)/input_mapper_tb"
	iverilog -g2012 -Wall $(GAME_INC) \
		-o "$(RTL_BUILD)/three_button_adapter_tb" \
		fpga/src/game/bit_nut_three_button_adapter.v \
		fpga/tests/three_button_adapter_tb.v
	vvp "$(RTL_BUILD)/three_button_adapter_tb"
	iverilog -g2012 -Wall \
		-o "$(RTL_BUILD)/bin2bcd_seq_tb" \
		fpga/platform/common/bin2bcd_seq.v \
		fpga/tests/bin2bcd_seq_tb.v
	vvp "$(RTL_BUILD)/bin2bcd_seq_tb"
	iverilog -g2012 -Wall \
		-o "$(RTL_BUILD)/video_timing_tb" \
		fpga/src/video/bit_nut_video_timing_640x480.v \
		fpga/tests/video_timing_tb.v
	vvp "$(RTL_BUILD)/video_timing_tb"
	iverilog -g2012 -Wall \
		-o "$(RTL_BUILD)/sprite_rom_tb" \
		fpga/src/video/bit_nut_index_rom.v \
		fpga/tests/sprite_rom_tb.v
	vvp "$(RTL_BUILD)/sprite_rom_tb"
	iverilog -g2012 -Wall $(GAME_INC) \
		-o "$(RTL_BUILD)/state_gameplay_tb" \
		$(STATE_SOURCES) fpga/tests/state_gameplay_tb.v
	vvp "$(RTL_BUILD)/state_gameplay_tb"
	iverilog -g2012 -Wall $(GAME_INC) \
		-o "$(RTL_BUILD)/world_gameplay_tb" \
		$(STATE_SOURCES) fpga/tests/world_gameplay_tb.v
	vvp "$(RTL_BUILD)/world_gameplay_tb"
	iverilog -g2012 -Wall $(GAME_INC) \
		-o "$(RTL_BUILD)/full_video_tb" \
		$(VIDEO_SOURCES) fpga/tests/full_video_tb.v
	vvp "$(RTL_BUILD)/full_video_tb"

$(FRAME_SIM): $(VIDEO_SOURCES) fpga/tests/rtl_frame_dump_tb.v \
		fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem \
		fpga/src/assets/bit_nut_items_16x16_4bpp.mem \
		fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem
	mkdir -p "$(RTL_BUILD)" "$(FRAME_BUILD)"
	iverilog -g2012 -Wall $(GAME_INC) \
		-o "$@" $(VIDEO_SOURCES) fpga/tests/rtl_frame_dump_tb.v

rtl-frame: $(FRAME_SIM)
	mkdir -p "$(dir $(FRAME_OUT))"
	vvp "$(FRAME_SIM)" +SCENE="$(SCENE)" +OUT="$(FRAME_OUT)"
	node tests/verify_rtl_frame.cjs "$(FRAME_OUT)"
	magick "$(FRAME_OUT)" "$${FRAME_PNG:-$(FRAME_OUT:.ppm=.png)}"

rtl-frame-all: $(FRAME_SIM)
	mkdir -p "$(FRAME_BUILD)" art/rtl-preview
	@set -e; \
	for scene in title play jump1 jump2 skills invert mirror course platform gap rain-road pause over; do \
		out="$(FRAME_BUILD)/bit-nut-$$scene.ppm"; \
		vvp "$(FRAME_SIM)" +SCENE="$$scene" +OUT="$$out"; \
		node tests/verify_rtl_frame.cjs "$$out"; \
		magick "$$out" "$${out%.ppm}.png"; \
	done
	magick montage \
		"$(FRAME_BUILD)/bit-nut-title.png" \
		"$(FRAME_BUILD)/bit-nut-play.png" \
		"$(FRAME_BUILD)/bit-nut-jump1.png" \
		"$(FRAME_BUILD)/bit-nut-jump2.png" \
		"$(FRAME_BUILD)/bit-nut-skills.png" \
		"$(FRAME_BUILD)/bit-nut-invert.png" \
		"$(FRAME_BUILD)/bit-nut-mirror.png" \
		"$(FRAME_BUILD)/bit-nut-course.png" \
		"$(FRAME_BUILD)/bit-nut-platform.png" \
		"$(FRAME_BUILD)/bit-nut-gap.png" \
		"$(FRAME_BUILD)/bit-nut-rain-road.png" \
		"$(FRAME_BUILD)/bit-nut-pause.png" \
		"$(FRAME_BUILD)/bit-nut-over.png" \
		-tile 4x -geometry 640x480+18+26 \
		-background '#0b1026' \
		"$(FRAME_BUILD)/contact-sheet.png"
	cp "$(FRAME_BUILD)"/*.png art/rtl-preview/
	@echo "RTL previews: $(CURDIR)/art/rtl-preview/contact-sheet.png"

rtl-play-build:
	./build-rtl-play.sh

rtl-play: rtl-play-build
	./run-rtl-play.sh

rtl-play-smoke: rtl-play-build
	./run-rtl-play.sh --headless --smoke --frames 4

rtl-play-full-spec-build:
	./build-rtl-play-full-spec.sh

rtl-play-full-spec: rtl-play-full-spec-build
	./run-rtl-play-full-spec.sh

rtl-play-full-spec-smoke: rtl-play-full-spec-build
	./run-rtl-play-full-spec.sh --contract-smoke

fpga-build:
	./build-fpga.sh

fpga-build-5btn:
	BIT_NUT_PROFILE=5btn ./build-fpga.sh

report:
	/usr/bin/python3 fpga/tools/report_summary.py build/gowin_bit_nut

verify-build:
	shasum -a 256 -c BUILD_SHA256SUMS

clean-derived:
	@case "$(CURDIR)/$(RTL_BUILD)" in \
		"$(CURDIR)"/build/rtl-tests) \
			rm -rf -- "$(CURDIR)/$(RTL_BUILD)" ;; \
		*) echo "Refusing unexpected path"; exit 2 ;; \
	esac
