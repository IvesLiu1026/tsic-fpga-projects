.PHONY: test browser-test rtl-test sim build rtl-frame rtl-frame-all

SCENE ?= title
RTL_FRAME ?= build/rtl-frames/pet-run-$(SCENE).png

test: browser-test rtl-test

browser-test:
	node --check sim/game.js
	node tests/simulator_smoke.cjs

rtl-test:
	./run-rtl-tests.sh

sim:
	./run-sim.sh

build:
	./build-fpga.sh

rtl-frame:
	./render-rtl-frame.sh "$(RTL_FRAME)" "$(SCENE)"

rtl-frame-all:
	@for scene in title play jump slide pause over; do \
		./render-rtl-frame.sh "build/rtl-frames/pet-run-$$scene.png" "$$scene"; \
	done
