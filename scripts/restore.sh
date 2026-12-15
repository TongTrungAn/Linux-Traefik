#!/usr/bin/env bash
# ==============================================================================
# restore.sh — Phục hồi MariaDB & Volume WordPress từ bản backup có kiểm tra SHA256
# Cách dùng: ./scripts/restore.sh /opt/final-project/backups/<TIMESTAMP>
# ==============================================================================
set -Eeuo pipefail

if [[ $# -lt 1 ]]; then
  echo "Cách dùng: $0 <đường_dẫn_thư_mục_backup>" >&2
  exit 1
fi

RESTORE_DIR="$1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
ENV_FILE="${PROJECT_DIR}/.env"

if [[ ! -d "${RESTORE_DIR}" || ! -f "${RESTORE_DIR}/SHA256SUMS" ]]; then
  echo "[ERROR] Thư mục backup không hợp lệ hoặc thiếu SHA256SUMS: ${RESTORE_DIR}" >&2
  exit 1
fi

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "[ERROR] Không tìm thấy ${ENV_FILE}" >&2
  exit 1
fi

set -a
# shellcheck source=/dev/null
source "${ENV_FILE}"
set +a

echo "=== [1/4] Kiểm tra toàn vẹn file bằng SHA256 ==="
(cd "${RESTORE_DIR}" && sha256sum -c SHA256SUMS)

DB_DUMP_FILE="$(find "${RESTORE_DIR}" -maxdepth 1 -name 'mariadb_all_*.sql.gz' | head -n 1)"
WP_ARCHIVE="$(find "${RESTORE_DIR}" -maxdepth 1 -name 'wordpress_data_*.tar.gz' | head -n 1)"

if [[ -z "${DB_DUMP_FILE}" || -z "${WP_ARCHIVE}" ]]; then
  echo "[ERROR] Thiếu file dump DB hoặc archive WordPress trong ${RESTORE_DIR}" >&2
  exit 1
fi

echo ""
echo "CẢNH BÁO: Thao tác này sẽ GHI ĐÈ toàn bộ dữ liệu MariaDB và WordPress hiện tại!"
read -r -p "Bạn có chắc chắn muốn tiếp tục phục hồi từ ${RESTORE_DIR}? [y/N]: " CONFIRM
if [[ ! "${CONFIRM}" =~ ^[Yy]$ ]]; then
  echo "Đã hủy thao tác phục hồi."
  exit 0
fi

echo "=== [2/4] Phục hồi dữ liệu WordPress volume ==="
docker run --rm \
  -v fp_wordpress_data:/target \
  -v "${RESTORE_DIR}:/backup:ro" \
  alpine:3.20 sh -c "rm -rf /target/* && tar -xzf /backup/$(basename "${WP_ARCHIVE}") -C /target"

echo "=== [3/4] Phục hồi cơ sở dữ liệu MariaDB ==="
gunzip -c "${DB_DUMP_FILE}" | docker exec -i -e MYSQL_PWD="${MYSQL_ROOT_PASSWORD}" mariadb mariadb -u root

echo "=== [4/4] Khởi động lại WordPress để nạp cache mới ==="
docker restart wordpress

echo "=== PHỤC HỒI THÀNH CÔNG ==="
