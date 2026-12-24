// ============================================================================
// tb_skew_buffer.sv - Unit test cho bo dem lech pha
// ----------------------------------------------------------------------------
// Moi chu ky dua du lieu ngau nhien vao tat ca lane, luu lich su trong TB.
// Kiem tra: out_data[l] (chu ky t) == in_data[l] (chu ky t-l)
//           out_valid[l] (chu ky t) == in_valid (chu ky t-l)
// ============================================================================
`timescale 1ns/1ps

module tb_skew_buffer;
    parameter int N       = 4;
    parameter int DW      = 8;
    parameter int NUM_CYC = 500;

    logic clk = 1'b0, rst_n;
    logic [N-1:0][DW-1:0] in_data, out_data;
    logic                 in_valid;
    logic [N-1:0]         out_valid;

    always #5 clk = ~clk;

    skew_buffer #(.N(N), .DW(DW)) dut (.*);

    // lich su dau vao
    logic [N-1:0][DW-1:0] hist_d [NUM_CYC];
    logic                 hist_v [NUM_CYC];
    int errs = 0, n_chk = 0;

    initial begin
        rst_n = 0; in_data = '0; in_valid = 0;
        repeat (2) @(posedge clk);
        @(negedge clk) rst_n = 1;

        for (int t = 0; t < NUM_CYC; t++) begin
            // dat dau vao moi o canh xuong
            for (int l = 0; l < N; l++) in_data[l] = DW'($urandom);
            in_valid  = $urandom_range(0, 1);
            hist_d[t] = in_data;
            hist_v[t] = in_valid;
            #1;
            // kiem tra dau ra (to hop) trong chu ky t
            for (int l = 0; l < N; l++) begin
                logic [DW-1:0] exp_d;
                logic          exp_v;
                if (t - l >= 0) begin
                    exp_d = hist_d[t-l][l];
                    exp_v = hist_v[t-l];
                end else begin
                    exp_d = '0;   // gia tri reset
                    exp_v = 1'b0;
                end
                n_chk++;
                if (out_data[l] !== exp_d || out_valid[l] !== exp_v) begin
                    errs++;
                    if (errs < 6)
                        $display("  [ERR] t=%0d lane=%0d out=%0h/%0b exp=%0h/%0b",
                                 t, l, out_data[l], out_valid[l], exp_d, exp_v);
                end
            end
            @(negedge clk);
        end

        $display("==================================================");
        $display(" tb_skew_buffer N=%0d: %0d lan kiem tra, %0d loi", N, n_chk, errs);
        if (errs == 0) $display("ALL TESTS PASSED");
        else           $display("SOME TESTS FAILED");
        $finish;
    end
endmodule
