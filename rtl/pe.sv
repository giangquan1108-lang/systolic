// ============================================================================
// pe.sv - Processing Element (PE) cho mang systolic kieu Output-Stationary
// ----------------------------------------------------------------------------
// Moi PE thuc hien 1 phep MAC moi chu ky:  acc <= acc + a_in * b_in
//   - a chay tu TRAI sang PHAI (theo hang)
//   - b chay tu TREN xuong DUOI (theo cot)
//   - Ket qua C[i][j] nam yen trong thanh ghi acc cua PE(i,j)
// Du lieu vao: so nguyen co dau DW bit (mac dinh INT8)
// Bo tich luy : so nguyen co dau ACC_W bit (mac dinh INT32)
// ============================================================================
`timescale 1ns/1ps

module pe #(
    parameter int DW    = 8,    // do rong du lieu vao
    parameter int ACC_W = 32    // do rong bo tich luy
) (
    input  logic                    clk,
    input  logic                    rst_n,   // reset bat dong bo, muc thap
    input  logic                    clear,   // xoa bo tich luy (dong bo)

    // Luong A (ngang)
    input  logic signed [DW-1:0]    a_in,
    input  logic                    a_vin,
    output logic signed [DW-1:0]    a_out,
    output logic                    a_vout,

    // Luong B (doc)
    input  logic signed [DW-1:0]    b_in,
    input  logic                    b_vin,
    output logic signed [DW-1:0]    b_out,
    output logic                    b_vout,

    // Ket qua
    output logic signed [ACC_W-1:0] acc
);

    // Tich 2*DW bit, mo rong dau len ACC_W bit truoc khi cong
    logic signed [2*DW-1:0]  prod;
    logic signed [ACC_W-1:0] prod_ext;

    assign prod     = a_in * b_in;
    assign prod_ext = ACC_W'(prod);   // sign-extend

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a_out  <= '0;
            a_vout <= 1'b0;
            b_out  <= '0;
            b_vout <= 1'b0;
            acc    <= '0;
        end else begin
            // Chuyen du lieu sang PE ben canh (1 chu ky tre)
            a_out  <= a_in;
            a_vout <= a_vin;
            b_out  <= b_in;
            b_vout <= b_vin;

            // MAC
            if (clear)
                acc <= '0;
            else if (a_vin && b_vin)
                acc <= acc + prod_ext;
        end
    end

endmodule
