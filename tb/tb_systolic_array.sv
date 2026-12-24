// ============================================================================
// tb_systolic_array.sv - Kiem thu tich hop cho luoi N x N PE
// ----------------------------------------------------------------------------
// TB tu tao du lieu da skew theo cong thuc (doc lap voi skew_buffer):
//   chu ky t: a_row[i] = A[i][t-i],  b_col[j] = B[t-j][j]   neu 0 <= t-i < N
// Chay 3N-2 chu ky roi so sanh c_out voi ket qua chuan.
// Lap NUM_RAND lan, co clear giua cac lan.
// ============================================================================
`timescale 1ns/1ps

module tb_systolic_array;
    parameter int N        = 4;
    parameter int DW       = 8;
    parameter int ACC_W    = 32;
    parameter int NUM_RAND = 20;

    logic clk = 1'b0, rst_n, clear;
    logic [N-1:0][DW-1:0]           a_row, b_col;
    logic [N-1:0]                   a_row_v, b_col_v;
    logic [N-1:0][N-1:0][ACC_W-1:0] c_out;

    always #5 clk = ~clk;

    systolic_array #(.N(N), .DW(DW), .ACC_W(ACC_W)) dut (.*);

    int A [N][N], B [N][N], C [N][N];
    int errs = 0, n_run = 0;

    task automatic one_run();
        // golden
        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++) begin
                C[i][j] = 0;
                for (int k = 0; k < N; k++) C[i][j] += A[i][k] * B[k][j];
            end
        // clear 1 chu ky
        @(negedge clk) clear = 1; a_row_v = '0; b_col_v = '0;
        @(negedge clk) clear = 0;
        // cap du lieu da skew trong 3N-2 chu ky
        for (int t = 0; t < 3*N - 2; t++) begin
            for (int i = 0; i < N; i++) begin
                int k;
                k = t - i;
                if (k >= 0 && k < N) begin
                    a_row[i] = DW'(A[i][k]); a_row_v[i] = 1'b1;
                    b_col[i] = DW'(B[k][i]); b_col_v[i] = 1'b1;
                end else begin
                    a_row[i] = '0; a_row_v[i] = 1'b0;
                    b_col[i] = '0; b_col_v[i] = 1'b0;
                end
            end
            @(negedge clk);
        end
        a_row_v = '0; b_col_v = '0; a_row = '0; b_col = '0;
        // cho 2N chu ky de chac chan khong con du lieu dang chay
        repeat (2*N) @(negedge clk);
        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++)
                if ($signed(c_out[i][j]) !== C[i][j]) begin
                    errs++;
                    if (errs < 6) $display("  [ERR] run %0d C[%0d][%0d]=%0d exp %0d",
                                           n_run, i, j, $signed(c_out[i][j]), C[i][j]);
                end
        n_run++;
    endtask

    initial begin
        rst_n = 0; clear = 0; a_row = '0; b_col = '0; a_row_v = '0; b_col_v = '0;
        repeat (2) @(posedge clk);
        @(negedge clk) rst_n = 1;

        for (int r = 0; r < NUM_RAND; r++) begin
            foreach (A[i,j]) begin
                A[i][j] = int'($urandom_range(0, 255)) - 128;
                B[i][j] = int'($urandom_range(0, 255)) - 128;
            end
            one_run();
        end

        $display("==================================================");
        $display(" tb_systolic_array N=%0d: %0d lan nhan, %0d loi", N, n_run, errs);
        if (errs == 0) $display("ALL TESTS PASSED");
        else           $display("SOME TESTS FAILED");
        $finish;
    end
endmodule
