// Compact AXI4-Stream Synchronous FIFO
// Yosys-clean SystemVerilog for caelum-rtl-mutator v0.3.0
module axis_fifo #(
    parameter int DATA_W = 8,
    parameter int ADDR_W = 4
) (
    input  logic              clk,
    input  logic              rst_n,

    // Slave AXI4-Stream input
    input  logic [DATA_W-1:0] s_axis_tdata,
    input  logic              s_axis_tvalid,
    output logic              s_axis_tready,

    // Master AXI4-Stream output
    output logic [DATA_W-1:0] m_axis_tdata,
    output logic              m_axis_tvalid,
    input  logic              m_axis_tready
);
    localparam int DEPTH = 1 << ADDR_W;
    localparam int PTR_W = ADDR_W + 1;

    logic [DATA_W-1:0] mem [0:DEPTH-1];
    logic [PTR_W-1:0]  wr_ptr, rd_ptr;

    wire full  = (wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]) &&
                 (wr_ptr[ADDR_W]     != rd_ptr[ADDR_W]);
    wire empty = (wr_ptr == rd_ptr);

    assign s_axis_tready = !full;
    assign m_axis_tvalid = !empty;
    assign m_axis_tdata  = mem[rd_ptr[ADDR_W-1:0]];

    wire wr_hs = s_axis_tvalid && s_axis_tready;
    wire rd_hs = m_axis_tvalid && m_axis_tready;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
        end else begin
            if (wr_hs) begin
                mem[wr_ptr[ADDR_W-1:0]] <= s_axis_tdata;
                wr_ptr <= wr_ptr + {{(PTR_W-1){1'b0}}, 1'b1};
            end
            if (rd_hs) begin
                rd_ptr <= rd_ptr + {{(PTR_W-1){1'b0}}, 1'b1};
            end
        end
    end
endmodule
