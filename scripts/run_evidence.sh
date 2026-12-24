#!/usr/bin/env bash
# ============================================================================
# run_evidence.sh - Chay lai toan bo kiem thu tren may cua ban va luu bang chung
# ----------------------------------------------------------------------------
# Cach dung (tu thu muc goc du an):   bash scripts/run_evidence.sh
# Ket qua: thu muc evidence/<ten-may>_<ngay-gio>/ gom
#   - run.log      : thong tin may, phien ban cong cu, ma bam ma nguon,
#                    toan bo output hoi quy, dot bien, tong hop
#   - wave.vcd     : dang song N=4 (mo bang GTKWave)
#   - synth_fpga_n4.txt : bao cao Yosys
#   - logs/       : log chi tiet tung lan chay (tung N, unit test, Icarus...)
#   - SHA256SUMS  : ma bam tung file, kiem tra bang "sha256sum -c SHA256SUMS"
# Moi lan chay tao mot thu muc MOI, khong ghi de lan truoc.
# ============================================================================
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
STAMP=$(date +%Y%m%d_%H%M%S)
OUT="$ROOT/evidence/$(hostname)_$STAMP"
mkdir -p "$OUT"
LOG="$OUT/run.log"

{
echo "=================================================================="
echo " BANG CHUNG CHAY KIEM THU - Bo gia toc Systolic Array"
echo "=================================================================="
echo " Thoi gian bat dau : $(date '+%Y-%m-%d %H:%M:%S %z')"
echo " Ten may (hostname): $(hostname)"
echo " Nguoi chay        : $(whoami)"
echo " He dieu hanh      : $(uname -srmo)"
grep -m1 PRETTY_NAME /etc/os-release 2>/dev/null | sed 's/^/ Ban phan phoi     : /'
echo "------------------------------------------------------------------"
echo " Phien ban cong cu:"
echo "   $(verilator --version 2>&1 | head -1)"
echo "   $(iverilog -V 2>&1 | head -1)"
echo "   $(yosys -V 2>&1 | head -1)"
echo "   sv2v $(sv2v --version 2>&1 | head -1)"
echo "------------------------------------------------------------------"
echo " Ma bam SHA-256 cua ma nguon da chay (gan ket qua voi dung phien ban code):"
(cd "$ROOT" && sha256sum rtl/*.sv tb/*.sv | sed 's/^/   /')
echo "=================================================================="
echo
cd "$ROOT/sim"
make clean >/dev/null 2>&1

echo ">>> make regress  (unit N=4,7 + he thong N=1,2,3,4,8,16 + Icarus N=4,5)"
make --no-print-directory regress
echo
echo ">>> Tong ket tung N (Verilator)"
for n in 1 2 3 4 8 16; do
  printf '   N=%-3s ' "$n"; grep -h "KET QUA" sim_n$n.log
done
echo
echo ">>> Kiem thu dot bien"
bash "$ROOT/scripts/mutation_test.sh"
echo
echo ">>> Tong hop Yosys cho FPGA (N=4)"
if command -v sv2v >/dev/null && command -v yosys >/dev/null; then
  make --no-print-directory -s synth_fpga N=4 && cat synth_fpga_n4.txt && cp synth_fpga_n4.txt "$OUT/"
else
  echo "   (bo qua: chua cai sv2v hoac yosys)"
fi
echo
echo ">>> Xuat dang song N=4"
make --no-print-directory -s wave N=4 >/dev/null 2>&1 && cp wave.vcd "$OUT/" && echo "   da luu wave.vcd"
echo
echo " Thoi gian ket thuc: $(date '+%Y-%m-%d %H:%M:%S %z')"
} 2>&1 | tee "$LOG"

# Chep moi log chi tiet (tung N, unit test, Icarus, build) vao bang chung,
# vi lan "make clean" sau se xoa chung khoi sim/
mkdir -p "$OUT/logs"
for f in "$ROOT"/sim/*.log "$ROOT"/sim/*.txt; do
  [ -f "$f" ] && cp -p "$f" "$OUT/logs/"
done

# Danh sach ma bam: sua bat ky file nao sau nay deu bi phat hien
(cd "$OUT" && find . -type f ! -name SHA256SUMS | sort | xargs sha256sum > SHA256SUMS)

echo
echo "Da luu bang chung vao: $OUT"
echo "Kiem tra lai sau nay bang:  cd \"$OUT\" && sha256sum -c SHA256SUMS"
