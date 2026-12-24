// ============================================================================
// skew_buffer.sv - Bo dem lech pha (tam giac) cho dau vao mang systolic
// ----------------------------------------------------------------------------
// Lane l duoc lam tre l chu ky. Nho vay, phan tu A[i][k] (hoac B[k][j])
// den PE(i,j) dung vao chu ky t = k + i + j, cung luc voi phan tu doi ung.
//
//      lane0 ─────────────────────────► out0   (tre 0)
//      lane1 ──[R]────────────────────► out1   (tre 1)
//      lane2 ──[R]──[R]───────────────► out2   (tre 2)
//      ...
// Tong so thanh ghi: DW * N(N-1)/2
// ============================================================================
`timescale 1ns/1ps

module skew_buffer #(
    parameter int N  = 4,
    parameter int DW = 8
) (
    /* verilator lint_off UNUSEDSIGNAL */   // khi N = 1 khong co thanh ghi nao
    input  logic                  clk,
    input  logic                  rst_n,
    /* verilator lint_on UNUSEDSIGNAL */
    input  logic [N-1:0][DW-1:0]  in_data,
    input  logic                  in_valid,
    output logic [N-1:0][DW-1:0]  out_data,
    output logic [N-1:0]          out_valid
);

    genvar l;
    generate
        for (l = 0; l < N; l++) begin : g_lane
            if (l == 0) begin : g_nodelay
                assign out_data[0]  = in_data[0];
                assign out_valid[0] = in_valid;
            end else begin : g_delay
                logic [l-1:0][DW-1:0] d;   // chuoi l thanh ghi du lieu
                logic [l-1:0]         v;   // chuoi l thanh ghi valid

                always_ff @(posedge clk or negedge rst_n) begin
                    if (!rst_n) begin
                        d <= '0;
                        v <= '0;
                    end else begin
                        d[0] <= in_data[l];
                        v[0] <= in_valid;
                        for (int s = 1; s < l; s++) begin
                            d[s] <= d[s-1];
                            v[s] <= v[s-1];
                        end
                    end
                end

                assign out_data[l]  = d[l-1];
                assign out_valid[l] = v[l-1];
            end
        end
    endgenerate

endmodule
