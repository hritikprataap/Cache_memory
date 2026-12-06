`timescale 1ns/1ps
module top (
    input wire clk, reset,
    input wire req_valid, req_write,
    input wire [7:0] req_addr,
    input wire [31:0] req_wdata,
    output wire req_ready, resp_valid, resp_hit,
    output wire [31:0] resp_rdata, hit_count, miss_count,
    output wire [2:0] state
);
    wire [7:0] active_addr;
    wire cache_write, mem_write, cache_hit;
    wire [31:0] store_data, cache_data, mem_data;

    cache_controller controller (
        .clk(clk), .reset(reset),
        .req_valid(req_valid), .req_write(req_write),
        .req_addr(req_addr), .req_wdata(req_wdata), .req_ready(req_ready),
        .resp_valid(resp_valid), .resp_hit(resp_hit), .resp_rdata(resp_rdata),
        .hit_count(hit_count), .miss_count(miss_count), .state(state),
        .active_addr(active_addr), .cache_write(cache_write), .mem_write(mem_write),
        .store_data(store_data), .cache_hit(cache_hit),
        .cache_data(cache_data), .mem_data(mem_data)
    );

    cache_memory cache (
        .clk(clk), .reset(reset), .write_enable(cache_write),
        .address(active_addr), .write_data(store_data),
        .hit(cache_hit), .read_data(cache_data)
    );

    main_memory memory (
        .clk(clk), .write_enable(mem_write), .address(active_addr),
        .write_data(store_data), .read_data(mem_data)
    );
endmodule
