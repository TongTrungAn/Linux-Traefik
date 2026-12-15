# Ma trận Yêu cầu Dự án (Requirements Matrix)

> **Nguồn chuẩn:** `FINAL PROJECT INFORMATION.pdf` (môn INS3169) & Baseline Kỹ thuật Topic 5.  
> **Quy ước trạng thái:** `Đã viết` | `Đã kiểm tra tĩnh` | `Đã chạy thật`.

| ID | Yêu cầu (Nguồn & Trang) | File đáp ứng trong `final-project/` | Test Case | Bằng chứng đã thu thập | Phụ trách | Trạng thái |
|---|---|---|---|---|---|---|
| R-01 | Hệ điều hành Ubuntu Server 26.04 LTS, cấu hình host an toàn (SSH key, UFW, sudo user) *(Prompt mục 4 & 5)* | `scripts/setup.sh`, `docs/02_DEPLOYMENT_GUIDE.md` | TC-10, TC-13 | `evidence/screenshots/01_host_ufw_docker.png` | Thành viên A | Đã chạy thật |
| R-02 | Triển khai multiple services (web + DB) bằng Docker Compose *(PDF tr.1)* | `docker-compose.yml`, `docker-compose.lab.yml`, `docker-compose.prod.yml` | TC-01, TC-02, TC-11 | `evidence/screenshots/03_docker_compose_ps.png` | Thành viên B | Đã chạy thật |
| R-03 | Traefik v3.8.2 làm Reverse Proxy, định tuyến theo subdomain qua Docker labels *(PDF tr.1)* | `docker-compose.yml`, `traefik/traefik.lab.yml` | TC-02, TC-06 | `evidence/screenshots/04_traefik_dashboard.png` | Thành viên A | Đã chạy thật |
| R-04 | Tự động SSL (mkcert trên lab / Let's Encrypt trên prod) + redirect HTTP → HTTPS *(PDF tr.1)* | `traefik/traefik.lab.yml`, `traefik.prod.yml`, `dynamic/tls.yml` | TC-03, TC-04 | `evidence/screenshots/02_mkcert_certs_verify.png`, `05_wordpress_https.png` | Thành viên A | Đã chạy thật |
| R-05 | Bảo mật Proxy: Socket Proxy (`POST=0`), tắt port 8080, BasicAuth cho Dashboard & Adminer (`usersFile`), IP Allowlist Adminer, Security Headers, RateLimit *(Prompt mục 4 & 5)* | `docker-compose.yml`, `traefik/dynamic/middlewares.yml` | TC-05, TC-06, TC-07, TC-08 | `evidence/screenshots/06_auth_401_headers_ratelimit_429.png`, `13_adminer_login.png` | Thành viên A & B | Đã chạy thật |
| R-06 | Cô lập mạng (`proxy-public`, `backend-internal`, `socket-internal`) & bảo mật DB (không publish 3306, user riêng cho WP) *(Prompt mục 5)* | `docker-compose.yml`, `.env.example` | TC-09, TC-10 | `evidence/screenshots/07_network_isolation_nmap.png`, `evidence/logs/full_drill.log` | Thành viên B | Đã chạy thật |
| R-07 | Dữ liệu bền vững (Named Volumes) & tự động khởi động lại khi reboot *(Prompt mục 5 & 7)* | `docker-compose.yml` | TC-11, TC-13 | `evidence/screenshots/08_persistence_down_up.png`, `12_reboot_recovery.png` | Thành viên B | Đã chạy thật |
| R-08 | Sáng tạo 1: Giám sát hệ thống bằng Uptime Kuma v2 (`2.5.13-slim`) *(PDF tr.2 - Creativity 10%)* | `docker-compose.yml`, `docker-compose.lab.yml` | TC-14 | `evidence/screenshots/09a_uptime_kuma_up.png`, `09b_uptime_kuma_down.png` | Thành viên C | Đã chạy thật |
| R-09 | Sáng tạo 2: Tự động Backup/Restore (Cron + `flock` + `sha256sum`) & Healthcheck/Test scripts *(PDF tr.2 - Creativity 10%)* | `scripts/backup.sh`, `restore.sh`, `healthcheck.sh`, `test.sh` | TC-12 | `evidence/screenshots/10_backup_and_restore.png`, `11_test_suite_pass.png`, `evidence/logs/` | Thành viên C | Đã chạy thật |
| R-10 | Tài liệu hướng dẫn, Kiến trúc, Kịch bản kiểm thử & Demo Walkthrough *(PDF tr.2)* | `docs/01_CORE_KNOWLEDGE.md`, `02_DEPLOYMENT_GUIDE.md`, `03_ARCHITECTURE_AND_TESTING.md`, `09_DEMO_EXECUTION_WALKTHROUGH.md` | — | File Markdown + 15 ảnh thật + 4 file log | Thành viên C | Đã hoàn tất |
| R-11 | Presentation Slides (≤ 10 slides) *(PDF tr.2)* | `docs/05_SLIDES.md` | — | Slide có speaker notes, ảnh thật & phân công | Thành viên C | Đã hoàn tất |
| R-12 | Live Demo (5–7 phút) + Q&A + Bằng chứng chạy thật *(PDF tr.2)* | `docs/06_DEMO_SCRIPT.md`, `docs/07_QA.md`, `evidence/` | Toàn bộ TC-01..14 | `evidence/logs/*.log`, 15 ảnh PNG trong `evidence/screenshots/` | Cả nhóm (A, B, C) | Sẵn sàng Demo |
| R-13 | Technical Report (5–10 trang) *(PDF tr.2)* | *(Theo yêu cầu: nhóm tự soạn / làm riêng từ tài liệu & bằng chứng đã có)* | — | File PDF/DOCX 5–10 trang | Cả nhóm | Tạm bỏ qua theo yêu cầu |
