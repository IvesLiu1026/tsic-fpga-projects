.PHONY: test sim build verify

test:
	./run-rtl-tests.sh

sim:
	./run-sim.sh 8878

build:
	./build-fpga.sh

verify: test build
