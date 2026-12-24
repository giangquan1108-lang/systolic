#!/usr/bin/env bash
# ============================================================================
# save_results.sh - Luu lai ket qua dang co trong sim/ sau khi chay tay
# ----------------------------------------------------------------------------
# Dung SAU khi chay cac lenh o Buoc 4 va TRUOC khi chay "make clean" hay
# run_evidence.sh (hai lenh do xoa log cu trong sim/).
#   Cach dung (tu thu muc goc du an):  bash scripts/save_results.sh
# Ket qua: evidence/<ten-may>_<ngay-gio>_chay-tay/
#   info.txt   : may, nguoi chay, thoi gian, phien ban cong cu, ma bam code
#   logs/      : moi file log/ket qua dang co trong sim/
#   SHA256SUMS : ma bam cua tung file trong thu muc nay
# ============================================================================
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/evidence/$(hostname)_$(date +%Y%m%d_%H%M%S)_chay-tay"
mkdir -p "$OUT/logs"

{
echo "Thoi gian luu      : $(date '+%Y-%m-%d %H:%M:%S %z')"
echo "Ten may (hostname) : $(hostname)"
echo "Nguoi chay         : $(whoami)"
echo "He dieu hanh       : $(uname -srmo)"
echo "Verilator          : $(verilator --version 2>&1 | head -1)"
echo "Icarus Verilog     : $(iverilog -V 2>&1 | head -1)"
echo "Yosys              : $(yosys -V 2>&1 | head -1)"
echo
echo "Ma bam SHA-256 cua ma nguon tai thoi diem luu:"
(cd "$ROOT" && sha256sum rtl/*.sv tb/*.sv)
} > "$OUT/info.txt"

n=0
for f in "$ROOT"/sim/*.log "$ROOT"/sim/*.txt "$ROOT"/sim/*.vcd; do
  [ -f "$f" ] || continue
  cp -p "$f" "$OUT/logs/" && n=$((n+1))
done

(cd "$OUT" && find . -type f ! -name SHA256SUMS | sort | xargs sha256sum > SHA256SUMS)

if [ "$n" -eq 0 ]; then
  echo "Canh bao: trong sim/ chua co file ket qua nao (da chay lenh o Buoc 4 chua?)"
fi
echo "Da luu $n file ket qua vao: $OUT"
echo "Nho chep anh chup man hinh vao: $OUT/anh_chup/"
