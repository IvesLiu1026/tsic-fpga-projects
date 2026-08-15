.PHONY: test rtl-test browser-test wave-state wave-state-view sim rtl-play rtl-play-build build report verify perf

STATE_WAVE_DIR := build/debug
STATE_WAVE_VVP := $(STATE_WAVE_DIR)/state_gameplay.vvp
STATE_WAVE_VCD := $(STATE_WAVE_DIR)/state_gameplay.vcd

test: rtl-test browser-test

rtl-test:
	./run-rtl-tests.sh

wave-state:
	mkdir -p $(STATE_WAVE_DIR)
	rm -f $(STATE_WAVE_VVP) $(STATE_WAVE_VCD)
	iverilog -g2001 -Wall -DTSIC_WAVE -I fpga/src \
		-s state_gameplay_tb -o $(STATE_WAVE_VVP) \
		fpga/src/game/coinfall_state.v \
		fpga/tests/state_gameplay_tb.v
	vvp $(STATE_WAVE_VVP)
	test -s $(STATE_WAVE_VCD)
	@printf 'Waveform: %s/%s\n' '$(CURDIR)' '$(STATE_WAVE_VCD)'
	@printf 'Open with: make wave-state-view\n'

wave-state-view: wave-state
	@if command -v surfer >/dev/null 2>&1; then \
		nohup surfer '$(CURDIR)/$(STATE_WAVE_VCD)' \
			>'$(STATE_WAVE_DIR)/wave-viewer.log' 2>&1 & \
	elif command -v gtkwave >/dev/null 2>&1; then \
		nohup gtkwave '$(CURDIR)/$(STATE_WAVE_VCD)' \
			>'$(STATE_WAVE_DIR)/wave-viewer.log' 2>&1 & \
	else \
		printf 'Install Surfer or GTKWave to view %s\n' \
			'$(STATE_WAVE_VCD)' >&2; \
		exit 1; \
	fi

browser-test:
	node --check sim/game.js
	node tests/simulator_smoke.cjs

sim:
	./run-sim.sh

rtl-play:
	./run-rtl-play.sh

rtl-play-build:
	./build-rtl-play.sh

build:
	./build-fpga.sh

report:
	python3 fpga/tools/report_summary.py build/gowin_coinfall

verify: test build

perf: build
	python3 fpga/tools/report_summary.py --strict-target build/gowin_coinfall
