#!/usr/bin/env bash
# ==============================================================================
# backup.sh — Sao lưu tự động MariaDB, WordPress volume & Uptime Kuma data
# Hỗ trợ chạy từ Cron bằng đường dẫn tuyệt đối, có khóa flock và checksum SHA256.
# ==============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
ENV_FILE="${PROJECT_DIR}/.env"

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "[ERROR] Không tìm thấy file ${ENV_FILE}" >&2
  exit 1
fi

# Nạp biến môi trường
set -a
# shellcheck source=/dev/null
source "${ENV_FILE}"
set +a

BACKUP_DIR="${BACKUP_DIR:-${PROJECT_DIR}/backups}"
RETENTION_DAYS="${RETENTION_DAYS:-7}"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
RUN_DIR="${BACKUP_DIR}/${TIMESTAMP}"
LOG_FILE="${BACKUP_DIR}/backup.log"
LOCK_FILE="/tmp/final_project_backup.lock"

mkdir -p "${BACKUP_DIR}"
touch "${LOG_FILE}"

# Dùng flock ngăn 2 tiến trình backup chạy chồng chéo nhau
exec 200>"${LOCK_FILE}"
if ! flock -n 200; then
  echo "[$(date '+%F %T')] [ERROR] Một tiến trình backup khác đang chạy." | tee -a "${LOG_FILE}" >&2
  exit 1
fi

log() {
  echo "[$(date '+%F %T')] [$1] $2" | tee -a "${LOG_FILE}"
}

log "INFO" "Bắt đầu sao lưu hệ thống vào ${RUN_DIR}"
mkdir -p "${RUN_DIR}"

# 1. Sao lưu MariaDB bằng --single-transaction (nhất quán dữ liệu InnoDB không khóa bảng)
# Truyền MYSQL_PWD qua biến môi trường của docker exec để KHÔNG lộ mật khẩu trên `ps aux`
log "INFO" "Đang dump cơ sở dữ liệu MariaDB..."
DB_DUMP_FILE="${RUN_DIR}/mariadb_all_${TIMESTAMP}.sql.gz"
docker exec -i -e MYSQL_PWD="${MYSQL_ROOT_PASSWORD}" mariadb \
  mariadb-dump -u root --single-transaction --routines --triggers --all-databases \
  | gzip -9 > "${DB_DUMP_FILE}"

if [[ ! -s "${DB_DUMP_FILE}" ]]; then
  log "ERROR" "File dump MariaDB rỗng!"
  exit 1
fi

# 2. Sao lưu volume WordPress (fp_wordpress_data)
log "INFO" "Đang nén volume WordPress..."
WP_ARCHIVE="${RUN_DIR}/wordpress_data_${TIMESTAMP}.tar.gz"
docker run --rm \
  -v fp_wordpress_data:/source:ro \
  -v "${RUN_DIR}:/backup" \
  alpine:3.20 tar -czf "/backup/wordpress_data_${TIMESTAMP}.tar.gz" -C /source .

# 3. Sao lưu volume Uptime Kuma (fp_uptime_kuma_data)
log "INFO" "Đang nén volume Uptime Kuma..."
KUMA_ARCHIVE="${RUN_DIR}/uptime_kuma_${TIMESTAMP}.tar.gz"
docker run --rm \
  -v fp_uptime_kuma_data:/source:ro \
  -v "${RUN_DIR}:/backup" \
  alpine:3.20 tar -czf "/backup/uptime_kuma_${TIMESTAMP}.tar.gz" -C /source .

# 4. Tạo file checksum SHA256 để kiểm tra toàn vẹn trước khi restore
(
  cd "${RUN_DIR}"
  sha256sum ./*.gz > "SHA256SUMS"
)
log "INFO" "Đã tạo checksum SHA256SUMS."

# 5. Xoay vòng (xóa các thư mục backup cũ hơn RETENTION_DAYS ngày)
log "INFO" "Kiểm tra và xóa bản backup cũ hơn ${RETENTION_DAYS} ngày..."
find "${BACKUP_DIR}" -mindepth 1 -maxdepth 1 -type d -mtime "+${RETENTION_DAYS}" -exec rm -rf {} +

log "SUCCESS" "Hoàn tất sao lưu tại ${RUN_DIR}"
