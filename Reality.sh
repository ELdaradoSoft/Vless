#!/bin/bash
set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

clear
echo -e "${GREEN}=== XRAY VLESS REALITY ULTIMATE (STABLE) ===${NC}"

# Проверка root
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}Запустите от root${NC}"
  exit 1
fi

# Проверка Debian/Ubuntu
if [ ! -f /etc/debian_version ]; then
  echo -e "${RED}Поддерживается только Debian/Ubuntu${NC}"
  exit 1
fi

echo -e "${YELLOW}Обновление системы...${NC}"
apt update -y
apt install -y curl openssl qrencode iproute2 cron bc

# Установка Xray
if ! command -v xray &>/dev/null; then
  echo -e "${YELLOW}Установка Xray...${NC}"
  bash <(curl -Ls https://raw.githubusercontent.com/XTLS/Xray-install/main/install-release.sh) install
fi

# Включение BBR
if ! sysctl net.ipv4.tcp_congestion_control | grep -q bbr; then
  echo -e "${YELLOW}Включаем BBR...${NC}"
  cat >> /etc/sysctl.conf <<EOF
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
EOF
  sysctl -p
fi

echo -e "${GREEN}TCP Control: $(sysctl net.ipv4.tcp_congestion_control | awk '{print $3}')${NC}"

# Генерация данных
UUID=$(cat /proc/sys/kernel/random/uuid)
KEYS=$(xray x25519)

PRIVATE_KEY=$(echo "$KEYS" | grep "Private key" | awk '{print $3}')
PUBLIC_KEY=$(echo "$KEYS" | grep "Public key" | awk '{print $3}')

SHORT_ID=$(openssl rand -hex 8)

# SNI (стабильный вариант)
SNI="www.cloudflare.com"

SERVER_IP=$(curl -4 -s ifconfig.me)

mkdir -p /usr/local/etc/xray

cat > /usr/local/etc/xray/config.json <<EOF
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "port": 443,
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "$UUID",
            "flow": "xtls-rprx-vision"
          }
        ],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "show": false,
          "dest": "$SNI:443",
          "xver": 0,
          "serverNames": [
            "$SNI"
          ],
          "privateKey": "$PRIVATE_KEY",
          "shortIds": [
            "$SHORT_ID"
          ]
        }
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom"
    }
  ]
}
EOF

echo -e "${YELLOW}Проверка конфига...${NC}"
xray validate -config /usr/local/etc/xray/config.json

systemctl daemon-reload
systemctl enable xray
systemctl restart xray

sleep 2

if systemctl is-active --quiet xray; then
  echo -e "${GREEN}Xray успешно запущен${NC}"
else
  echo -e "${RED}Ошибка запуска. Проверка логов:${NC}"
  journalctl -u xray -n 20
  exit 1
fi

LINK="vless://${UUID}@${SERVER_IP}:443?encryption=none&security=reality&sni=${SNI}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SHORT_ID}&type=tcp&flow=xtls-rprx-vision#XRAY-REALITY"

echo ""
echo -e "${GREEN}=========== ГОТОВО ===========${NC}"
echo ""
echo -e "${YELLOW}UUID:${NC} $UUID"
echo -e "${YELLOW}PublicKey:${NC} $PUBLIC_KEY"
echo -e "${YELLOW}ShortID:${NC} $SHORT_ID"
echo -e "${YELLOW}SNI:${NC} $SNI"
echo ""
echo -e "${GREEN}VLESS LINK:${NC}"
echo "$LINK"
echo ""
echo -e "${GREEN}QR:${NC}"
qrencode -t ansiutf8 "$LINK"
echo ""
echo -e "${GREEN}================================${NC}"
