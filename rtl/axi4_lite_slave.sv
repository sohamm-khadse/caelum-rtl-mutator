module axi4_lite_slave #(
    parameter int ADDR_WIDTH = 32,
    parameter int DATA_WIDTH = 32
) (
    input  logic                    clk,
    input  logic                    rst_n,

    // Write address channel
    input  logic [ADDR_WIDTH-1:0]   s_axil_awaddr,
    input  logic                    s_axil_awvalid,
    output logic                    s_axil_awready,

    // Write data channel
    input  logic [DATA_WIDTH-1:0]   s_axil_wdata,
    input  logic [DATA_WIDTH/8-1:0] s_axil_wstrb,
    input  logic                    s_axil_wvalid,
    output logic                    s_axil_wready,

    // Write response channel
    output logic [1:0]              s_axil_bresp,
    output logic                    s_axil_bvalid,
    input  logic                    s_axil_bready
);

    logic [DATA_WIDTH-1:0] reg_data;
    logic                  awvalid_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_axil_awready <= 1'b0;
            s_axil_wready  <= 1'b0;
            s_axil_bvalid  <= 1'b0;
            s_axil_bresp   <= 2'b00;
            reg_data       <= '0;
            awvalid_q      <= 1'b0;
        end else begin
            // Hold handshake valid until ready asserts
            if (awvalid_q && !s_axil_awready) awvalid_q <= 1'b1;

            s_axil_awready <= s_axil_awvalid && !s_axil_awready;
            s_axil_wready  <= s_axil_wvalid  && !s_axil_wready;

            if (s_axil_wvalid && s_axil_wready) begin
                if (s_axil_wstrb[0]) reg_data[7:0]   <= s_axil_wdata[7:0];
                if (s_axil_wstrb[1]) reg_data[15:8]  <= s_axil_wdata[15:8];
                if (s_axil_wstrb[2]) reg_data[23:16] <= s_axil_wdata[23:16];
                if (s_axil_wstrb[3]) reg_data[31:24] <= s_axil_wdata[31:24];
                s_axil_bvalid <= 1'b1;
                s_axil_bresp  <= 2'b00;
            end else if (s_axil_bvalid && s_axil_bready) begin
                s_axil_bvalid <= 1'b0;
            end
        end
    end

endmodule
