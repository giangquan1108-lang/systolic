// ============================================================================
// matmul_accel.sv - Top-level bo gia toc nhan ma tran  C = A x B  (N x N)
// ----------------------------------------------------------------------------
// Thanh phan:
//   - Bo nho dem A, B (N*N phan tu DW bit), ghi tu host qua cong wr_*
//   - FSM dieu khien: IDLE -> CLEAR -> FEED -> DRAIN -> DONE
//   - 2 skew_buffer (cho A va B)
//   - systolic_array N x N
//   - Cong doc ket qua rd_row/rd_col -> rd_data
//   - Bo dem hieu nang: so chu ky tu start den done
//
// Lich trinh (chu ky tinh tu dau trang thai FEED, k = 0..N-1):
//   Chu ky k : dua cot k cua A (A[*][k]) va hang k cua B (B[k][*]) vao skew
//   A[i][k], B[k][j] gap nhau tai PE(i,j) o chu ky k + i + j
//   Phep MAC cuoi tai PE(N-1,N-1): chu ky 3N-3  => DRAIN dai 2N-2 chu ky
// Tong do tre 1 phep nhan: 1 (CLEAR) + N (FEED) + (2N-2) (DRAIN) + 1 (DONE)
//                        = 3N chu ky
// ============================================================================
`timescale 1ns/1ps

module matmul_accel #(
    parameter int N     = 4,
    parameter int DW    = 8,
    parameter int ACC_W = 32,
    // do rong chi so hang/cot
    parameter int IW    = (N > 1) ? $clog2(N) : 1
) (
    input  logic              clk,
    input  logic              rst_n,

    // ---- Cong ghi ma tran tu host ----
    input  logic              a_we,       // ghi A[wr_row][wr_col]
    input  logic              b_we,       // ghi B[wr_row][wr_col]
    input  logic [IW-1:0]     wr_row,
    input  logic [IW-1:0]     wr_col,
    input  logic [DW-1:0]     wr_data,

    // ---- Dieu khien ----
    input  logic              start,      // xung 1 chu ky
    output logic              busy,
    output logic              done,       // xung 1 chu ky khi ket qua san sang

    // ---- Cong doc ket qua ----
    input  logic [IW-1:0]     rd_row,
    input  logic [IW-1:0]     rd_col,
    output logic [ACC_W-1:0]  rd_data,

    // ---- Hieu nang ----
    output logic [31:0]       perf_cycles // so chu ky cua lan tinh gan nhat
);

    // ------------------------------------------------------------------
    // Bo nho dem dau vao
    // ------------------------------------------------------------------
    logic [DW-1:0] a_mem [N][N];
    logic [DW-1:0] b_mem [N][N];

    always_ff @(posedge clk) begin
        if (a_we) a_mem[wr_row][wr_col] <= wr_data;
        if (b_we) b_mem[wr_row][wr_col] <= wr_data;
    end

    // ------------------------------------------------------------------
    // FSM
    // ------------------------------------------------------------------
    typedef enum logic [2:0] {
        S_IDLE  = 3'd0,
        S_CLEAR = 3'd1,
        S_FEED  = 3'd2,
        S_DRAIN = 3'd3,
        S_DONE  = 3'd4
    } state_t;

    localparam int DRAIN_CYC = 2*N - 2;
    localparam int CW        = $clog2(2*N + 1);

    state_t        state, state_n;
    logic [CW-1:0] cnt;          // dem k trong FEED / dem chu ky trong DRAIN
    logic [31:0]   cyc_cnt;

    always_comb begin
        state_n = state;
        case (state)
            S_IDLE : if (start) state_n = S_CLEAR;
            S_CLEAR:            state_n = S_FEED;
            S_FEED : if (cnt == CW'(N-1))
                         state_n = (DRAIN_CYC > 0) ? S_DRAIN : S_DONE;
            S_DRAIN: if (cnt == CW'(DRAIN_CYC-1)) state_n = S_DONE;
            S_DONE :            state_n = S_IDLE;
            default:            state_n = S_IDLE;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= S_IDLE;
            cnt         <= '0;
            cyc_cnt     <= '0;
            perf_cycles <= '0;
        end else begin
            state <= state_n;

            // bo dem trong trang thai: reset khi doi trang thai
            if (state_n != state) cnt <= '0;
            else                  cnt <= cnt + 1'b1;

            // bo dem hieu nang
            if (state == S_IDLE && start) cyc_cnt <= 32'd1;
            else if (state != S_IDLE)     cyc_cnt <= cyc_cnt + 32'd1;
            if (state == S_DONE)          perf_cycles <= cyc_cnt;
        end
    end

    assign busy = (state != S_IDLE);
    assign done = (state == S_DONE);

    wire clear_acc = (state == S_CLEAR);
    wire feeding   = (state == S_FEED);

    // ------------------------------------------------------------------
    // Lay cot k cua A va hang k cua B
    // ------------------------------------------------------------------
    logic [N-1:0][DW-1:0] a_col_k, b_row_k;
    wire  [IW-1:0]        k_idx = IW'(cnt);

    genvar gn;
    generate
        for (gn = 0; gn < N; gn++) begin : g_fetch
            assign a_col_k[gn] = feeding ? a_mem[gn][k_idx] : '0;   // A[n][k]
            assign b_row_k[gn] = feeding ? b_mem[k_idx][gn] : '0;   // B[k][n]
        end
    endgenerate

    // ------------------------------------------------------------------
    // Skew buffers
    // ------------------------------------------------------------------
    logic [N-1:0][DW-1:0] a_skew, b_skew;
    logic [N-1:0]         a_skew_v, b_skew_v;

    skew_buffer #(.N(N), .DW(DW)) u_skew_a (
        .clk(clk), .rst_n(rst_n),
        .in_data(a_col_k), .in_valid(feeding),
        .out_data(a_skew), .out_valid(a_skew_v)
    );

    skew_buffer #(.N(N), .DW(DW)) u_skew_b (
        .clk(clk), .rst_n(rst_n),
        .in_data(b_row_k), .in_valid(feeding),
        .out_data(b_skew), .out_valid(b_skew_v)
    );

    // ------------------------------------------------------------------
    // Mang systolic
    // ------------------------------------------------------------------
    logic [N-1:0][N-1:0][ACC_W-1:0] c_all;

    systolic_array #(.N(N), .DW(DW), .ACC_W(ACC_W)) u_array (
        .clk(clk), .rst_n(rst_n), .clear(clear_acc),
        .a_row(a_skew), .a_row_v(a_skew_v),
        .b_col(b_skew), .b_col_v(b_skew_v),
        .c_out(c_all)
    );

    // Bo chon ket qua (N*N -> 1): trai phang ket qua thanh mang 1 chieu
    // roi chon theo dia chi rd_row*N + rd_col
    logic [ACC_W-1:0] c_flat [N*N];
    genvar gr, gc;
    generate
        for (gr = 0; gr < N; gr++) begin : g_rd_r
            for (gc = 0; gc < N; gc++) begin : g_rd_c
                assign c_flat[gr*N + gc] = c_all[gr][gc];
            end
        end
    endgenerate

    localparam int RAW = (N > 1) ? $clog2(N*N) : 1;   // do rong dia chi doc
    wire [RAW-1:0] rd_addr = RAW'(rd_row) * RAW'(N) + RAW'(rd_col);
    assign rd_data = c_flat[rd_addr];

endmodule
