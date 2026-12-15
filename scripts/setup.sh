#!/usr/bin/env bash
# ==============================================================================
# setup.sh — Chuẩn bị máy chủ Ubuntu Server 26.04 LTS cho Đồ án INS3169
# Chạy bằng quyền sudo: sudo ./scripts/setup.sh
# ==============================================================================
set -Eeuo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "[ERROR] Vui lòng chạy script này với sudo: sudo $0" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"

echo "=== [1/5] Cập nhật hệ thống & cài đặt công cụ cần thiết ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y ca-certificates curl gnupg apache2-utils jq openssl unattended-upgrades util-linux

echo "=== [2/5] Bật tự động vá lỗi bảo mật (unattended-upgrades) ==="
dpkg-reconfigure -f noninteractive unattended-upgrades || true

echo "=== [3/5] Cài đặt Docker Engine & Docker Compose Plugin chính thức ==="
if ! command -v docker &>/dev/null; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  . /etc/os-release
  CODENAME="${VERSION_CODENAME:-noble}"
  if ! curl -fsSI "https://download.docker.com/linux/ubuntu/dists/${CODENAME}/Release" >/dev/null 2>&1; then
    echo "[WARN] Docker repo chưa có nhánh '${CODENAME}', chuyển sang dùng nhánh LTS 'noble'..."
    CODENAME="noble"
  fi
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list
  if apt-get update -y && apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin; then
    systemctl enable --now docker
  else
    echo "[WARN] Cài đặt từ Docker repo không thành công, chuyển sang gói Ubuntu docker.io + docker-compose-v2..."
    rm -f /etc/apt/sources.list.d/docker.list
    apt-get update -y
    apt-get install -y docker.io docker-compose-v2
    systemctl enable --now docker
  fi
else
  echo "[INFO] Docker đã được cài đặt: $(docker --version)"
fi

echo "=== [4/5] Cấu hình tường lửa UFW (Mở OpenSSH TRƯỚC khi bật UFW) ==="
# QUAN TRỌNG: Phải allow OpenSSH trước khi enable để tránh tự khóa kết nối SSH
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable
ufw status verbose

echo "=== [5/5] Chuẩn bị file acme.json (quyền 600) & thư mục backup ==="
touch "${PROJECT_DIR}/traefik/acme.json"
chmod 600 "${PROJECT_DIR}/traefik/acme.json"
mkdir -p "${PROJECT_DIR}/backups"
chmod 750 "${PROJECT_DIR}/backups"

echo "=== HOÀN TẤT SETUP HOST ==="
echo "Lưu ý bảo mật: Nếu thêm user vào nhóm 'docker', user đó sẽ có quyền tương đương root."
