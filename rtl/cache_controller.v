`timescale 1ns/1ps
module cache_controller (
    input wire clk, reset,
    input wire req_valid, req_write,
    input wire [7:0] req_addr,
    input wire [31:0] req_wdata,
    output wire req_ready, resp_valid,
    output reg resp_hit,
    output reg [31:0] resp_rdata, hit_count, miss_count,
    output reg [2:0] state,
    output reg [7:0] active_addr,
    output wire cache_write, mem_write,
    output wire [31:0] store_data,
    input wire cache_hit,
    input wire [31:0] cache_data, mem_data
);
    localparam IDLE = 3'd0, CHECK_CACHE = 3'd1, READ_MEMORY = 3'd2,
               UPDATE_MEMORY = 3'd3, RESPONSE = 3'd4;

    reg active_write;
    reg [31:0] active_wdata;

    assign req_ready = !reset && state == IDLE;
    assign resp_valid = !reset && state == RESPONSE;
    assign cache_write = !reset && (state == READ_MEMORY || state == UPDATE_MEMORY);
    assign mem_write = !reset && state == UPDATE_MEMORY;
    assign store_data = state == READ_MEMORY ? mem_data : active_wdata;

    always @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            active_addr <= 0;
            active_write <= 0;
            active_wdata <= 0;
            resp_hit <= 0;
            resp_rdata <= 0;
            hit_count <= 0;
            miss_count <= 0;
        end else begin
            case (state)
                IDLE: if (req_valid) begin
                    active_addr <= req_addr;
                    active_write <= req_write;
                    active_wdata <= req_wdata;
                    state <= CHECK_CACHE;
                end
                CHECK_CACHE: begin
                    resp_hit <= cache_hit;
                    if (cache_hit)
                        hit_count <= hit_count + 1'b1;
                    else
                        miss_count <= miss_count + 1'b1;

                    if (active_write)
                        state <= UPDATE_MEMORY;
                    else if (cache_hit) begin
                        resp_rdata <= cache_data;
                        state <= RESPONSE;
                    end else
                        state <= READ_MEMORY;
                end
                READ_MEMORY: begin
                    resp_rdata <= mem_data;
                    state <= RESPONSE;
                end
                UPDATE_MEMORY: begin
                    resp_rdata <= active_wdata;
                    state <= RESPONSE;
                end
                RESPONSE: state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule
