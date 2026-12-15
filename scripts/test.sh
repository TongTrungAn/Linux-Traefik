#!/usr/bin/env bash
# ==============================================================================
# test.sh — Chạy tự động các Test Case kiểm chứng hệ thống và lưu log vào evidence/logs/
# Cách dùng: ./scripts/test.sh
# ==============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
ENV_FILE="${PROJECT_DIR}/.env"

if [[ -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "${ENV_FILE}"
  set +a
fi

DOMAIN="${DOMAIN:-lab.test}"
ROOT_CA="${PROJECT_DIR}/traefik/certs/rootCA.pem"
CURL_CA_OPT=()
if [[ -f "${ROOT_CA}" ]]; then
  CURL_CA_OPT=(--cacert "${ROOT_CA}")
fi

LOG_DIR="${PROJECT_DIR}/evidence/logs"
mkdir -p "${LOG_DIR}"
LOG_FILE="${LOG_DIR}/test_run_$(date +%Y%m%d_%H%M%S).log"

PASS_COUNT=0
FAIL_COUNT=0

record() {
  local status="$1"
  local tc_id="$2"
  local desc="$3"
  local msg="[${status}] ${tc_id}: ${desc}"
  echo "${msg}" | tee -a "${LOG_FILE}"
  if [[ "${status}" == "PASS" ]]; then
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi
}

echo "=== BẮT ĐẦU KIỂM THỬ HỆ THỐNG (${DOMAIN}) ===" | tee -a "${LOG_FILE}"

# TC-01: Tất cả container running / healthy
if docker compose -f "${PROJECT_DIR}/docker-compose.yml" ps --status running | grep -q "traefik" \
  && [[ "$(docker inspect -f '{{.State.Health.Status}}' mariadb 2>/dev/null)" == "healthy" ]]; then
  record "PASS" "TC-01" "Các container chính đang chạy và MariaDB healthy"
else
  record "FAIL" "TC-01" "Có container chưa chạy hoặc MariaDB chưa healthy"
fi

# TC-02 & TC-03: Truy cập HTTPS không dùng -k cho web & whoami
if curl -fsS "${CURL_CA_OPT[@]}" "https://whoami.${DOMAIN}/" >/dev/null 2>&1; then
  record "PASS" "TC-02/03" "Truy cập HTTPS hợp lệ không cần -k tới whoami.${DOMAIN}"
else
  record "FAIL" "TC-02/03" "Lỗi truy cập HTTPS hoặc chứng chỉ không hợp lệ"
fi

# TC-04: Redirect HTTP -> HTTPS (301/308)
REDIR_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://whoami.${DOMAIN}/" || echo "000")
if [[ "${REDIR_CODE}" == "301" || "${REDIR_CODE}" == "308" ]]; then
  record "PASS" "TC-04" "HTTP tự động chuyển hướng sang HTTPS (HTTP ${REDIR_CODE})"
else
  record "FAIL" "TC-04" "HTTP không redirect sang HTTPS (nhận HTTP ${REDIR_CODE})"
fi

# TC-05: Dashboard và Adminer trả 401 khi không đăng nhập
DASH_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${CURL_CA_OPT[@]}" "https://traefik.${DOMAIN}/dashboard/" || echo "000")
DB_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${CURL_CA_OPT[@]}" "https://db.${DOMAIN}/" || echo "000")
if [[ "${DASH_CODE}" == "401" && "${DB_CODE}" == "401" ]]; then
  record "PASS" "TC-05" "Dashboard và Adminer đều chặn 401 khi chưa xác thực"
else
  record "FAIL" "TC-05" "Chưa chặn đúng (Dashboard=${DASH_CODE}, Adminer=${DB_CODE})"
fi

# TC-06: Cổng 8080 không truy cập được
if ! curl -s --connect-timeout 2 "http://127.0.0.1:8080" >/dev/null 2>&1; then
  record "PASS" "TC-06" "Cổng 8080 của Traefik đã bị tắt (không truy cập được)"
else
  record "FAIL" "TC-06" "Cổng 8080 vẫn mở!"
fi

# TC-07: Kiểm tra Security Headers
HEADERS=$(curl -sI "${CURL_CA_OPT[@]}" "https://whoami.${DOMAIN}/" | tr -d '\r')
if echo "${HEADERS}" | grep -qi "X-Frame-Options: DENY" && echo "${HEADERS}" | grep -qi "Strict-Transport-Security"; then
  record "PASS" "TC-07" "Có đầy đủ Security Headers (X-Frame-Options, HSTS)"
else
  record "FAIL" "TC-07" "Thiếu Security Headers trong phản hồi"
fi

# TC-08: Vượt Rate Limit trên whoami nhận 429
GOT_429=0
for _ in $(seq 1 20); do
  C=$(curl -s -o /dev/null -w "%{http_code}" "${CURL_CA_OPT[@]}" "https://whoami.${DOMAIN}/" || echo "000")
  if [[ "${C}" == "429" ]]; then
    GOT_429=1
    break
  fi
done
if [[ ${GOT_429} -eq 1 ]]; then
  record "PASS" "TC-08" "Vượt ngưỡng RateLimit nhận HTTP 429 Too Many Requests"
else
  record "FAIL" "TC-08" "Chưa kích hoạt được HTTP 429 trên whoami.${DOMAIN}"
fi

# TC-09: Container ở proxy-public (whoami) không kết nối được MariaDB
# Dùng traefik container hoặc busybox tạm trên proxy-public kiểm tra kết nối TCP 3306
if ! timeout 10 docker run --rm --network proxy-public alpine:3.20 sh -c "nc -z -w 2 mariadb 3306" >/dev/null 2>&1; then
  record "PASS" "TC-09" "Mạng proxy-public bị cô lập, không kết nối được MariaDB:3306"
else
  record "FAIL" "TC-09" "LỖ HỔNG: Từ proxy-public kết nối được tới MariaDB:3306!"
fi

echo "===========================================================" | tee -a "${LOG_FILE}"
echo "TỔNG KẾT: PASS=${PASS_COUNT} | FAIL=${FAIL_COUNT}" | tee -a "${LOG_FILE}"
echo "Log đã lưu tại: ${LOG_FILE}"

if [[ ${FAIL_COUNT} -gt 0 ]]; then
  exit 1
fi
