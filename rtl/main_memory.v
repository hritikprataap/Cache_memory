`timescale 1ns/1ps
module main_memory (
    input wire clk, write_enable,
    input wire [7:0] address,
    input wire [31:0] write_data,
    output wire [31:0] read_data
);
    reg [31:0] words [0:255];
    integer i;

    // Deterministic power-up contents for simulation and the Yosys demo.
    initial begin
        for (i = 0; i < 256; i = i + 1)
            words[i] = 32'd100 + 32'd10 * i;
    end

    assign read_data = words[address];

    always @(posedge clk) begin
        if (write_enable)
            words[address] <= write_data;
    end
endmodule
