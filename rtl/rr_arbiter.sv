// Compact N-way Round-Robin Arbiter
// Yosys-clean SystemVerilog for caelum-rtl-mutator v0.3.0
module rr_arbiter #(
    parameter int N = 4
) (
    input  logic         clk,
    input  logic         rst_n,
    input  logic [N-1:0] req,
    output logic [N-1:0] grant
);
    logic [N-1:0] mask;
    logic [N-1:0] masked_req;
    logic [N-1:0] masked_grant;
    logic [N-1:0] unmasked_grant;

    assign masked_req = req & mask;

    // Simple lowest-set-bit isolate: x & (~x + 1)
    assign masked_grant   = masked_req & (~masked_req + {{(N-1){1'b0}}, 1'b1});
    assign unmasked_grant = req        & (~req        + {{(N-1){1'b0}}, 1'b1});

    assign grant = (|masked_req) ? masked_grant : unmasked_grant;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mask <= {N{1'b1}};
        end else if (|grant) begin
            // Mask out granted bit and all lower bits for fairness
            mask <= ~((grant - {{(N-1){1'b0}}, 1'b1}) | grant);
        end
    end
endmodule
