# Presentation Slides Outline (Maximum 10 Slides — INS3169)

> **Quy tắc thiết kế:** Tối đa 10 slide, mỗi slide 1 ý chính, ít chữ (dùng bullet ngắn + sơ đồ/ảnh), ngôn ngữ slide bằng **Tiếng Anh** (theo PDF đề bài). Phần *Speaker Notes* bằng Tiếng Việt để nhóm dễ luyện nói.

---

## Slide 1: Title & Team Overview
- **Presenter:** Member C
- **Slide Content:**
  - **Title:** Linux System with Traefik v3 Reverse Proxy
  - **Course:** INS3169 – Linux and Open Source Software (Topic 5)
  - **Target OS:** Ubuntu Server 26.04 LTS | Docker Compose v2
  - **Team Members:** Member A (Infra/Traefik/SSL), Member B (Web/DB/Security), Member C (Backup/Monitoring/Docs)
- **Visual:** Logo Ubuntu + Docker + Traefik tối giản.
- **Speaker Notes:** Chào giảng viên, giới thiệu tên đề tài, mục tiêu cốt lõi là tự động hóa định tuyến web, bảo mật SSL và giám sát hệ thống container trên nền tảng Linux.

---

## Slide 2: Problem Statement & Objectives
- **Presenter:** Member C
- **Slide Content:**
  - **Challenges:** Manual Nginx configs, exposed DB ports, insecure HTTP, lack of monitoring/backups.
  - **Project Goals:**
    1. Multi-service deployment via Docker Compose (WordPress, Adminer, Whoami, MariaDB).
    2. Dynamic subdomain routing & automatic TLS via **Traefik v3.8.2**.
    3. Defense-in-depth security (Socket Proxy, network isolation, UFW, BasicAuth, RateLimit).
    4. Automation & Observability (Uptime Kuma + Cron Backup/Restore).
- **Visual:** Bảng so sánh Before (Thủ công/Rủi ro) vs After (Tự động/Bảo mật).
- **Speaker Notes:** Nêu bài toán thực tế khi vận hành nhiều web app trên một máy chủ Linux và lý do chọn Traefik thay vì cấu hình Reverse Proxy thủ công.

---

## Slide 3: System Architecture & Network Segmentation
- **Presenter:** Member A
- **Slide Content:**
  - **3 Isolated Networks:**
    - `proxy-public`: Traefik ↔ Web Services
    - `backend-internal` (`internal: true`): WordPress / Adminer ↔ MariaDB
    - `socket-internal` (`internal: true`): Traefik ↔ Socket Proxy
  - **Firewall Reality:** Only Traefik publishes `80/443` (Docker bypasses UFW `INPUT`; UFW protects SSH `22`).
- **Visual:** Chèn sơ đồ kiến trúc Mermaid (từ `03_ARCHITECTURE_AND_TESTING.md`).
- **Speaker Notes:** Giải thích luồng request từ Client → Traefik → Container và nhấn mạnh điểm quan trọng: tách mạng nội bộ để cô lập MariaDB và dùng `traefik.docker.network=proxy-public` tránh lỗi 504.

---

## Slide 4: Traefik v3 & SSL/TLS Strategy
- **Presenter:** Member A
- **Slide Content:**
  - **Dynamic Discovery:** Labels-based routing (`Host(\`web.lab.test\`)`), `exposedByDefault: false`.
  - **HTTP → HTTPS:** Permanent 301 redirect at EntryPoint `:80`.
  - **SSL Strategy:**
    - *Local VM (`*.lab.test`):* **`mkcert`** CA (`dynamic/tls.yml`, TLS ≥ 1.2) — `rootCA-key.pem` never leaves host.
    - *Production VPS:* Let's Encrypt ACME (`acme.json`, `chmod 600`).
- **Visual:** `evidence/screenshots/04_traefik_dashboard.png` + `evidence/screenshots/05_wordpress_https.png`.
- **Speaker Notes:** Giải thích 4 thành phần EntryPoint, Router, Middleware, Service và lý do dùng `mkcert` cho lab thay vì Let's Encrypt.

---

## Slide 5: Defense-in-Depth Security
- **Presenter:** Member B
- **Slide Content:**
  - **Socket Proxy (`POST=0`):** Traefik never mounts raw `/var/run/docker.sock`.
  - **Access Control:** BasicAuth (`usersFile`) on Dashboard & Adminer + IP Allowlist on Adminer.
  - **Traffic & Headers:** `strict-ratelimit` (429 on `whoami`), `wp-ratelimit`, HSTS & `X-Frame-Options: DENY`.
  - **Host & Secrets:** `.env` (not committed), dedicated DB user for WordPress, UFW + SSH Key.
- **Visual:** `evidence/screenshots/06_auth_401_headers_ratelimit_429.png` + `evidence/screenshots/07_network_isolation_nmap.png`.
- **Speaker Notes:** Trình bày các lớp bảo vệ từ ngoài vào trong (Host → Network → Proxy → App → DB).

---

## Slide 6: Creative Extensions — Monitoring & Backup
- **Presenter:** Member C
- **Slide Content:**
  - **Uptime Kuma v2 (`status.lab.test`):** Real-time HTTPS & MariaDB TCP:3306 monitoring (trusts `mkcert` via `NODE_EXTRA_CA_CERTS`).
  - **Automated Backup (`backup.sh` + Cron):**
    - `mariadb-dump --single-transaction` (no CLI password leak).
    - Compressed WordPress & Kuma volumes + `SHA256SUMS` + `flock` + 7-day rotation.
  - **Verified Restore (`restore.sh`):** Checksum validation + interactive confirmation.
- **Visual:** `evidence/screenshots/09a_uptime_kuma_up.png` / `09b_uptime_kuma_down.png` + `evidence/screenshots/10_backup_and_restore.png`.
- **Speaker Notes:** Nhấn mạnh tính thực chiến: giám sát trạng thái và đảm bảo dữ liệu khôi phục được khi sự cố xảy ra.

---

## Slide 7: Testing Results & Evidence
- **Presenter:** Member B
- **Slide Content:**
  - **14/14 Test Cases Executed (100% PASS)** via automated `test.sh` & manual verification:
    - Routing, valid TLS (no `curl -k`), HTTP→HTTPS 301, BasicAuth 401, RateLimit 429.
    - Network isolation (`nc` to MariaDB fails), `nmap` port scan, data persistence (`down`/`up`, reboot), Backup/Restore, Uptime Kuma DOWN/UP.
- **Visual:** `evidence/screenshots/11_test_suite_pass.png` + Bảng tóm tắt 14 TC (`03_ARCHITECTURE_AND_TESTING.md`).
- **Speaker Notes:** Tóm tắt kết quả kiểm thử khách quan, chứng minh hệ thống đáp ứng 100% yêu cầu đề bài.

---

## Slide 8: Live Demo Roadmap
- **Presenter:** Member A & B & C
- **Slide Content:**
  - **Step 1:** Verify healthy stack (`docker compose ps`) & UFW/Socket Proxy.
  - **Step 2:** HTTPS valid cert (`web.lab.test`), HTTP→HTTPS redirect, Traefik Dashboard (401 → Login).
  - **Step 3:** Security demo: RateLimit 429 (`whoami.lab.test`), Adminer protection, DB isolation.
  - **Step 4:** Uptime Kuma live DOWN/UP alert & Backup/Restore proof.
- **Visual:** Sơ đồ 4 bước demo gọn gàng.
- **Speaker Notes:** Giới thiệu nhanh lộ trình 6 phút demo trực tiếp ngay sau slide này.

---

## Slide 9: Challenges, Lessons Learned & Future Work
- **Presenter:** Member B
- **Slide Content:**
  - **Real Challenges Solved During Implementation:**
    - VirtualBox Windows Hyper-V NEM caused Linux 7.0 soft lockups (`kvm` paravirt) → resolved by `--paravirtprovider hyperv`.
    - Uptime Kuma v2 introduced `/setup-database` & required `conditions: []` + `analyticsType: null` API fields + `NODE_EXTRA_CA_CERTS`.
    - Traefik multi-network `504` timeout & `curl | grep -q` under `set -o pipefail` (SIGPIPE exit 23) → fixed with `traefik.docker.network=proxy-public` & buffered curl checks.
  - **Future Improvements:** Prometheus + Grafana metrics, Fail2ban/CrowdSec, offsite S3 backup.
- **Visual:** Icon cảnh báo → Giải pháp.
- **Speaker Notes:** Chia sẻ trung thực các lỗi kỹ thuật nhóm đã gặp và cách tự gỡ lỗi (troubleshooting).

---

## Slide 10: Teamwork Breakdown & Q&A
- **Presenter:** Member C
- **Slide Content:**
  - **Teamwork Matrix:**
    - **Member A (33%):** Ubuntu Host, UFW, Traefik v3, Socket Proxy, `mkcert` SSL.
    - **Member B (33%):** Docker Compose stack, MariaDB/WordPress/Adminer, Security Hardening, Testing.
    - **Member C (34%):** Uptime Kuma, Backup/Restore/Healthcheck scripts, Documentation & Slides.
  - **Thank You & Q&A**
- **Visual:** Biểu đồ đóng góp 3 thành viên + đường dẫn repo/tài liệu.
- **Speaker Notes:** Cảm ơn giảng viên đã lắng nghe, mời giảng viên bắt đầu phần Demo trực tiếp và Q&A.
