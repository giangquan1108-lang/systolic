# ==========================================================================
# Makefile mo phong bo gia toc Systolic Array
#   make            -> chay Verilator voi N=4
#   make N=8        -> chay voi N=8
#   make all_sizes  -> chay N = 1 2 3 4 8 16
#   make icarus N=4 -> chay bang Icarus Verilog (iverilog -g2012)
#   make wave N=4   -> xuat wave.vcd (mo bang GTKWave)
#   make synth N=4  -> tong hop bang Yosys, in thong ke tai nguyen
# ==========================================================================
N        ?= 4
NUM_RAND ?= 50
RTL  = ../rtl/pe.sv ../rtl/skew_buffer.sv ../rtl/systolic_array.sv ../rtl/matmul_accel.sv
TB   = ../tb/tb_matmul_accel.sv
VFLAGS = --binary --timing -Wall -Wno-fatal -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-BLKSEQ \
         --top-module tb_matmul_accel -GN=$(N) -GNUM_RAND=$(NUM_RAND)

VUNIT = --binary --timing -Wall -Wno-fatal -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-BLKSEQ

.PHONY: run all_sizes icarus wave synth clean unit regress

# ---- Unit / tich hop ----
unit:
	verilator $(VUNIT) --top-module tb_pe -Mdir obj_pe ../rtl/pe.sv ../tb/tb_pe.sv > build_pe.log 2>&1
	./obj_pe/Vtb_pe | tee sim_pe.log | tail -3
	verilator $(VUNIT) --top-module tb_skew_buffer -GN=$(N) -Mdir obj_skew_n$(N) ../rtl/skew_buffer.sv ../tb/tb_skew_buffer.sv > build_skew.log 2>&1
	./obj_skew_n$(N)/Vtb_skew_buffer | tee sim_skew_n$(N).log | tail -3
	verilator $(VUNIT) --top-module tb_systolic_array -GN=$(N) -Mdir obj_arr_n$(N) ../rtl/pe.sv ../rtl/systolic_array.sv ../tb/tb_systolic_array.sv > build_arr.log 2>&1
	./obj_arr_n$(N)/Vtb_systolic_array | tee sim_arr_n$(N).log | tail -3

# ---- Hoi quy day du ----
regress:
	@$(MAKE) --no-print-directory unit N=4
	@$(MAKE) --no-print-directory unit N=7
	@$(MAKE) --no-print-directory all_sizes
	@$(MAKE) --no-print-directory icarus N=4 | tail -4
	@$(MAKE) --no-print-directory icarus N=5 | tail -4

run:
	verilator $(VFLAGS) -Mdir obj_n$(N) $(RTL) $(TB) > build_n$(N).log 2>&1
	./obj_n$(N)/Vtb_matmul_accel | tee sim_n$(N).log

all_sizes:
	@for n in 1 2 3 4 8 16; do $(MAKE) --no-print-directory run N=$$n | tail -6; done

icarus:
	iverilog -g2012 -o tb_icarus_n$(N).vvp -P tb_matmul_accel.N=$(N) -P tb_matmul_accel.NUM_RAND=$(NUM_RAND) $(RTL) $(TB)
	vvp -n tb_icarus_n$(N).vvp | tee sim_icarus_n$(N).log

wave:
	iverilog -g2012 -o tb_wave.vvp -P tb_matmul_accel.N=$(N) -P tb_matmul_accel.NUM_RAND=1 $(RTL) $(TB)
	vvp -n tb_wave.vvp +VCD

# Yosys chua doc duoc mang packed nhieu chieu -> chuyen sang Verilog-2005 bang sv2v
synth:
	sv2v --top=matmul_accel $(RTL) > matmul_accel_v2005.v
	yosys -q -p "read_verilog matmul_accel_v2005.v; chparam -set N $(N) matmul_accel; \
	  synth -top matmul_accel -flatten; tee -o synth_n$(N).txt stat"

# Tong hop cho FPGA Xilinx 7-series (uoc luong LUT / FF / DSP48)
synth_fpga:
	sv2v --top=matmul_accel $(RTL) > matmul_accel_v2005.v
	yosys -q -p "read_verilog matmul_accel_v2005.v; chparam -set N $(N) matmul_accel; \
	  synth_xilinx -top matmul_accel -family xc7 -flatten; tee -o synth_fpga_n$(N).txt stat"

clean:
	rm -rf obj_* *.log *.vvp *.vcd synth_*.txt matmul_accel_v2005.v run_n*.txt icarus_n*.txt
