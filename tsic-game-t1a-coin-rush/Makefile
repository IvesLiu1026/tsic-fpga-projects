.PHONY: test rtl-test browser-test lint sim build report verify

test: rtl-test browser-test lint

rtl-test:
	./run-rtl-tests.sh

browser-test:
	node --check sim/model.js
	node --check sim/game.js
	node tests/simulator_smoke.cjs

lint:
	iverilog -g2012 -tnull -i -Isrc -Isrc/hdmi -Isrc/game -s top \
		src/common/*.v src/game/*.v src/overlay/*.v src/hdmi/*.v src/ip/*.v src/top.v

sim:
	./run-sim.sh

build:
	./build-fpga.sh

report:
	python3 tools/report_summary.py build/gowin_t1a_coin_rush

verify: test build
