`timescale 1ns/1ps
module cache_memory (
    input wire clk, reset, write_enable,
    input wire [7:0] address,
    input wire [31:0] write_data,
    output wire hit,
    output wire [31:0] read_data
);
    wire [3:0] index = address[3:0];
    wire [3:0] tag = address[7:4];
    reg [15:0] valid;
    reg [3:0] tags [0:15];
    reg [31:0] words [0:15];

    assign hit = valid[index] && tags[index] == tag;
    assign read_data = words[index];

    always @(posedge clk) begin
        if (reset)
            valid <= 16'b0;
        else if (write_enable) begin
            valid[index] <= 1'b1;
            tags[index] <= tag;
            words[index] <= write_data;
        end
    end
endmodule
