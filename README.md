# RTL Design and Verification of a Cache Memory Controller

A direct-mapped cache built in Verilog-2005. The CPU-side interface accepts 32-bit word reads and writes. A self-checking testbench drives the interface and generates a waveform. The design runs in simulation without physical hardware.

| Property | Design |
| --- | --- |
| Address | 8-bit word address, `0x00` through `0xFF` |
| Data | One 32-bit word per cache line |
| Cache | 16 direct-mapped lines, 64 bytes of data plus tags and valid bits |
| Main memory | 256 words, 1 KiB |
| Writes | Full-word write-through and write-allocate |
| Requests | One outstanding transaction |
| Observability | FSM state and 32-bit hit/miss counters |

## Run the project

Install GNU Make, Icarus Verilog and Yosys. GTKWave is optional for viewing the simulation. On Apple Silicon, download and extract a `darwin-arm64` release of the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build/releases) and activate its environment as described in the [suite setup instructions](https://github.com/YosysHQ/oss-cad-suite-build#installation).

From this project directory, run:

```sh
make test    # Run the self-checking simulation and generate a VCD
make synth   # Synthesize top and check the resulting design
make         # Run both checks
make wave    # Rerun the simulation and open its VCD in GTKWave
```

The default targets look for `iverilog`, `vvp`, `yosys` and `gtkwave` on your PATH. You can override their paths with the Make variables `IVERILOG`, `VVP`, `YOSYS` and `GTKWAVE`. The testbench exits with a failure code on a mismatch or timeout.

## Architecture

```mermaid
flowchart LR
    CPU["CPU stimulus and checker"] -->|Request| FSM["Cache controller FSM"]
    FSM -->|Response and counters| CPU
    FSM -->|Address and refill or write data| CACHE["Cache · 16 words"]
    CACHE -->|Hit and cached data| FSM
    FSM -->|Address and write data| RAM["Main memory · 256 words"]
    RAM -->|Main-memory data| FSM
```

The upper address nibble `addr[7:4]` is the **tag**. The lower nibble `addr[3:0]` is the **index**. A line holds exactly one addressed word, so the address has no offset field. A request hits when the indexed line is valid and its tag matches. Both `0xA5` and `0xB5` use line 5, with tags A and B respectively. Accessing one on a read miss or write replaces the other in that line.

A read hit uses the cache word. A read miss returns the RAM word and installs it in the cache. Every write updates RAM and installs the full new word in the cache, including on a write miss. Eviction requires no writeback because RAM already holds completed writes.

## CPU interface and timing

All transactions use the rising edge of `clk`. Drive `req_valid`, `req_write`, `req_addr` and `req_wdata` through the edge where `req_ready` is high. The controller latches the request on that edge. During the one-cycle `resp_valid` pulse, `resp_hit` reports the original lookup result and `resp_rdata` contains the read result or echoes the written word. The CPU must capture the response during that cycle. There is no response backpressure.

| State output | State | Action |
| --- | --- | --- |
| 0 | IDLE | Wait for an accepted request |
| 1 | CHECK_CACHE | Compare tag and valid bit, then increment the hit or miss counter |
| 2 | READ_MEMORY | Refill the cache and capture the RAM word |
| 3 | UPDATE_MEMORY | Write the cache and RAM on the same edge |
| 4 | RESPONSE | Present the response for one cycle, then return to IDLE |

The cycle count is measured from the accepting rising edge to the rising edge after which `resp_valid` first goes high. A read hit takes **1 cycle**. A read miss or any write takes **2 cycles**. The interface returns to IDLE after the response cycle.

The active-high synchronous `reset` clears the FSM, cache valid bits, and counters, and suppresses pending memory writes while asserted. Completed main-memory writes survive reset. The backing RAM starts with `100 + 10 × word_address` for reproducible demos. This model uses combinational reads and rising-edge writes. Its initialization and memory mapping on physical hardware depend on the target. The counters include both reads and writes and wrap modulo 2³².

## Demo sequence

| Step | Request | Result | Response data | Cycles | Hits / misses |
| --- | --- | --- | --- | --- | --- |
| 1 | Read A5 | Cold miss | 1750 | 2 | 0 / 1 |
| 2 | Read A5 | Hit | 1750 | 1 | 1 / 1 |
| 3 | Read B5 | Conflict miss | 1910 | 2 | 1 / 2 |
| 4 | Read A5 | Conflict miss | 1750 | 2 | 1 / 3 |
| 5 | Write A5 | Hit, writes cache and RAM | `0xDEADBEEF` | 2 | 2 / 3 |
| 6 | Read A5 | Hit | `0xDEADBEEF` | 1 | 3 / 3 |

The remaining transactions cover a write miss, a read hit on the newly allocated line, readback after eviction, addresses `0x00` and `0xFF`, and reads after reset interrupts a pending write. The testbench checks the exact response latency, data, cache line contents, RAM write count, and hit/miss totals.

Open `waveforms/cache_simulation.vcd` and add `clk`, `req_valid`, `req_ready`, `req_addr`, `state`, `resp_valid`, `resp_hit`, `resp_rdata`, `hit_count`, and `miss_count` from `cache_controller_tb`. Use `dut.cache_write` and `dut.mem_write` to compare the refill and write paths. Start with the first two A5 reads and follow the transitions through CHECK_CACHE and RESPONSE.

## Source and build files

| Path | Purpose |
| --- | --- |
| `rtl/cache_controller.v` | FSM, request registers, response and counters |
| `rtl/cache_memory.v` | Cache data, tags and valid bits |
| `rtl/main_memory.v` | Initialized backing RAM |
| `rtl/top.v` | Wires the controller and memories together |
| `testbench/cache_controller_tb.v` | Self-checking simulation and waveform generation |
| `waveforms/simulation_report.txt` | Recorded Icarus Verilog test results |
| `waveforms/cache_simulation.vcd` | Trace for GTKWave or another VCD viewer |
| `synthesis/synth.ys` | Yosys generic synthesis and structural check |
| `synthesis/synthesis_report.txt` | Synthesis log and cell counts |
| `synthesis/top.netlist.v` | Generated generic circuit netlist |

Yosys synthesizes the controller and both memories into a generic circuit. The cell counts describe that circuit. FPGA resource usage and timing depend on target-specific synthesis and place-and-route.

## Recorded verification

Icarus Verilog 13.0 passed all 13 transactions and the reset-during-write check. Yosys 0.71, run through YoWASP, reported zero structural problems and 18,722 generic cells across the synthesized hierarchy. The included VCD contains the RTL simulation trace.
