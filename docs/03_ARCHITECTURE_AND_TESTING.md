# Kiến trúc Hệ thống & Kịch bản Kiểm thử (14 Test Cases)

---

## 1. Sơ đồ Kiến trúc Hệ thống (Mermaid)

> **Điểm nhấn kỹ thuật trong sơ đồ:** Thể hiện rõ luồng mạng Linux — UFW chỉ lọc chuỗi `INPUT` (cổng `22` SSH), còn các cổng `80`/`443` do Docker publish sẽ đi qua `PREROUTING` → `DOCKER-USER` → `DOCKER` (đi vòng qua UFW). Vì vậy, chỉ duy nhất `traefik` được phép publish port.

```mermaid
flowchart TD
    Client["Client / Trình duyệt (Cài mkcert Root CA + hosts *.lab.test)"]

    subgraph UbuntuHost["Ubuntu Server 26.04 LTS Host"]
        subgraph NetFilter["Linux Netfilter / iptables"]
            UFW["UFW Chain INPUT (Chỉ mở Port 22 SSH)"]
            DockerChain["Docker NAT PREROUTING & DOCKER-USER (Chuyển Port 80, 443 -> Traefik)"]
        end

        SSH["OpenSSH Server (Port 22 - Key Auth)"]
        Cron["Cronjob: backup.sh (flock + mariadb-dump + sha256sum)"]

        subgraph DockerEnv["Docker Engine & Compose v2"]
            subgraph ProxyNet["Network: proxy-public (Bridge)"]
                Traefik["Traefik v3.8.2 (80->443, TLS, Middlewares, Network Aliases)"]
                WP["WordPress 6.9 (web.lab.test)"]
                Adminer["Adminer 5.5.1 (db.lab.test | BasicAuth + Allowlist)"]
                Whoami["Whoami v1.11.0 (whoami.lab.test | RateLimit 429)"]
                Kuma["Uptime Kuma 2.4.0 (status.lab.test | NODE_EXTRA_CA_CERTS)"]
            end

            subgraph SocketNet["Network: socket-internal (internal: true)"]
                SocketProxy["tecnativa/docker-socket-proxy:lts (GET only, POST=0)"]
            end

            subgraph BackendNet["Network: backend-internal (internal: true)"]
                MariaDB[("MariaDB 11.8 (Không publish port 3306)")]
            end

            VolDB[("fp_mariadb_data")]
            VolWP[("fp_wordpress_data")]
            VolKuma[("fp_uptime_kuma_data")]
            DockerSock["/var/run/docker.sock (:ro)"]
        end
    end

    Client -->|SSH Port 22| UFW --> SSH
    Client -->|HTTP/HTTPS 80, 443| DockerChain --> Traefik

    Traefik <-->|Đọc Docker Labels| SocketNet <--> SocketProxy <--> DockerSock
    Traefik -->|proxy-public| WP
    Traefik -->|proxy-public| Adminer
    Traefik -->|proxy-public| Whoami
    Traefik -->|proxy-public| Kuma

    WP --> BackendNet
    Adminer --> BackendNet
    Kuma -.->|TCP Check 3306| BackendNet
    BackendNet --> MariaDB

    MariaDB --- VolDB
    WP --- VolWP
    Kuma --- VolKuma
    Cron -.->|Backup| MariaDB
    Cron -.->|Backup| VolWP
```

---

## 2. Kịch bản Kiểm thử Chi tiết (14 Test Cases Bắt buộc — Đã Chạy Thật Trên VM)

> **Trạng thái:** Toàn bộ **14/14 Test Cases** đã được chạy kiểm chứng trực tiếp trên Ubuntu Server 26.04.1 LTS (VirtualBox VM `"ubuntu"`). Log chi tiết lưu tại `evidence/logs/test_run_20261213_121220.log`, `evidence/logs/healthcheck.log`, `evidence/logs/backup.log`, và `evidence/logs/full_drill.log`.

| TC | Mục tiêu | Lệnh hoặc Thao tác thực hiện | Kết quả mong đợi | Kết quả thực tế (Quan sát thật) | PASS/FAIL | File bằng chứng |
|---|---|---|---|---|---|---|
| **TC-01** | Mọi container ở trạng thái healthy/running | `docker compose ps` | Tất cả 7 container `Up`, các container có healthcheck báo `(healthy)`. | Cả 7 container (`adminer`, `mariadb`, `socket-proxy`, `traefik`, `uptime-kuma`, `wordpress`, `whoami`) đều `Up` & `(healthy)`. | **PASS** | `03_docker_compose_ps.png`, `test_run_20261213_121220.log` |
| **TC-02** | Truy cập được từng subdomain | Mở trình duyệt / `curl` tới `web.lab.test`, `whoami.lab.test`, `status.lab.test`, `db.lab.test`, `traefik.lab.test`. | Tất cả định tuyến đúng tới service tương ứng, không lỗi 404/502/504. | Định tuyến chính xác: `web->200`, `whoami->200`, `status->302`, `traefik->401/200`, `db->401/200`. | **PASS** | `04_traefik_dashboard.png`, `05_wordpress_https.png`, `healthcheck.log` |
| **TC-03** | Chứng chỉ SSL hợp lệ không bỏ qua xác thực | `curl -fsS --cacert traefik/certs/rootCA.pem https://web.lab.test/` & `openssl s_client -verify_return_error` | Kết nối TLS thành công **không dùng `-k`**, hạn chứng chỉ hợp lệ. | TLSv1.3 (`TLS_AES_128_GCM_SHA256`), `Verify return code: 0 (ok)`, hết hạn `Mar 13 2029`. | **PASS** | `02_mkcert_certs_verify.png`, `healthcheck.log` |
| **TC-04** | HTTP tự động chuyển sang HTTPS | `curl -sI http://whoami.lab.test/` | Trả về mã `301 Moved Permanently` (hoặc `308`) với `Location: https://whoami.lab.test/`. | Trả về `HTTP 301` chuyển hướng sang `https://whoami.lab.test/`. | **PASS** | `06_auth_401_headers_ratelimit_429.png`, `test_run_20261213_121220.log` |
| **TC-05** | Dashboard và Adminer chặn 401 khi chưa đăng nhập | `curl -sI https://traefik.lab.test/dashboard/` và `https://db.lab.test/`; sau đó đăng nhập đúng user/pass. | Chưa đăng nhập trả `401 Unauthorized`; đăng nhập đúng vào được giao diện. | Chưa đăng nhập trả `401`; đăng nhập đúng trả `200` (hiển thị đầy đủ UI). | **PASS** | `06_auth_401_headers_ratelimit_429.png`, `04_traefik_dashboard.png`, `13_adminer_login.png` |
| **TC-06** | Port 8080 của Traefik không truy cập được | `curl -s --connect-timeout 2 http://127.0.0.1:8080` | `Connection refused` / timeout (vì `api.insecure: false` và không map 8080). | Kết nối bị từ chối (`api.insecure: false` hoạt động đúng). | **PASS** | `test_run_20261213_121220.log`, `11_test_suite_pass.png` |
| **TC-07** | Có đủ Security Headers trong response | `curl -sI --cacert traefik/certs/rootCA.pem https://whoami.lab.test/` | Thấy `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Strict-Transport-Security`. | Có đủ `x-frame-options: DENY`, `x-content-type-options: nosniff`, `strict-transport-security`, `x-xss-protection`, `referrer-policy`. | **PASS** | `06_auth_401_headers_ratelimit_429.png`, `test_run_20261213_121220.log` |
| **TC-08** | Vượt Rate Limit nhận HTTP 429 | Gửi 20 request liên tiếp tới `https://whoami.lab.test/` (vòng lặp trong `test.sh`). | Xuất hiện mã `429 Too Many Requests` khi vượt burst 5. | Các request đầu `200`, sau khi vượt ngưỡng burst trả về hàng loạt `429`. | **PASS** | `06_auth_401_headers_ratelimit_429.png`, `11_test_suite_pass.png` |
| **TC-09** | Container chỉ ở `proxy-public` không kết nối được MariaDB | `timeout 10 docker run --rm --network proxy-public alpine:3.20 sh -c "nc -z -w 2 mariadb 3306"` | Kết nối thất bại (timeout / bad address) vì `mariadb` nằm riêng ở `backend-internal`. | Kết nối bị chặn hoàn toàn (`nc` thất bại do tách mạng `backend-internal`). | **PASS** | `07_network_isolation_nmap.png`, `11_test_suite_pass.png` |
| **TC-10** | Quét port từ máy khác chỉ thấy 22, 80, 443 | `nmap -T4 -Pn --max-retries 1 -p 1-10000 10.0.2.15` & `sudo ss -tulpn` | Không lộ `3306` hay `8080` ra ngoài; chỉ mở các cổng dịch vụ cho phép. | `nmap` thấy `22/tcp`, `80/tcp`, `443/tcp` (cộng thêm `25/tcp` của Postfix có sẵn trên VM trước đó); **0 cổng DB/admin Docker (`3306`, `8080`, `3001`) lộ ra ngoài**. | **PASS** | `07_network_isolation_nmap.png`, `full_drill.log` |
| **TC-11** | Dữ liệu còn nguyên sau `down` rồi `up -d` (không `-v`) | Tạo bài viết `"Demo Backup INS3169"` → `docker compose down` → `up -d` → kiểm tra web. | Bài viết vẫn còn nguyên vẹn nhờ named volumes (`fp_mariadb_data`, `fp_wordpress_data`). | Bài viết `"Demo Backup INS3169"` còn nguyên vẹn sau `down` rồi `up -d`. | **PASS** | `08_persistence_down_up.png`, `full_drill.log` |
| **TC-12** | Diễn tập Backup & Restore | Tạo bài viết `"Demo Backup INS3169"` → `backup.sh` → xóa bài khỏi MariaDB → `restore.sh` → kiểm tra web. | Bài viết quay trở lại sau khi restore; checksum SHA256 khớp 100%. | Tạo backup `42M` (`SHA256SUMS` 3/3 `OK`); xóa bài xác nhận mất trên web; `restore.sh` khôi phục thành công bài viết. | **PASS** | `10_backup_and_restore.png`, `backup.log`, `full_drill.log` |
| **TC-13** | Reboot VM, dịch vụ tự chạy lại | Reboot/reset VM → chờ SSH → `uptime` & `docker compose ps`. | Toàn bộ 7 container tự động khởi động lại (`restart: unless-stopped`) và `healthy`. | `uptime 1 min`: cả 7 container tự động khởi chạy và đạt trạng thái `Up`/`(healthy)`. | **PASS** | `12_reboot_recovery.png` |
| **TC-14** | Uptime Kuma cảnh báo DOWN/UP | `docker stop whoami` → xem `status.lab.test/status/lab` (25s) → `docker start whoami`. | Uptime Kuma chuyển trạng thái `whoami` sang **DOWN** (đỏ), bật lại chuyển sang **UP** (xanh). | `All Systems Operational` (5/5 xanh, `Cert Exp.: 820 days`) chuyển `Partially Degraded Service` (`Whoami` đỏ) khi stop, bật lại xanh bình thường. | **PASS** | `09a_uptime_kuma_up.png`, `09b_uptime_kuma_down.png` |
