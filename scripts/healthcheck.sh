#!/usr/bin/env bash
# ==============================================================================
# healthcheck.sh — Kiểm tra trạng thái container, mã HTTP và hạn chứng chỉ SSL
# LƯU Ý: KHÔNG dùng `curl -k` để đảm bảo chứng chỉ SSL thực sự được tin cậy.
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
  # Dùng đúng Root CA của mkcert thay vì bỏ qua xác thực (-k)
  CURL_CA_OPT=(--cacert "${ROOT_CA}")
fi

EXIT_CODE=0

echo "=== [1/3] Kiểm tra trạng thái Container ==="
docker compose -f "${PROJECT_DIR}/docker-compose.yml" ps --format "table {{.Name}}\t{{.State}}\t{{.Health}}"

for c in socket-proxy traefik mariadb wordpress adminer whoami uptime-kuma; do
  STATE=$(docker inspect -f '{{.State.Running}}' "${c}" 2>/dev/null || echo "false")
  if [[ "${STATE}" != "true" ]]; then
    echo "[FAIL] Container '${c}' không ở trạng thái running!"
    EXIT_CODE=1
  fi
done

echo ""
echo "=== [2/3] Kiểm tra HTTP Status (không dùng curl -k) ==="
declare -A EXPECTED_CODES=(
  ["web.${DOMAIN}"]="200 302"
  ["whoami.${DOMAIN}"]="200"
  ["status.${DOMAIN}"]="200 302"
  ["traefik.${DOMAIN}"]="401"
  ["db.${DOMAIN}"]="401"
)

for host in "${!EXPECTED_CODES[@]}"; do
  CODE=$(curl -sS -o /dev/null -w "%{http_code}" "${CURL_CA_OPT[@]}" "https://${host}/" || echo "000")
  if [[ " ${EXPECTED_CODES[${host}]} " == *" ${CODE} "* ]]; then
    echo "[PASS] https://${host} -> HTTP ${CODE}"
  else
    echo "[FAIL] https://${host} -> HTTP ${CODE} (Mong đợi: ${EXPECTED_CODES[${host}]})"
    EXIT_CODE=1
  fi
done

echo ""
echo "=== [3/3] Kiểm tra hạn chứng chỉ SSL (web.${DOMAIN}) ==="
EXPIRY=$(echo | openssl s_client -servername "web.${DOMAIN}" -connect "127.0.0.1:443" 2>/dev/null \
  | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2 || true)

if [[ -n "${EXPIRY}" ]]; then
  echo "[INFO] Chứng chỉ hết hạn vào: ${EXPIRY}"
else
  echo "[FAIL] Không đọc được chứng chỉ TLS từ cổng 443!"
  EXIT_CODE=1
fi

exit "${EXIT_CODE}"
