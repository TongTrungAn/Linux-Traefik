#!/usr/bin/env bash
# ==============================================================================
# demo.sh — Script hướng dẫn & trình diễn Live Demo Đồ án INS3169 (6 phút)
# Dùng chung với kịch bản: docs/06_DEMO_SCRIPT.md & docs/09_DEMO_EXECUTION_WALKTHROUGH.md
#
# Cách dùng:
#   ./scripts/demo.sh                 # Chế độ thuyết trình tương tác (dừng chờ Enter từng bước)
#   ./scripts/demo.sh --dry-run       # Chỉ in kịch bản & lệnh, không thực thi (hợp tập dượt)
#   ./scripts/demo.sh --auto          # Chạy liên tục (bỏ qua bước stop/start whoami)
#   ./scripts/demo.sh --auto --with-downtime  # Chạy liên tục gồm cả test Uptime Kuma DOWN/UP
#   ./scripts/demo.sh --step 3        # Chỉ chạy Bước 3 (Bảo mật & Cô lập mạng)
# ==============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
ENV_FILE="${PROJECT_DIR}/.env"
COMPOSE_CMD=(docker compose -f "${PROJECT_DIR}/docker-compose.yml" -f "${PROJECT_DIR}/docker-compose.lab.yml")

# Nạp biến môi trường từ .env (không hardcode mật khẩu trong script)
if [[ -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "${ENV_FILE}"
  set +a
fi

DOMAIN="${DOMAIN:-lab.test}"
ROOT_CA="${PROJECT_DIR}/traefik/certs/rootCA.pem"
CURL_CA_OPT=()
OPENSSL_CA_OPT=()
if [[ -f "${ROOT_CA}" ]]; then
  # Luôn xác thực bằng Root CA của mkcert, tuyệt đối KHÔNG dùng `curl -k`
  CURL_CA_OPT=(--cacert "${ROOT_CA}")
  OPENSSL_CA_OPT=(-CAfile "${ROOT_CA}")
fi

# Tùy chọn chạy mặc định
MODE="interactive"   # interactive | auto | dry-run
WITH_DOWNTIME=0
TARGET_STEP=0        # 0 = chạy cả 5 bước

# Màu sắc terminal (tự tắt nếu output không phải TTY)
if [[ -t 1 ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_CYAN='\033[0;36m'
  C_GREEN='\033[0;32m'
  C_YELLOW='\033[1;33m'
  C_RED='\033[0;31m'
  C_DIM='\033[2m'
else
  C_RESET='' C_BOLD='' C_CYAN='' C_GREEN='' C_YELLOW='' C_RED='' C_DIM=''
fi

usage() {
  cat <<'EOF'
Cách dùng: ./scripts/demo.sh [TÙY CHỌN]

Tùy chọn:
  (mặc định)        Chế độ thuyết trình tương tác: hiển thị lời thoại, lệnh
                    và chờ nhấn [Enter] để chạy, [s] bỏ qua, [q] thoát.
  --dry-run         Chỉ in lời thoại và lệnh dự kiến, KHÔNG chạy lệnh thật.
  --auto            Chạy tự động tất cả bước không dừng chờ (bỏ qua downtime test).
  --with-downtime   Kết hợp với --auto để chạy luôn bước stop/start container whoami.
  --step <1..5>     Chỉ chạy một bước cụ thể (1=Stack, 2=SSL, 3=Security, 4=Backup/Monitor, 5=Tổng kết).
  -h, --help        Hiển thị hướng dẫn này.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      MODE="dry-run"
      shift
      ;;
    --auto)
      MODE="auto"
      shift
      ;;
    --with-downtime)
      WITH_DOWNTIME=1
      shift
      ;;
    --step)
      if [[ $# -lt 2 ]] || ! [[ "$2" =~ ^[1-5]$ ]]; then
        echo "[LỖI] --step yêu cầu giá trị từ 1 đến 5." >&2
        exit 2
      fi
      TARGET_STEP="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "[LỖI] Tham số không hợp lệ: $1" >&2
      usage
      exit 2
      ;;
  esac
done

# Trả về: 0 = chạy bước, 1 = bỏ qua bước
confirm_step() {
  local step_num="$1"
  local title="$2"
  local timebox="$3"
  local speaker="$4"
  local cue="$5"

  echo ""
  echo -e "${C_CYAN}========================================================================${C_RESET}"
  echo -e "${C_BOLD}${C_CYAN}BƯỚC ${step_num}/5 (${timebox}) | Phụ trách: ${speaker}${C_RESET}"
  echo -e "${C_BOLD}Chủ đề:${C_RESET} ${title}"
  echo -e "${C_YELLOW}Lời thoại gợi ý:${C_RESET} \"${cue}\""
  echo -e "${C_CYAN}------------------------------------------------------------------------${C_RESET}"

  if [[ "${MODE}" == "dry-run" ]]; then
    echo -e "${C_DIM}[DRY-RUN] Chế độ xem trước — lệnh sẽ được in bên dưới nhưng không thực thi.${C_RESET}"
    return 0
  fi

  if [[ "${MODE}" == "auto" ]]; then
    return 0
  fi

  local ans=""
  read -r -p "$(echo -e "${C_GREEN}Nhấn [Enter] để chạy Bước ${step_num} | [s] Bỏ qua | [q] Thoát: ${C_RESET}")" ans
  case "${ans}" in
    q|Q)
      echo "Đã dừng demo theo yêu cầu."
      exit 0
      ;;
    s|S)
      echo -e "${C_YELLOW}[BỎ QUA] Bước ${step_num}.${C_RESET}"
      return 1
      ;;
    *)
      return 0
      ;;
  esac
}

# In lệnh trước khi chạy để người xem trên màn chiếu theo dõi kịp
run_cmd() {
  local label="$1"
  local cmd="$2"
  echo ""
  echo -e "${C_BOLD}-> ${label}:${C_RESET}"
  printf '%b%s%b\n' "${C_DIM}" "\$ ${cmd}" "${C_RESET}"
  if [[ "${MODE}" == "dry-run" ]]; then
    return 0
  fi
  eval "${cmd}"
}

pause_note() {
  local msg="$1"
  echo ""
  echo -e "${C_YELLOW}[TRÌNH CHIẾU]${C_RESET} ${msg}"
  if [[ "${MODE}" == "interactive" ]]; then
    read -r -p "Nhấn [Enter] để tiếp tục..." _
  fi
}

step_1() {
  confirm_step 1 \
    "Hạ tầng Ubuntu Server, Firewall UFW & Docker Stack" \
    "0:00 – 1:00" \
    "Thành viên A" \
    "Hệ thống chạy trên Ubuntu Server với UFW chỉ mở SSH/HTTP/HTTPS. Toàn bộ 7 container đều healthy và chỉ duy nhất Traefik publish cổng 80/443." \
    || return 0

  run_cmd "Kiểm tra phiên bản hệ điều hành" \
    "grep -E '^(PRETTY_NAME|VERSION_ID)=' /etc/os-release || uname -a"

  run_cmd "Kiểm tra trạng thái Firewall UFW (cần quyền sudo nếu không chạy bằng root)" \
    "if [[ \$(id -u) -eq 0 ]]; then ufw status; else sudo -n ufw status 2>/dev/null || echo '[INFO] Bỏ qua ufw status vì không có sudo không mật khẩu; chạy thủ công: sudo ufw status'; fi"

  run_cmd "Kiểm tra 7 container & cổng đang mở (chỉ Traefik có 80/443)" \
    "${COMPOSE_CMD[*]} ps"

  run_cmd "Xác nhận thư mục chứng chỉ Lab không chứa khóa CA (rootCA-key.pem)" \
    "ls -la '${PROJECT_DIR}/traefik/certs/'"

  if [[ -f "${PROJECT_DIR}/traefik/acme.json" ]]; then
    run_cmd "Kiểm tra quyền file acme.json (nếu chạy mode Prod cần 600)" \
      "ls -la '${PROJECT_DIR}/traefik/acme.json'"
  fi
}

step_2() {
  confirm_step 2 \
    "Định tuyến Subdomain, Redirect HTTP -> HTTPS & Xác thực SSL/TLS" \
    "1:00 – 2:30" \
    "Thành viên A" \
    "Mọi kết nối HTTP đều bị chuyển hướng 301 sang HTTPS. Chứng chỉ TLS do mkcert ký được xác thực trực tiếp bằng Root CA mà không cần dùng curl -k." \
    || return 0

  run_cmd "Kiểm tra chuyển hướng HTTP (80) -> HTTPS (443) trên whoami.${DOMAIN}" \
    "curl -sI 'http://whoami.${DOMAIN}/' | grep -iE '^(HTTP/|Location:)'"

  run_cmd "Kiểm tra chuỗi tin cậy TLS & hạn chứng chỉ bằng OpenSSL (-verify_return_error)" \
    "echo | openssl s_client -connect 127.0.0.1:443 -servername 'web.${DOMAIN}' ${OPENSSL_CA_OPT[*]:-} -verify_return_error 2>/dev/null | grep -E 'Verify return code|subject=|issuer='; echo | openssl s_client -connect 127.0.0.1:443 -servername 'web.${DOMAIN}' 2>/dev/null | openssl x509 -noout -dates"

  run_cmd "Truy cập HTTPS whoami.${DOMAIN} không dùng curl -k (hiện Hostname & IP nội bộ)" \
    "curl -fsS ${CURL_CA_OPT[*]:-} 'https://whoami.${DOMAIN}/' | head -n 12"

  run_cmd "Kiểm tra mã HTTP của WordPress (https://web.${DOMAIN})" \
    "curl -sS -o /dev/null -w 'HTTP %{http_code} | SSL verify=%{ssl_verify_result}\n' ${CURL_CA_OPT[*]:-} 'https://web.${DOMAIN}/'"

  pause_note "Mở trình duyệt tại https://web.${DOMAIN} và click biểu tượng ổ khóa SSL để giảng viên thấy chứng chỉ hợp lệ."
}

step_3() {
  confirm_step 3 \
    "Bảo mật: BasicAuth 401, Đóng cổng 8080, Security Headers, RateLimit 429 & Cô lập DB" \
    "2:30 – 4:00" \
    "Thành viên B" \
    "Dashboard Traefik và Adminer đều chặn 401 nếu chưa đăng nhập, cổng 8080 tắt hoàn toàn, response có đủ Security Headers, vượt ngưỡng request bị chặn 429 và mạng ngoài không thể chạm MariaDB." \
    || return 0

  run_cmd "Kiểm tra Dashboard & Adminer trả HTTP 401 khi không có tài khoản" \
    "printf 'traefik.%s/dashboard/ -> HTTP %s\n' '${DOMAIN}' \"\$(curl -s -o /dev/null -w '%{http_code}' ${CURL_CA_OPT[*]:-} 'https://traefik.${DOMAIN}/dashboard/' || echo 000)\"; printf 'db.%s/ -> HTTP %s\n' '${DOMAIN}' \"\$(curl -s -o /dev/null -w '%{http_code}' ${CURL_CA_OPT[*]:-} 'https://db.${DOMAIN}/' || echo 000)\""

  run_cmd "Chứng minh cổng 8080 của Traefik (api.insecure) đã bị tắt" \
    "if curl -s --connect-timeout 2 'http://127.0.0.1:8080' >/dev/null 2>&1; then echo '[FAIL] Cổng 8080 đang mở!'; exit 1; else echo '[PASS] Cổng 127.0.0.1:8080 từ chối kết nối (đã đóng).'; fi"

  run_cmd "Kiểm tra Security Headers từ middleware Traefik" \
    "curl -sI ${CURL_CA_OPT[*]:-} 'https://whoami.${DOMAIN}/' | grep -iE '^(X-Frame-Options|Strict-Transport-Security|X-Content-Type-Options|Referrer-Policy):'"

  run_cmd "Thử nghiệm RateLimit trên whoami.${DOMAIN} (gửi nhanh 20 request để kích hoạt 429)" \
    "for i in \$(seq 1 20); do code=\$(curl -s -o /dev/null -w '%{http_code}' ${CURL_CA_OPT[*]:-} 'https://whoami.${DOMAIN}/' || echo 000); printf 'Req #%02d: %s  ' \"\$i\" \"\$code\"; [[ \$((i % 5)) -eq 0 ]] && echo ''; done; echo ''"

  run_cmd "Kiểm tra cô lập mạng: từ proxy-public thử kết nối TCP 3306 tới mariadb (phải bị chặn)" \
    "if timeout 10 docker run --rm --network proxy-public alpine:3.20 sh -c 'nc -z -w 2 mariadb 3306' >/dev/null 2>&1; then echo '[FAIL] Chạm được MariaDB từ proxy-public!'; exit 1; else echo '[PASS] proxy-public KHÔNG phân giải/kết nối được tới mariadb:3306.'; fi"

  pause_note "Mở trình duyệt vào https://traefik.${DOMAIN} (bấm Cancel -> thấy 401, sau đó đăng nhập để xem Dashboard)."
}

step_4() {
  confirm_step 4 \
    "Mở rộng: Giám sát Uptime Kuma, Persistence & Sao lưu/Phục hồi có SHA256" \
    "4:00 – 5:30" \
    "Thành viên C" \
    "Dữ liệu lưu bền vững trên named volumes. Hệ thống có Uptime Kuma theo dõi trạng thái trực quan và cơ chế backup tự động kèm kiểm tra toàn vẹn SHA256." \
    || return 0

  run_cmd "Kiểm tra Docker named volumes lưu dữ liệu bền vững" \
    "docker volume ls | grep -E 'NAME|mariadb_data|wordpress_data|uptime_kuma_data'"

  run_cmd "Kiểm tra lịch chạy tự động Cron (nếu đã cài đặt)" \
    "sudo -n crontab -l 2>/dev/null | grep -F 'backup.sh' || crontab -l 2>/dev/null | grep -F 'backup.sh' || echo '[INFO] Chưa thấy cron của user hiện tại (hoặc cần sudo crontab -l để xem cron root).'"

  run_cmd "Kiểm tra bản sao lưu gần nhất & xác minh SHA256SUMS" \
    "LATEST_BKP=\$(ls -1dt '${PROJECT_DIR}/backups/'[0-9]*_[0-9]* 2>/dev/null | head -n 1 || true); if [[ -n \"\${LATEST_BKP}\" && -f \"\${LATEST_BKP}/SHA256SUMS\" ]]; then echo \"Thư mục backup: \${LATEST_BKP}\"; ls -lh \"\${LATEST_BKP}\"; (cd \"\${LATEST_BKP}\" && sha256sum -c SHA256SUMS); else echo '[INFO] Chưa có bản backup cục bộ. Tạo mới bằng: sudo ${PROJECT_DIR}/scripts/backup.sh'; fi"

  if [[ "${MODE}" == "dry-run" ]]; then
    run_cmd "Diễn tập Uptime Kuma cảnh báo DOWN rồi tự phục hồi UP" \
      "docker stop whoami && sleep 25 && docker start whoami"
  elif [[ "${MODE}" == "interactive" || "${WITH_DOWNTIME}" -eq 1 ]]; then
    echo ""
    echo -e "${C_BOLD}-> Demo giám sát Uptime Kuma (tạm dừng container whoami):${C_RESET}"
    if [[ "${MODE}" == "interactive" ]]; then
      read -r -p "Nhấn [Enter] để chạy 'docker stop whoami' (hoặc gõ [s] để bỏ qua downtime): " ans_down
      if [[ "${ans_down}" == "s" || "${ans_down}" == "S" ]]; then
        echo "[BỎ QUA] Demo stop/start whoami."
        return 0
      fi
    fi
    echo -e "${C_DIM}\$ docker stop whoami${C_RESET}"
    docker stop whoami
    echo -e "${C_YELLOW}[QUAN SÁT]${C_RESET} Mở tab https://status.${DOMAIN} để thấy service 'whoami' chuyển sang ĐỎ (DOWN)."
    if [[ "${MODE}" == "interactive" ]]; then
      read -r -p "Sau khi đã thấy trạng thái DOWN, nhấn [Enter] để bật lại 'docker start whoami'..." _
    else
      sleep 10
    fi
    echo -e "${C_DIM}\$ docker start whoami${C_RESET}"
    docker start whoami
    echo -e "${C_GREEN}[PHỤC HỒI]${C_RESET} Đã bật lại whoami — Uptime Kuma sẽ chuyển về XANH (UP) sau chu kỳ heartbeat."
  else
    echo ""
    echo -e "${C_DIM}[INFO] Chế độ --auto bỏ qua dừng container whoami (thêm --with-downtime nếu muốn chạy).${C_RESET}"
  fi
}

step_5() {
  confirm_step 5 \
    "Kiểm tra tổng thể (Healthcheck & Automated Test Suite) & Kết thúc" \
    "5:30 – 6:00" \
    "Thành viên C" \
    "Cuối cùng, nhóm chạy healthcheck và bộ kiểm thử tự động để chứng minh toàn bộ hệ thống đạt chuẩn và sẵn sàng trả lời vấn đáp." \
    || return 0

  run_cmd "Chạy script kiểm tra sức khỏe hệ thống (healthcheck.sh)" \
    "'${PROJECT_DIR}/scripts/healthcheck.sh'"

  if [[ "${MODE}" == "interactive" ]]; then
    local run_test=""
    read -r -p "$(echo -e "${C_GREEN}Bạn có muốn chạy luôn bộ kiểm thử ./scripts/test.sh không? [Y/n]: ${C_RESET}")" run_test
    if [[ ! "${run_test}" =~ ^[nN]$ ]]; then
      run_cmd "Chạy bộ kiểm thử tự động (test.sh)" "'${PROJECT_DIR}/scripts/test.sh'"
    fi
  else
    run_cmd "Chạy bộ kiểm thử tự động (test.sh)" "'${PROJECT_DIR}/scripts/test.sh'"
  fi

  echo ""
  echo -e "${C_GREEN}========================================================================${C_RESET}"
  echo -e "${C_BOLD}${C_GREEN}HOÀN TẤT DEMO TRỰC TIẾP!${C_RESET}"
  echo -e "Lời kết gợi ý: \"Trên đây là toàn bộ phần trình bày của nhóm về hệ thống Traefik"
  echo -e "Reverse Proxy trên Ubuntu Server. Nhóm em xin sẵn sàng trả lời câu hỏi của thầy/cô.\""
  echo -e "Tài liệu Q&A ôn vấn đáp: ${PROJECT_DIR}/docs/07_QA.md"
  echo -e "${C_GREEN}========================================================================${C_RESET}"
}

echo -e "${C_BOLD}INS3169 DEMO RUNNER | Mode: ${MODE} | Domain: ${DOMAIN}${C_RESET}"
if [[ "${TARGET_STEP}" -eq 0 ]]; then
  step_1
  step_2
  step_3
  step_4
  step_5
else
  "step_${TARGET_STEP}"
fi
