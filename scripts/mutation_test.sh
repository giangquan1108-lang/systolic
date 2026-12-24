#!/usr/bin/env bash
# ============================================================================
# mutation_test.sh - Danh gia do nhay cua testbench bang cach "cay loi"
# ----------------------------------------------------------------------------
# Moi dot bien sua 1 dong RTL thanh sai co chu dich. Testbench tot phai bao FAIL.
# Chay: bash scripts/mutation_test.sh   (tu thu muc goc du an)
# Dung Icarus Verilog cho nhanh.
# ============================================================================
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
N=4

run_top() {   # $1 = thu muc rtl
    iverilog -g2012 -o "$WORK/top.vvp" -P tb_matmul_accel.N=$N -P tb_matmul_accel.NUM_RAND=5 \
        "$1"/pe.sv "$1"/skew_buffer.sv "$1"/systolic_array.sv "$1"/matmul_accel.sv \
        "$ROOT"/tb/tb_matmul_accel.sv >/dev/null 2>&1 || { echo "COMPILE_ERR"; return; }
    if vvp -n "$WORK/top.vvp" 2>&1 | grep -q "ALL TESTS PASSED"; then echo "PASS"; else echo "FAIL"; fi
}
run_pe() {
    iverilog -g2012 -o "$WORK/pe.vvp" "$1"/pe.sv "$ROOT"/tb/tb_pe.sv >/dev/null 2>&1 || { echo "COMPILE_ERR"; return; }
    if vvp -n "$WORK/pe.vvp" 2>&1 | grep -q "ALL TESTS PASSED"; then echo "PASS"; else echo "FAIL"; fi
}

# id | file | sed-expression | mo ta
MUTANTS=(
"M0|pe.sv|s/XXXX/XXXX/|Ban goc (khong dot bien)"
"M1|matmul_accel.sv|s/DRAIN_CYC = 2\*N - 2/DRAIN_CYC = 2*N - 3/|DRAIN ket thuc som 1 chu ky"
"M2|pe.sv|s/assign prod     = a_in \* b_in;/assign prod = \$unsigned(a_in) * \$unsigned(b_in);/|Nhan khong dau thay vi co dau"
"M3|skew_buffer.sv|s/assign out_data\[l\]  = d\[l-1\];/assign out_data[l]  = d[0];/|Skew sai: moi lane chi tre 1 chu ky"
"M4|pe.sv|s/if (clear)/if (1'b0)/|Bo tin hieu clear bo tich luy"
"M5|matmul_accel.sv|s/b_mem\[k_idx\]\[gn\]/b_mem[gn][k_idx]/|Doc nham B chuyen vi (tinh A x B^T)"
"M6|pe.sv|s/else if (a_vin \&\& b_vin)/else/|Bo dieu kien valid khi MAC"
)

printf "%-4s %-36s %-10s %-10s\n" "ID" "Mo ta" "tb_top" "tb_pe"
for m in "${MUTANTS[@]}"; do
    IFS='|' read -r id file expr desc <<< "$m"
    rm -rf "$WORK/rtl"; cp -r "$ROOT/rtl" "$WORK/rtl"
    sed -i "$expr" "$WORK/rtl/$file"
    if [ "$id" != "M0" ] && cmp -s "$ROOT/rtl/$file" "$WORK/rtl/$file"; then
        printf "%-4s %-36s %s\n" "$id" "$desc" "(sed khong ap dung duoc!)"; continue
    fi
    printf "%-4s %-36s %-10s %-10s\n" "$id" "$desc" "$(run_top "$WORK/rtl")" "$(run_pe "$WORK/rtl")"
done
rm -rf "$WORK"
