#!/bin/zsh
# ==============================================================================
# ESP-HOME-IHS-KOMBI - Firmware Yükleme Aracı
# ==============================================================================
# Kullanım:
#   ./yukle.sh 1   -> 1. Modül: HT400 Oda Termostatı ESP-01'ini yükler
#   ./yukle.sh 2   -> 2. Modül: ESP-01S Kombi Röle Modülünü yükler
# ==============================================================================

set -e
setopt null_glob

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PORTS=(/dev/cu.usbserial* /dev/cu.wchusbserial*)
PORT="${PORTS[1]}"

if [ -z "$PORT" ]; then
  echo "❌ HATA: USB-TTL adaptörü bulunamadı (/dev/cu.usbserial* yok)."
  echo "Lütfen ESP-01 modülünü GPIO0 -> GND (Boot Modu) bağlı şekilde USB'ye takın."
  exit 1
fi

if [ -f "/tmp/esphome_venv/bin/esptool" ]; then
  ESPTOOL="/tmp/esphome_venv/bin/esptool"
elif [ -f "$HOME/.platformio/penv/bin/esptool.py" ]; then
  ESPTOOL="$HOME/.platformio/penv/bin/python $HOME/.platformio/penv/bin/esptool.py"
else
  ESPTOOL="python3 -m esptool"
fi

case "$1" in
  0|orijinal|fabrika)
    BIN="$SCRIPT_DIR/firmware/0_HT400_orijinal_fabrika_1MB.bin"
    NAME="Modül 0: Orijinal HT400 Fabrika Yazılımı (1MB)"
    FS="1MB"
    ;;
  1|ht400|termostat)
    BIN="$SCRIPT_DIR/firmware/1_ht400_oda_termostati_firmware.bin"
    NAME="Modül 1: HT400 Oda Termostatı (ht400-oda-termostati)"
    FS="1MB"
    ;;
  2|role|kombi)
    BIN="$SCRIPT_DIR/firmware/2_esp01s_kombi_role_firmware.bin"
    NAME="Modül 2: ESP-01S Kombi Röle Modülü (esp01s-kombi-role)"
    FS="1MB"
    ;;
  *)
    echo "Kullanım:"
    echo "  ./yukle.sh 1   -> Modül 1 (HT400 Oda Termostatı) yükle"
    echo "  ./yukle.sh 2   -> Modül 2 (ESP-01S Kombi Rölesi) yükle"
    echo "  ./yukle.sh 0   -> Orijinal HT400 Fabrika Yazılımını geri yükle"
    exit 1
    ;;
esac

echo "=================================================================="
echo "📦 Hedef : $NAME"
echo "🔌 Port  : $PORT"
echo "📄 Dosya : $BIN ($FS)"
echo "=================================================================="

$=ESPTOOL --port "$PORT" --baud 115200 write-flash -fs "$FS" -fm dout 0x0 "$BIN"

echo ""
echo "✅ Yükleme tamamlandı! GPIO0-GND bağlantısını çıkarıp modülü normal çalıştırabilirsiniz."

