// ============================================================================
// tb_pe.sv - Unit test cho Processing Element
// ----------------------------------------------------------------------------
// Kiem tra:
//   1. MAC dung voi so co dau (ngau nhien NUM_CYC chu ky)
//   2. Chi tich luy khi ca a_vin va b_vin = 1
//   3. clear dua acc ve 0 (va uu tien hon MAC)
//   4. a_out/b_out/a_vout/b_vout = dau vao tre dung 1 chu ky
//   5. Bien: (-128)*(-128), 127*127, (-128)*127 tich luy nhieu lan
// ============================================================================
`timescale 1ns/1ps

module tb_pe;
    parameter int DW      = 8;
    parameter int ACC_W   = 32;
    parameter int NUM_CYC = 2000;

    logic clk = 1'b0, rst_n, clear;
    logic signed [DW-1:0]    a_in, b_in, a_out, b_out;
    logic                    a_vin, b_vin, a_vout, b_vout;
    logic signed [ACC_W-1:0] acc;

    always #5 clk = ~clk;

    pe #(.DW(DW), .ACC_W(ACC_W)) dut (.*);

    longint model_acc;
    int     errs = 0;
    int     n_chk = 0;

    // Dua 1 bo gia tri vao o canh xuong, kiem tra o canh xuong ke tiep
    task automatic drive_and_check(input int a, input int b,
                                   input bit va, input bit vb, input bit clr);
        @(negedge clk);
        a_in = DW'(a); b_in = DW'(b); a_vin = va; b_vin = vb; clear = clr;
        // model
        if (clr)           model_acc = 0;
        else if (va && vb) model_acc = model_acc + longint'(a) * longint'(b);
        @(posedge clk); #1;
        n_chk++;
        if (acc !== ACC_W'(model_acc)) begin
            errs++;
            if (errs < 6) $display("  [ERR] acc=%0d model=%0d (a=%0d b=%0d va=%0b vb=%0b clr=%0b)",
                                   acc, model_acc, a, b, va, vb, clr);
        end
        if (a_out !== DW'(a) || b_out !== DW'(b) || a_vout !== va || b_vout !== vb) begin
            errs++;
            if (errs < 6) $display("  [ERR] du lieu chuyen tiep sai: a_out=%0d b_out=%0d", a_out, b_out);
        end
    endtask

    function automatic int rs8();
        return int'($urandom_range(0, 255)) - 128;
    endfunction

    initial begin
        rst_n = 0; clear = 0; a_in = 0; b_in = 0; a_vin = 0; b_vin = 0;
        model_acc = 0;
        repeat (2) @(posedge clk);
        #1;
        if (acc !== '0 || a_vout !== 1'b0) begin errs++; $display("  [ERR] reset sai"); end
        rst_n = 1;

        // 1+2+3: ngau nhien, valid ngau nhien, clear thinh thoang
        for (int t = 0; t < NUM_CYC; t++)
            drive_and_check(rs8(), rs8(),
                            ($urandom_range(0, 9) != 0),   // valid 90%
                            ($urandom_range(0, 9) != 0),
                            ($urandom_range(0, 99) == 0)); // clear 1%

        // 3b: clear dong thoi voi valid -> clear thang
        drive_and_check(100, 100, 1, 1, 1);

        // 5: bien
        for (int t = 0; t < 64; t++) drive_and_check(-128, -128, 1, 1, 0);
        drive_and_check(0, 0, 0, 0, 1);
        for (int t = 0; t < 64; t++) drive_and_check(127, 127, 1, 1, 0);
        drive_and_check(0, 0, 0, 0, 1);
        for (int t = 0; t < 64; t++) drive_and_check(-128, 127, 1, 1, 0);

        $display("==================================================");
        $display(" tb_pe: %0d lan kiem tra, %0d loi", n_chk, errs);
        if (errs == 0) $display("ALL TESTS PASSED");
        else           $display("SOME TESTS FAILED");
        $finish;
    end
endmodule
