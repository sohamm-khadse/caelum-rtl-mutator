// Compact Dual-Clock Asynchronous FIFO (Gray-code pointer sync)
// Yosys-clean SystemVerilog for caelum-rtl-mutator benchmarking
module async_fifo #(
    parameter int DATA_W = 8,
    parameter int ADDR_W = 4  // Depth = 2**ADDR_W = 16
) (
    // Write clock domain
    input  logic              wr_clk,
    input  logic              wr_rst_n,
    input  logic              wr_en,
    input  logic [DATA_W-1:0] wr_data,
    output logic              full,

    // Read clock domain
    input  logic              rd_clk,
    input  logic              rd_rst_n,
    input  logic              rd_en,
    output logic [DATA_W-1:0] rd_data,
    output logic              empty
);

    localparam int DEPTH = 1 << ADDR_W;
    localparam int PTR_W = ADDR_W + 1;

    // Dual-port storage array
    logic [DATA_W-1:0] mem [0:DEPTH-1];

    // Binary and Gray pointers
    logic [PTR_W-1:0] wr_bin, wr_bin_next;
    logic [PTR_W-1:0] wr_gray, wr_gray_next;
    logic [PTR_W-1:0] rd_bin, rd_bin_next;
    logic [PTR_W-1:0] rd_gray, rd_gray_next;

    // 2-FF clock-domain crossing synchronizers
    logic [PTR_W-1:0] rd_gray_sync1, rd_gray_sync2;
    logic [PTR_W-1:0] wr_gray_sync1, wr_gray_sync2;

    // -------------------------------------------------------------------------
    // Write Clock Domain
    // -------------------------------------------------------------------------
    assign wr_bin_next  = wr_bin + {{(PTR_W-1){1'b0}}, (wr_en && !full)};
    assign wr_gray_next = (wr_bin_next >> 1) ^ wr_bin_next;

    always_ff @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            wr_bin        <= '0;
            wr_gray       <= '0;
            rd_gray_sync1 <= '0;
            rd_gray_sync2 <= '0;
        end else begin
            wr_bin        <= wr_bin_next;
            wr_gray       <= wr_gray_next;
            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;
        end
    end

    always_ff @(posedge wr_clk) begin
        if (wr_en && !full) begin
            mem[wr_bin[ADDR_W-1:0]] <= wr_data;
        end
    end

    // Full condition: MSBs inverted, lower bits match synchronized read Gray
    assign full = (wr_gray == {~rd_gray_sync2[PTR_W-1:PTR_W-2],
                                rd_gray_sync2[PTR_W-3:0]});

    // -------------------------------------------------------------------------
    // Read Clock Domain
    // -------------------------------------------------------------------------
    assign rd_bin_next  = rd_bin + {{(PTR_W-1){1'b0}}, (rd_en && !empty)};
    assign rd_gray_next = (rd_bin_next >> 1) ^ rd_bin_next;

    always_ff @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            rd_bin        <= '0;
            rd_gray       <= '0;
            wr_gray_sync1 <= '0;
            wr_gray_sync2 <= '0;
        end else begin
            rd_bin        <= rd_bin_next;
            rd_gray       <= rd_gray_next;
            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;
        end
    end

    assign rd_data = mem[rd_bin[ADDR_W-1:0]];

    // Empty condition: read Gray matches synchronized write Gray
    assign empty = (rd_gray == wr_gray_sync2);

endmodule
