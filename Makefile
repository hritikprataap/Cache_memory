-include Makefile.local

IVERILOG ?= iverilog
VVP ?= vvp
YOSYS ?= yosys
GTKWAVE ?= gtkwave

RTL := rtl/cache_controller.v rtl/cache_memory.v rtl/main_memory.v rtl/top.v
TB := testbench/cache_controller_tb.v

.PHONY: all test synth wave clean
all: test synth

build/cache_tb: $(RTL) $(TB)
	mkdir -p build
	$(IVERILOG) -g2005 -Wall -s cache_controller_tb -o $@ $(RTL) $(TB)

test: build/cache_tb
	mkdir -p waveforms
	$(VVP) $<

synth: $(RTL) synthesis/synth.ys
	$(YOSYS) -Q -T -l synthesis/synthesis_report.txt -s synthesis/synth.ys

wave: test
	$(GTKWAVE) waveforms/cache_simulation.vcd

clean:
	rm -rf build
	rm -f waveforms/cache_simulation.vcd synthesis/synthesis_report.txt synthesis/top.netlist.v
