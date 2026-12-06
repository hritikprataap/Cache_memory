`timescale 1ns/1ps
module cache_controller_tb;
    reg clk = 0;
    reg reset = 1;
    reg req_valid = 0, req_write = 0;
    reg [7:0] req_addr = 0;
    reg [31:0] req_wdata = 0;
    wire req_ready, resp_valid, resp_hit;
    wire [31:0] resp_rdata, hit_count, miss_count;
    wire [2:0] state;
    integer expected_hits = 0, expected_misses = 0;
    integer transactions = 0;
    localparam [31:0] A5_NEW = 32'hDEADBEEF, C5_NEW = 32'h12345678;

    top dut (
        .clk(clk), .reset(reset), .req_valid(req_valid), .req_write(req_write),
        .req_addr(req_addr), .req_wdata(req_wdata), .req_ready(req_ready),
        .resp_valid(resp_valid), .resp_hit(resp_hit), .resp_rdata(resp_rdata),
        .hit_count(hit_count), .miss_count(miss_count), .state(state)
    );

    always #5 clk = ~clk;

    task fail;
        input [8*100-1:0] message;
        begin
            $display("FAIL at %0t: %0s", $time, message);
            $finish_and_return(1);
        end
    endtask

    task transact;
        input is_write;
        input [7:0] address;
        input [31:0] write_data, expected_data;
        input expected_hit;
        integer cycles, expected_cycles, memory_writes;
        reg [31:0] original_memory;
        begin
            @(negedge clk);
            if (req_ready !== 1'b1) fail("Controller was not ready");
            original_memory = dut.memory.words[address];
            req_valid = 1;
            req_write = is_write;
            req_addr = address;
            req_wdata = write_data;

            @(posedge clk);
            @(negedge clk);
            req_valid = 0;
            // Change CPU inputs immediately after acceptance to test request latching.
            req_write = !is_write;
            req_addr = ~address;
            req_wdata = ~write_data;
            cycles = 0;
            memory_writes = 0;
            expected_cycles = (!is_write && expected_hit) ? 1 : 2;
            if (state !== 3'd1) fail("Expected CHECK_CACHE after acceptance");

            while (resp_valid !== 1'b1 && cycles < 3) begin
                if (req_ready !== 1'b0) fail("Ready asserted while busy");
                if (dut.mem_write) memory_writes = memory_writes + 1;
                @(posedge clk);
                @(negedge clk);
                cycles = cycles + 1;
                if (cycles == 1 && expected_cycles == 2 &&
                    state !== (is_write ? 3'd3 : 3'd2))
                    fail("Wrong memory access state");
            end

            if (resp_valid !== 1'b1 || state !== 3'd4 || req_ready !== 1'b0 ||
                cycles != expected_cycles || resp_hit !== expected_hit ||
                resp_rdata !== expected_data) begin
                $display("addr=%h hit=%b/%b data=%h/%h cycles=%0d/%0d",
                         address, resp_hit, expected_hit, resp_rdata, expected_data,
                         cycles, expected_cycles);
                fail("Response mismatch");
            end

            if (memory_writes != (is_write ? 1 : 0))
                fail("Unexpected number of RAM writes");
            if (dut.memory.words[address] !== (is_write ? write_data : original_memory))
                fail("RAM contents mismatch");
            if (dut.cache.valid[address[3:0]] !== 1'b1 ||
                dut.cache.tags[address[3:0]] !== address[7:4] ||
                dut.cache.words[address[3:0]] !== expected_data)
                fail("Cache line contents mismatch");

            if (expected_hit) expected_hits = expected_hits + 1;
            else expected_misses = expected_misses + 1;
            if (hit_count !== expected_hits || miss_count !== expected_misses)
                fail("Hit/miss counters mismatch");
            transactions = transactions + 1;
            $display("PASS %0d %s addr=%h hit=%b data=%08h cycles=%0d hits=%0d misses=%0d",
                     transactions, is_write ? "WRITE" : " READ", address,
                     resp_hit, resp_rdata, cycles, hit_count, miss_count);

            @(posedge clk);
            @(negedge clk);
            if (req_ready !== 1'b1 || resp_valid !== 1'b0)
                fail("Controller did not return to IDLE after one response cycle");
        end
    endtask

    task reset_cache;
        begin
            @(negedge clk);
            reset = 1;
            @(posedge clk);
            @(negedge clk);
            expected_hits = 0;
            expected_misses = 0;
            if (dut.cache.valid !== 16'b0 || hit_count !== 32'b0 || miss_count !== 32'b0 ||
                state !== 3'd0 || resp_valid !== 1'b0 || req_ready !== 1'b0)
                fail("Reset state mismatch");
            reset = 0;
        end
    endtask

    initial begin
        $dumpfile("waveforms/cache_simulation.vcd");
        $dumpvars(0, cache_controller_tb);
        reset_cache;
        transact(0, 8'hA5, 0, 1750, 0);
        transact(0, 8'hA5, 0, 1750, 1);
        transact(0, 8'hB5, 0, 1910, 0);
        transact(0, 8'hA5, 0, 1750, 0);
        transact(1, 8'hA5, A5_NEW, A5_NEW, 1);
        transact(0, 8'hA5, 0, A5_NEW, 1);
        transact(1, 8'hC5, C5_NEW, C5_NEW, 0);
        transact(0, 8'hC5, 0, C5_NEW, 1);
        transact(0, 8'hA5, 0, A5_NEW, 0);
        transact(0, 8'h00, 0, 100, 0);
        transact(0, 8'hFF, 0, 2650, 0);

        // Interrupt a pending write before UPDATE_MEMORY can commit it.
        @(negedge clk);
        req_valid = 1;
        req_write = 1;
        req_addr = 8'hA5;
        req_wdata = 32'hBAD0BAD0;
        @(posedge clk);
        @(negedge clk);
        req_valid = 0;
        @(posedge clk);
        @(negedge clk);
        if (state !== 3'd3) fail("Expected pending write before reset");
        reset = 1;
        reset_cache;
        transact(0, 8'hA5, 0, A5_NEW, 0);
        transact(0, 8'hC5, 0, C5_NEW, 0);
        $display("PASS all %0d transactions and reset during a pending write", transactions);
        $finish;
    end

    initial begin
        #10000;
        fail("Simulation timeout");
    end
endmodule
