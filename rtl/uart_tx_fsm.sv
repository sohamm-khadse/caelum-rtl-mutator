// Compact UART Transmitter FSM (8N1)
// Yosys-clean SystemVerilog for caelum-rtl-mutator v0.3.0
module uart_tx_fsm #(
    parameter int CLKS_PER_BIT = 4
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       tx_start,
    input  logic [7:0] tx_data,
    output logic       tx_line,
    output logic       tx_busy
);
    typedef enum logic [1:0] {
        ST_IDLE  = 2'b00,
        ST_START = 2'b01,
        ST_DATA  = 2'b10,
        ST_STOP  = 2'b11
    } state_t;

    state_t     state;
    logic [7:0] shift_reg;
    logic [2:0] bit_idx;
    logic [7:0] clk_cnt;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= ST_IDLE;
            shift_reg <= 8'h00;
            bit_idx   <= 3'd0;
            clk_cnt   <= 8'd0;
            tx_line   <= 1'b1;
            tx_busy   <= 1'b0;
        end else begin
            case (state)
                ST_IDLE: begin
                    tx_line <= 1'b1;
                    tx_busy <= 1'b0;
                    clk_cnt <= 8'd0;
                    bit_idx <= 3'd0;
                    if (tx_start) begin
                        shift_reg <= tx_data;
                        tx_busy   <= 1'b1;
                        state     <= ST_START;
                    end
                end
                ST_START: begin
                    tx_line <= 1'b0;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 8'd0;
                        state   <= ST_DATA;
                    end else begin
                        clk_cnt <= clk_cnt + 8'd1;
                    end
                end
                ST_DATA: begin
                    tx_line <= shift_reg[bit_idx];
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 8'd0;
                        if (bit_idx == 3'd7) begin
                            bit_idx <= 3'd0;
                            state   <= ST_STOP;
                        end else begin
                            bit_idx <= bit_idx + 3'd1;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 8'd1;
                    end
                end
                ST_STOP: begin
                    tx_line <= 1'b1;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 8'd0;
                        state   <= ST_IDLE;
                    end else begin
                        clk_cnt <= clk_cnt + 8'd1;
                    end
                end
                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule
