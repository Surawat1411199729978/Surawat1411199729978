#!/bin/bash
# netcheck.sh — วัดเน็ตบ้านบน macOS (วัดอย่างเดียว ไม่แก้อะไร ไม่ใช้ sudo)
# วิธีใช้:  bash netcheck.sh            -> วัดผ่าน Wi-Fi (ค่าเริ่มต้น)
#          bash netcheck.sh en7        -> วัดผ่านพอร์ตที่ระบุ (เช่น LAN) โดยไม่ต้องปิด Wi-Fi
# ผลจะถูกบันทึกเป็นไฟล์ netcheck-<วันเวลา>.txt ในโฟลเดอร์ปัจจุบัน

IF="${1:-$(networksetup -listallhardwareports | awk '/Wi-Fi/{getline; print $2}')}"
OUT="netcheck-$(date +%Y%m%d-%H%M%S)-$IF.txt"
exec > >(tee "$OUT") 2>&1

echo "=== วันเวลา: $(date)   อินเทอร์เฟซ: $IF ==="

echo; echo "=== 1) Wi-Fi: ช่อง ความกว้าง สัญญาณ และช่องของบ้านข้างๆ ==="
system_profiler SPAirPortDataType 2>/dev/null \
  | sed -n '/Current Network Information/,$p' \
  | grep -E 'Current Network|Other Local|PHY Mode|Channel|Signal / Noise|Transmit Rate|^ {10,12}[^ ].*:$' \
  | sed 's/^ *//'
echo "--- นับจำนวนเครือข่ายรอบบ้านต่อช่อง ---"
system_profiler SPAirPortDataType 2>/dev/null \
  | sed -n '/Other Local Wi-Fi Networks/,$p' \
  | awk '/Channel:/{print $2}' | sort -n | uniq -c | sort -rn

echo; echo "=== 2) AirDrop/AWDL (ตัวการกระตุก Wi-Fi บน Mac) ==="
ifconfig awdl0 2>/dev/null | grep -E 'status|flags' || echo "ไม่พบ awdl0"

GW=$(route -n get default 2>/dev/null | awk '/gateway/{print $2}')
echo; echo "=== 3) ความหน่วง: เราเตอร์ ($GW) เทียบกับเน็ตนอกบ้าน (1.1.1.1) — 30 ครั้ง ==="
echo "--- ไปเราเตอร์ ---"
ping -b "$IF" -c 30 -i 0.5 "$GW" | tail -2
echo "--- ไปนอกบ้าน ---"
ping -b "$IF" -c 30 -i 0.5 1.1.1.1 | tail -2

echo; echo "=== 4) ความเร็ว DNS (ms) — ครั้งแรก(ไม่มีแคช) / ครั้งที่สอง(มีแคช) ==="
DNS_ROUTER=$(scutil --dns | awk '/nameserver\[0\]/{print $3; exit}')
for S in "$DNS_ROUTER" 1.1.1.1 8.8.8.8; do
  for D in "chk$RANDOM.example.com" www.google.com www.pantip.com www.shopee.co.th; do
    T1=$(dig @"$S" "$D" +tries=1 +time=3 | awk '/Query time/{print $4}')
    T2=$(dig @"$S" "$D" +tries=1 +time=3 | awk '/Query time/{print $4}')
    printf "%-16s %-26s %6s / %s\n" "$S" "$D" "${T1:-timeout}" "${T2:-timeout}"
  done
done

echo; echo "=== 5) ความเร็ว + ความหน่วงตอนโหลดหนัก (ดาวน์โหลด แล้วค่อยอัปโหลด แยกกัน) ==="
networkQuality -I "$IF" -s -v

echo; echo "บันทึกผลไว้ที่: $(pwd)/$OUT"
