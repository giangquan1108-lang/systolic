# Bộ gia tốc nhân ma trận dựa trên Systolic Array (SystemVerilog)

Bài tập lớn môn Kiến trúc máy tính. Thiết kế một bộ gia tốc tính `C = A × B` (ma trận N×N, INT8 → INT32) theo kiến trúc mảng systolic kiểu Output-Stationary.

## Cấu trúc thư mục

```
rtl/      pe.sv, skew_buffer.sv, systolic_array.sv, matmul_accel.sv (top)
tb/       tb_pe.sv, tb_skew_buffer.sv, tb_systolic_array.sv, tb_matmul_accel.sv
sim/      Makefile – mọi lệnh mô phỏng, hồi quy, tổng hợp chạy ở đây
scripts/  run_evidence.sh (chạy lại toàn bộ, lưu log bằng chứng), mutation_test.sh (kiểm thử đột biến), plot_wave.py (vẽ giản đồ sóng từ VCD)
docs/report/  báo cáo LaTeX (main.tex, chapters/, code/, figures/)
docs/screenshots_src/  cấu hình GTKWave để mở dạng sóng giống ảnh trong báo cáo
```

## Yêu cầu công cụ

- Verilator ≥ 5.0 (trình mô phỏng chính), Icarus Verilog ≥ 12 (kiểm tra chéo)
- Yosys + sv2v (chỉ cần nếu muốn tổng hợp)
- Python 3 + matplotlib (vẽ giản đồ sóng)
- XeLaTeX (biên dịch báo cáo; trên Overleaf chọn Compiler = XeLaTeX)

## Chạy nhanh (trong thư mục `sim/`)

| Lệnh | Việc làm |
|---|---|
| `make N=8` | Mô phỏng hệ thống bằng Verilator với N = 8 |
| `make unit N=4` | Unit test PE, skew buffer, tích hợp mảng |
| `make regress` | Hồi quy đầy đủ: unit (N=4,7) + hệ thống (N=1,2,3,4,8,16) + Icarus (N=4,5) |
| `make icarus N=5` | Mô phỏng bằng Icarus Verilog |
| `make wave N=4` | Xuất `wave.vcd` (mở bằng GTKWave) |
| `make synth_fpga N=8` | Tổng hợp cho Xilinx 7-series, in LUT/FF/DSP |
| `bash ../scripts/mutation_test.sh` | Đánh giá độ nhạy testbench bằng đột biến |
| `bash ../scripts/run_evidence.sh` | Chạy lại toàn bộ và lưu log bằng chứng vào `evidence/` |

Trên ModelSim/QuestaSim:

```
vlog -sv ../rtl/*.sv ../tb/tb_matmul_accel.sv
vsim -c -GN=4 tb_matmul_accel -do "run -all; quit"
```

## Kết quả chính

- Tất cả kịch bản kiểm thử đều PASS trên Verilator và Icarus (61 kịch bản cho mỗi N).
- Độ trễ một phép nhân đúng bằng **3N chu kỳ** (CLEAR 1 + FEED N + DRAIN 2N−2 + DONE 1).
- Tài nguyên tăng theo N²; mỗi PE dùng đúng 1 DSP48E1.

## Biên dịch báo cáo

```
cd docs/report
xelatex main.tex && xelatex main.tex
```

Thông tin nhóm (tên giảng viên, mã lớp, họ tên, MSSV) cần điền vào `chapters/titlepage.tex` và `chapters/appendix.tex`.
