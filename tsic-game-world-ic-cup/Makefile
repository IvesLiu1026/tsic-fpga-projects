.PHONY: test rtl-test browser-test sim rtl-play rtl-play-build build build-3btn report report-3btn verify verify-3btn perf perf-3btn

test: rtl-test browser-test

rtl-test:
	./run-rtl-tests.sh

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

build-3btn:
	WORLD_IC_CUP_BUILD_NAME=gowin_world_ic_cup_3btn \
	WORLD_IC_CUP_PROJECT_NAME=world_ic_cup_3btn \
	WORLD_IC_CUP_TOP_MODULE=top_3btn ./build-fpga.sh

report:
	python3 fpga/tools/report_summary.py build/gowin_world_ic_cup

report-3btn:
	python3 fpga/tools/report_summary.py build/gowin_world_ic_cup_3btn

verify: test build

verify-3btn: test build-3btn

perf: build
	python3 fpga/tools/report_summary.py --strict-target build/gowin_world_ic_cup

perf-3btn: build-3btn
	python3 fpga/tools/report_summary.py --strict-target build/gowin_world_ic_cup_3btn
