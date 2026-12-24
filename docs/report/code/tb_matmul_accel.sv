// ============================================================================
// tb_matmul_accel.sv - Testbench tu kiem tra cho matmul_accel
// ----------------------------------------------------------------------------
// - Sinh ma tran A, B (INT8 co dau), tinh ket qua chuan (golden model) trong TB
// - Nap vao DUT, chay, doc ket qua, so sanh tung phan tu
// - Cac kich ban: zero, identity, max*max, min*min, min*max, tam giac,
//   ngau nhien (NUM_RAND lan), chay lien tiep (kiem tra xoa bo tich luy)
// - Do so chu ky va in thong luong
// Tuy chon: +VCD -> xuat waveform ra file wave.vcd
// ============================================================================
`timescale 1ns/1ps

module tb_matmul_accel;

    parameter int N        = 4;
    parameter int DW       = 8;
    parameter int ACC_W    = 32;
    parameter int NUM_RAND = 50;
    parameter int SEED     = 12345;
    localparam int IW      = (N > 1) ? $clog2(N) : 1;

    // ---------------- tin hieu DUT ----------------
    logic             clk = 1'b0;
    logic             rst_n;
    logic             a_we, b_we;
    logic [IW-1:0]    wr_row, wr_col;
    logic [DW-1:0]    wr_data;
    logic             start, busy, done;
    logic [IW-1:0]    rd_row, rd_col;
    logic [ACC_W-1:0] rd_data;
    logic [31:0]      perf_cycles;

    always #5 clk = ~clk;   // 100 MHz

    matmul_accel #(.N(N), .DW(DW), .ACC_W(ACC_W)) dut (
        .clk(clk), .rst_n(rst_n),
        .a_we(a_we), .b_we(b_we), .wr_row(wr_row), .wr_col(wr_col), .wr_data(wr_data),
        .start(start), .busy(busy), .done(done),
        .rd_row(rd_row), .rd_col(rd_col), .rd_data(rd_data),
        .perf_cycles(perf_cycles)
    );

    // ---------------- du lieu kiem tra ----------------
    int A    [N][N];
    int B    [N][N];
    int Cref [N][N];

    int n_tests  = 0;
    int n_pass   = 0;
    int n_errors = 0;
    int last_cycles;
    int seed_v;

    // ---------------- tien ich ----------------
    function automatic int clip8(int x);
        int lo, hi;
        lo = -(1 << (DW-1));
        hi =  (1 << (DW-1)) - 1;
        if (x < lo) return lo;
        if (x > hi) return hi;
        return x;
    endfunction

    function automatic int rand_s8();
        int r;
        r = $urandom_range(0, (1 << DW) - 1);
        return r - (1 << (DW-1));          // [-128, 127]
    endfunction

    task automatic golden();
        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++) begin
                Cref[i][j] = 0;
                for (int k = 0; k < N; k++)
                    Cref[i][j] += A[i][k] * B[k][j];
            end
    endtask

    task automatic load_mats();
        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++) begin
                @(negedge clk);
                a_we    = 1'b1; b_we = 1'b0;
                wr_row  = IW'(i); wr_col = IW'(j);
                wr_data = DW'(A[i][j]);
                @(negedge clk);
                a_we    = 1'b0; b_we = 1'b1;
                wr_data = DW'(B[i][j]);
            end
        @(negedge clk);
        a_we = 1'b0; b_we = 1'b0;
    endtask

    task automatic run_and_check(input string name);
        int errs;
        int got;
        int t0;
        errs = 0;

        load_mats();
        golden();

        @(negedge clk) start = 1'b1;
        @(negedge clk) start = 1'b0;

        t0 = 0;
        while (!done) begin
            @(posedge clk); #1;
            t0++;
            if (t0 > 100*N + 100) begin
                $display("[FATAL] Timeout cho done trong test %s", name);
                $finish;
            end
        end
        @(posedge clk); #1;          // perf_cycles cap nhat o canh cuoi DONE
        last_cycles = perf_cycles;

        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++) begin
                rd_row = IW'(i); rd_col = IW'(j);
                #1;
                got = $signed(rd_data);
                if (got !== Cref[i][j]) begin
                    errs++;
                    if (errs <= 5)
                        $display("  [MISMATCH] %s C[%0d][%0d]: got %0d, expected %0d",
                                 name, i, j, got, Cref[i][j]);
                end
            end

        n_tests++;
        if (errs == 0) begin
            n_pass++;
            $display("[PASS] %-14s N=%0d  cycles=%0d", name, N, last_cycles);
        end else begin
            n_errors += errs;
            $display("[FAIL] %-14s N=%0d  %0d phan tu sai", name, N, errs);
        end
    endtask

    // Kiem tra ket qua dang nam trong DUT so voi Cref, tra ve so phan tu sai
    task automatic check_result(input string name, output int errs);
        int got;
        errs = 0;
        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++) begin
                rd_row = IW'(i); rd_col = IW'(j);
                #1;
                got = $signed(rd_data);
                if (got !== Cref[i][j]) begin
                    errs++;
                    if (errs <= 5)
                        $display("  [MISMATCH] %s C[%0d][%0d]: got %0d, expected %0d",
                                 name, i, j, got, Cref[i][j]);
                end
            end
    endtask

    task automatic report(input string name, input int errs, input string extra);
        n_tests++;
        if (errs == 0) begin
            n_pass++;
            $display("[PASS] %-14s N=%0d  %s", name, N, extra);
        end else begin
            n_errors += errs;
            $display("[FAIL] %-14s N=%0d  %0d loi  %s", name, N, errs, extra);
        end
    endtask

    // Phat start lan 2 khi DUT dang busy: phai bi bo qua, ket qua va
    // so chu ky khong doi, done chi xuat hien dung 1 lan, rong 1 chu ky
    // Dem so xung done (chay song song voi moi kich ban)
    int done_count = 0;
    always @(posedge clk) if (done) done_count++;

    task automatic test_start_while_busy();
        int errs, d0, n_done;
        errs = 0;
        load_mats();
        golden();
        d0 = done_count;
        // start giu muc cao 2 chu ky: chu ky thu 2 roi vao luc DUT da busy
        @(negedge clk) start = 1'b1;
        @(negedge clk);
        if (!busy) begin errs++; $display("  [ERR] busy=0 sau start"); end
        @(negedge clk) start = 1'b0;
        // them 1 xung start nua o giua FEED/DRAIN (neu con dang tinh)
        if (busy) begin
            @(negedge clk) start = 1'b1;
            @(negedge clk) start = 1'b0;
        end
        // theo doi them 6N+10 chu ky
        repeat (6*N + 10) @(negedge clk);
        n_done = done_count - d0;
        if (n_done != 1) begin
            errs++; $display("  [ERR] done xuat hien %0d lan (mong doi 1)", n_done);
        end
        if (busy) begin errs++; $display("  [ERR] DUT tu khoi dong lai"); end
        if (perf_cycles != 32'(3*N)) begin
            errs++; $display("  [ERR] perf_cycles=%0d (mong doi %0d)", perf_cycles, 3*N);
        end
        begin
            int e2;
            check_result("start_busy", e2);
            errs += e2;
        end
        report("start_busy", errs, $sformatf("done=%0d lan", n_done));
    endtask

    // Kiem tra done chi rong dung 1 chu ky
    int done_w_max = 0, done_w_cur = 0;
    always @(posedge clk) begin
        if (done) begin
            done_w_cur++;
            if (done_w_cur > done_w_max) done_w_max = done_w_cur;
        end else done_w_cur = 0;
    end

    // Reset giua chung khi dang FEED: DUT phai ve IDLE ngay, sau do chay lai dung
    task automatic test_reset_midway();
        int errs;
        errs = 0;
        load_mats();
        @(negedge clk) start = 1'b1;
        @(negedge clk) start = 1'b0;
        repeat ((N > 1) ? N/2 + 1 : 1) @(negedge clk);
        rst_n = 1'b0;
        #1;
        if (busy || done) begin errs++; $display("  [ERR] reset khong dua DUT ve IDLE"); end
        if (rd_data !== '0) begin errs++; $display("  [ERR] bo tich luy khong ve 0 khi reset"); end
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        report("reset_midway", errs, "");
        run_and_check("after_reset");
    endtask

    task automatic print_mat(input string tag);
        $display("  %s:", tag);
        for (int i = 0; i < N; i++) begin
            string s = "   ";
            for (int j = 0; j < N; j++) s = {s, $sformatf("%7d", Cref[i][j])};
            $display("%s", s);
        end
    endtask

    // ---------------- kich ban ----------------
    initial begin
        seed_v = SEED;
        void'($urandom(seed_v));
        if ($test$plusargs("VCD")) begin
            $dumpfile("wave.vcd");
            $dumpvars(0, tb_matmul_accel);
        end

        rst_n = 1'b0; a_we = 0; b_we = 0; start = 0;
        wr_row = '0; wr_col = '0; wr_data = '0; rd_row = '0; rd_col = '0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        $display("==================================================");
        $display(" Systolic Array MatMul Accelerator - N=%0d, INT%0d -> INT%0d", N, DW, ACC_W);
        $display("==================================================");

        // 1. Ma tran nho de doc (A[i][j] = i+j, B[i][j] = i-j)
        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++) begin
                A[i][j] = clip8(i + j + 1);
                B[i][j] = clip8(i - j);
            end
        run_and_check("directed");
        if (N <= 8) print_mat("C (directed)");

        // 2. Zero
        foreach (A[i,j]) begin A[i][j] = 0; B[i][j] = rand_s8(); end
        run_and_check("zero");

        // 3. Identity: C = B
        foreach (A[i,j]) begin A[i][j] = (i == j) ? 1 : 0; B[i][j] = rand_s8(); end
        run_and_check("identity");

        // 4. Bien: max*max, min*min, min*max
        foreach (A[i,j]) begin A[i][j] = 127;  B[i][j] = 127;  end
        run_and_check("max*max");
        foreach (A[i,j]) begin A[i][j] = -128; B[i][j] = -128; end
        run_and_check("min*min");
        foreach (A[i,j]) begin A[i][j] = -128; B[i][j] = 127;  end
        run_and_check("min*max");

        // 5. Tam giac tren x tam giac duoi
        foreach (A[i,j]) begin A[i][j] = (j >= i) ? rand_s8() : 0;
                               B[i][j] = (j <= i) ? rand_s8() : 0; end
        run_and_check("triangular");

        // 6. Giao thuc: start khi dang busy phai bi bo qua
        foreach (A[i,j]) begin A[i][j] = rand_s8(); B[i][j] = rand_s8(); end
        test_start_while_busy();

        // 7. Giao thuc: reset giua chung, sau do chay lai binh thuong
        foreach (A[i,j]) begin A[i][j] = rand_s8(); B[i][j] = rand_s8(); end
        test_reset_midway();

        // 8. Ngau nhien, chay lien tiep khong reset
        for (int t = 0; t < NUM_RAND; t++) begin
            foreach (A[i,j]) begin A[i][j] = rand_s8(); B[i][j] = rand_s8(); end
            run_and_check($sformatf("random_%0d", t));
        end

        report("done_width", (done_w_max == 1) ? 0 : 1,
               $sformatf("done rong toi da %0d chu ky", done_w_max));

        // ---------------- tong ket ----------------
        $display("==================================================");
        $display(" KET QUA: %0d/%0d test PASS, %0d phan tu sai", n_pass, n_tests, n_errors);
        $display(" Do tre 1 phep nhan %0dx%0d : %0d chu ky (ly thuyet 3N = %0d)",
                 N, N, last_cycles, 3*N);
        $display(" So phep MAC / lan    : %0d", N*N*N);
        $display(" MAC/chu ky (tinh)    : %0.2f  (dinh = N^2 = %0d)",
                 real'(N*N*N) / real'(last_cycles), N*N);
        $display("==================================================");
        if (n_errors == 0) $display("ALL TESTS PASSED");
        else               $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
