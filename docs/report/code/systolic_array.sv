// ============================================================================
// systolic_array.sv - Luoi N x N PE, kieu Output-Stationary
// ----------------------------------------------------------------------------
//            b_col[0]   b_col[1]  ...  b_col[N-1]
//               │          │              │
//   a_row[0] ─►PE00 ────► PE01 ──► ... ► PE0,N-1
//               │          │              │
//   a_row[1] ─►PE10 ────► PE11 ──► ... ► PE1,N-1
//               ...
//   a_row[N-1]►PEN-1,0 ─► ...         ► PEN-1,N-1
//
// Dau vao da duoc skew o ben ngoai (skew_buffer).
// c_out[i][j] = acc cua PE(i,j) = C[i][j]
// ============================================================================
`timescale 1ns/1ps

module systolic_array #(
    parameter int N     = 4,
    parameter int DW    = 8,
    parameter int ACC_W = 32
) (
    input  logic                           clk,
    input  logic                           rst_n,
    input  logic                           clear,

    input  logic [N-1:0][DW-1:0]           a_row,      // vao cot trai
    input  logic [N-1:0]                   a_row_v,
    input  logic [N-1:0][DW-1:0]           b_col,      // vao hang tren
    input  logic [N-1:0]                   b_col_v,

    output logic [N-1:0][N-1:0][ACC_W-1:0] c_out       // c_out[i][j]
);

    // Day noi ngang: a_h[i][j] la dau vao a cua PE(i,j); a_h[i][N] la dau ra cuoi hang
    // Day noi doc : b_v[i][j] la dau vao b cua PE(i,j); b_v[N][j] la dau ra cuoi cot
    // (dau ra o bien phai/duoi khong dung -> tat canh bao UNUSED cua Verilator)
    /* verilator lint_off UNUSEDSIGNAL */
    logic [N-1:0][N:0][DW-1:0] a_h;
    logic [N-1:0][N:0]         a_hv;
    logic [N:0][N-1:0][DW-1:0] b_v;
    logic [N:0][N-1:0]         b_vv;
    /* verilator lint_on UNUSEDSIGNAL */

    genvar i, j;
    generate
        // Bien trai / bien tren
        for (i = 0; i < N; i++) begin : g_edge_a
            assign a_h[i][0]  = a_row[i];
            assign a_hv[i][0] = a_row_v[i];
        end
        for (j = 0; j < N; j++) begin : g_edge_b
            assign b_v[0][j]  = b_col[j];
            assign b_vv[0][j] = b_col_v[j];
        end

        // Luoi PE
        for (i = 0; i < N; i++) begin : g_row
            for (j = 0; j < N; j++) begin : g_col
                logic signed [ACC_W-1:0] acc_ij;

                pe #(.DW(DW), .ACC_W(ACC_W)) u_pe (
                    .clk    (clk),
                    .rst_n  (rst_n),
                    .clear  (clear),
                    .a_in   (a_h[i][j]),
                    .a_vin  (a_hv[i][j]),
                    .a_out  (a_h[i][j+1]),
                    .a_vout (a_hv[i][j+1]),
                    .b_in   (b_v[i][j]),
                    .b_vin  (b_vv[i][j]),
                    .b_out  (b_v[i+1][j]),
                    .b_vout (b_vv[i+1][j]),
                    .acc    (acc_ij)
                );

                assign c_out[i][j] = acc_ij;
            end
        end
    endgenerate

endmodule
