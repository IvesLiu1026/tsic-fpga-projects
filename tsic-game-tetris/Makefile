.PHONY: all test build report sim clean

all: test build

test:
	./run-tests.sh

build:
	./build-fpga.sh

report:
	./tools/report-summary.sh

sim:
	./serve-sim.sh

clean:
	rm -rf build/test build/gowin_tetris build/gowin_tetris_src
