# Hướng dẫn Chạy Demo Trực Tiếp & Giải thích Chi tiết Từng Bước (INS3169 — Topic 5)

Tài liệu này tổng hợp **toàn bộ quá trình triển khai, kiểm thử và demo thực tế** của hệ thống **Linux System with Traefik v3 Reverse Proxy** trên **Ubuntu Server 26.04.1 LTS**, kèm ảnh chụp màn hình thật từ VM và trình duyệt, câu lệnh chạy lại ngay bên dưới mỗi bước và phần giải thích kỹ thuật chuyên sâu để cả 3 thành viên tự tin trình bày trước giảng viên.

> **Kết quả tổng quan:** **14/14 Test Cases PASS** | **7/7 Containers `Up (healthy)`** | **TLSv1.3 hợp lệ (`Verify return code: 0 (ok)`)** | **0 lỗ hổng lộ port DB/Admin**.

---

## Bước 1: Hạ tầng Ubuntu 26.04 LTS, Docker, Tường lửa UFW & Quyền `acme.json`

![Host Ubuntu, Docker, UFW và acme.json](../evidence/screenshots/01_host_ufw_docker.png)

### Lệnh thực thi lại bước này
```bash
cd /opt/final-project
sudo ./scripts/setup.sh
lsb_release -ds
docker --version && docker compose version
sudo ufw status verbose
ls -la /opt/final-project/traefik/acme.json
```

### Giải thích kỹ nội dung demo
* **Ubuntu Server 26.04.1 LTS & Docker `29.1.3` / Compose `2.40.3`:** Đảm bảo môi trường LTS ổn định và hỗ trợ Docker Engine API ≥ 1.44 (tương thích hoàn toàn với `traefik:v3.8.2`).
* **Quy tắc vàng của tường lửa UFW:** Trong `setup.sh`, lệnh `ufw allow OpenSSH` **bắt buộc chạy trước** `ufw --force enable` để tránh tự cắt mất phiên SSH từ xa. Sau khi bật, UFW chỉ mở đúng 3 cổng: `22/tcp` (SSH), `80/tcp` (HTTP redirect), và `443/tcp` (HTTPS).
* **Lưu ý chuyên sâu về UFW vs Docker:** Các port do Docker publish (`ports:`) sẽ đi qua chuỗi NAT `PREROUTING` → `DOCKER-USER` → `DOCKER` (đi vòng qua chuỗi `INPUT` của UFW). Vì vậy biện pháp bảo vệ cốt lõi không chỉ nằm ở UFW mà ở việc **chỉ duy nhất Traefik được phép dùng `ports:`**, còn MariaDB, WordPress, Adminer, Uptime Kuma tuyệt đối không publish port ra host.
* **`acme.json` quyền `-rw-------` (`chmod 600`):** File lưu khóa riêng và chứng chỉ Let's Encrypt khi triển khai trên VPS thật; Traefik từ chối khởi động nếu file này mở quyền đọc cho người khác.

---

## Bước 2: Chứng chỉ SSL `mkcert`, Bảo mật `rootCA-key.pem` & Xác thực TLSv1.3

![Chứng chỉ mkcert và OpenSSL verify](../evidence/screenshots/02_mkcert_certs_verify.png)

### Lệnh thực thi lại bước này
```bash
# 1. Kiểm tra thư mục chứng chỉ trên VM (tuyệt đối KHÔNG có rootCA-key.pem)
ls -la /opt/final-project/traefik/certs/

# 2. Kiểm tra chuỗi tin cậy TLS không dùng curl -k (verify_return_error bắt buộc exit 0)
openssl s_client -servername web.lab.test -connect 127.0.0.1:443 \
  -CAfile /opt/final-project/traefik/certs/rootCA.pem -verify_return_error </dev/null
```

### Giải thích kỹ nội dung demo
* **Tại sao dùng `mkcert` cho VM local (`*.lab.test`)?**
  * Đuôi `.local` dành riêng cho mDNS dễ xung đột phân giải tên, nên nhóm dùng chuẩn `.lab.test`.
  * Let's Encrypt (kể cả Staging) không bao giờ cấp chứng chỉ cho tên miền nội bộ không công khai. Dùng `mkcert` tạo Local CA tin cậy trên máy trình duyệt và ký chứng chỉ wildcard cho `lab.test` + `*.lab.test` (hạn đến `13/03/2029`).
* **Kỷ luật bảo mật Private Key:** Trên VM chỉ chứa 3 file: `lab.test+wildcard-key.pem` (`chmod 600`), `lab.test+wildcard.pem` (`644`) và `rootCA.pem` (public cert để Uptime Kuma & `curl` tin cậy). Khóa bí mật `rootCA-key.pem` đã được chuyển về máy thật và **xóa khỏi VM** để nếu VM bị xâm nhập, kẻ tấn công cũng không thể ký giả mạo chứng chỉ cho tên miền khác.
* **Kết quả `Verify return code: 0 (ok)`:** Giao thức đàm phán là **TLSv1.3 (`TLS_AES_128_GCM_SHA256`)**, chứng minh Traefik nạp đúng `traefik/dynamic/tls.yml` với `minVersion: VersionTLS12`.

---

## Bước 3: Khởi chạy Stack 7 Container & Cô lập Port (TC-01)

![Docker Compose PS 7 containers healthy](../evidence/screenshots/03_docker_compose_ps.png)

### Lệnh thực thi lại bước này
```bash
cd /opt/final-project
docker compose -f docker-compose.yml -f docker-compose.lab.yml config -q
docker compose -f docker-compose.yml -f docker-compose.lab.yml up -d
docker compose -f docker-compose.yml -f docker-compose.lab.yml ps --format "table {{.Name}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"
```

### Giải thích kỹ nội dung demo
* **7 container phối hợp chặt chẽ, không dùng tag `:latest`:**
  * `socket-proxy` (`tecnativa/docker-socket-proxy:lts`): Trung gian đọc Docker API (`GET` only, `POST=0`), ngăn Traefik mount trực tiếp `/var/run/docker.sock`.
  * `traefik` (`traefik:v3.8.2`): Cổng vào **duy nhất** map `0.0.0.0:80->80` và `0.0.0.0:443->443`.
  * `mariadb` (`mariadb:11.8`): Khởi tạo xong và `healthy` trước nhờ `depends_on: condition: service_healthy`.
  * `wordpress` (`wordpress:7.2.0-php8.3-apache`), `adminer` (`adminer:5.5.1`), `whoami` (`traefik/whoami:v1.11.0`), `uptime-kuma` (`louislam/uptime-kuma:2.5.13-slim`): Toàn bộ đều chỉ mở port nội bộ Docker (`80/tcp`, `8080/tcp`, `3001/tcp`), không có port nào gắn ra `0.0.0.0` của host.

---

## Bước 4: Định tuyến Động & Giao diện Traefik v3.8.2 Dashboard (TC-02)

![Traefik v3.8.2 Dashboard HTTP Routers](../evidence/screenshots/04_traefik_dashboard.png)

### Lệnh thực thi lại bước này
```bash
# Kiểm tra truy cập Dashboard sau khi xác thực BasicAuth
curl -sS --cacert /opt/final-project/traefik/certs/rootCA.pem \
  -u 'admin:TraefikAdmin2026' -o /dev/null -w '%{http_code}\n' \
  https://traefik.lab.test/dashboard/
```
*(Trên trình duyệt máy thật: mở `https://traefik.lab.test/dashboard/#/http/routers` và đăng nhập tài khoản đã tạo bằng `htpasswd`)*.

### Giải thích kỹ nội dung demo
* Khác với Nginx phải viết file `.conf` và `reload` thủ công, Traefik tự động phát hiện 5 router ứng dụng (`web.lab.test`, `db.lab.test`, `whoami.lab.test`, `status.lab.test`, `traefik.lab.test`) cùng `web-to-websecure@internal` (redirect HTTP→HTTPS) và `ping@internal` (healthcheck) ngay qua `socket-proxy`.
* Tất cả router đều có biểu tượng **khiên TLS xanh** (chạy qua EntryPoint `websecure` cổng 443) và trạng thái Success.
* **Cổng 8080 (`api.insecure`) đã tắt hoàn toàn**, bắt buộc mọi người muốn xem Dashboard phải qua HTTPS + BasicAuth (`usersFile`).

---

## Bước 5: Giao diện Web Ứng dụng WordPress, Adminer & Whoami qua HTTPS (TC-02, TC-03)

![WordPress phục vụ qua HTTPS](../evidence/screenshots/05_wordpress_https.png)

![Giao diện đăng nhập Adminer 5.5.1](../evidence/screenshots/13_adminer_login.png)

![Dịch vụ Whoami hiển thị Reverse Proxy Headers](../evidence/screenshots/13b_whoami.png)

### Lệnh thực thi lại bước này
```bash
# Kiểm tra WordPress trả bài viết và Whoami nhận X-Forwarded-Proto: https
curl -fsS --cacert /opt/final-project/traefik/certs/rootCA.pem https://web.lab.test/ | grep -o "Demo Backup INS3169"
curl -fsS --cacert /opt/final-project/traefik/certs/rootCA.pem https://whoami.lab.test/
```

### Giải thích kỹ nội dung demo
* **`https://web.lab.test` (WordPress):** Kết nối với MariaDB qua mạng cách ly `backend-internal` bằng tài khoản riêng `wp_app_user` (tuyệt đối không dùng `root`), dữ liệu lưu trên named volume `fp_wordpress_data` và `fp_mariadb_data`. Nhờ nhãn `traefik.docker.network=proxy-public`, Traefik luôn gọi đúng IP mạng public của WordPress, loại bỏ hoàn toàn lỗi `504 Gateway Timeout`.
* **`https://db.lab.test` (Adminer 5.5.1):** Được bảo vệ **3 lớp**: (1) IP Allowlist chỉ cho dải mạng LAN/Lab (`192.168.0.0/16`, `172.16.0.0/12`, `10.0.0.0/8`), (2) BasicAuth `adminer.htpasswd`, (3) Form đăng nhập tài khoản MariaDB.
* **`https://whoami.lab.test`:** Hiển thị chính xác các header do Traefik chèn vào như `X-Forwarded-Host: whoami.lab.test`, `X-Forwarded-Proto: https`, `X-Real-Ip` — bằng chứng trực quan nhất về cơ chế Reverse Proxy & TLS Termination.

---

## Bước 6: Kiểm chứng Redirect HTTP→HTTPS, BasicAuth 401, Security Headers & RateLimit 429 (TC-04..TC-08)

![Redirect 301, Auth 401/200, Security Headers và RateLimit 429](../evidence/screenshots/06_auth_401_headers_ratelimit_429.png)

### Lệnh thực thi lại bước này
```bash
CA="/opt/final-project/traefik/certs/rootCA.pem"
# 1. Redirect HTTP -> HTTPS (301)
curl -s -o /dev/null -w '%{http_code}\n' http://whoami.lab.test/

# 2. BasicAuth 401 (chưa đăng nhập) vs 200 (đăng nhập đúng)
curl -s --cacert $CA -o /dev/null -w '%{http_code}\n' https://traefik.lab.test/dashboard/
curl -s --cacert $CA -u 'admin:TraefikAdmin2026' -o /dev/null -w '%{http_code}\n' https://traefik.lab.test/dashboard/

# 3. Kiểm tra Security Headers
curl -sI --cacert $CA https://whoami.lab.test/ | grep -iE "^(HTTP|Strict-Transport|X-Frame|X-Content|X-Xss|Referrer-Policy)"

# 4. Bắn 20 request liên tiếp kích hoạt RateLimit 429
for i in $(seq 1 20); do printf "%s " "$(curl -s --cacert $CA -o /dev/null -w '%{http_code}' https://whoami.lab.test/)"; done; echo ""
```

### Giải thích kỹ nội dung demo
* **HTTP `301`:** Mọi truy cập HTTP cổng 80 đều bị EntryPoint `web` đẩy vĩnh viễn sang HTTPS cổng 443.
* **BasicAuth `401` → `200`:** Cả Traefik Dashboard và Adminer đều chặn ngay ở lớp Proxy (chưa vào tới container đích) nếu thiếu thông tin đăng nhập hợp lệ. Nhóm dùng `usersFile` thay vì nhét hash bcrypt vào `.env` để tránh lỗi nội suy ký tự `$`.
* **Security Headers:** Đầy đủ `Strict-Transport-Security` (HSTS 1 năm), `X-Frame-Options: DENY` (chống Clickjacking), `X-Content-Type-Options: nosniff`, `X-XSS-Protection`, `Referrer-Policy`.
* **RateLimit 2 mức thông minh:** `whoami` áp dụng `strict-ratelimit` (`average: 5, burst: 5, period: 10s`), nên khi gửi dồn dập 20 request, 4 request đầu trả `200`, các request sau bị bóp băng thông trả về **`429 Too Many Requests`**. Trong khi đó WordPress dùng `wp-ratelimit` (`average: 100, burst: 200`) để trang `/wp-admin` tải nhiều JS/CSS không bị lỗi.

---

## Bước 7: Kiểm chứng Cô lập Mạng & Quét Port Bằng Nmap (TC-09, TC-10)

![Cô lập mạng backend-internal và quét cổng Nmap](../evidence/screenshots/07_network_isolation_nmap.png)

### Lệnh thực thi lại bước này
```bash
# TC-09: Đứng từ container trong mạng proxy-public thử chạm tới mariadb:3306
timeout 10 docker run --rm --network proxy-public alpine:3.20 sh -c "nc -zv -w 2 mariadb 3306"

# TC-10: Quét port 1-10000 từ bên ngoài vào IP máy chủ VM
nmap -T4 -Pn --max-retries 1 -p 1-10000 $(hostname -I | awk '{print $1}')
```

### Giải thích kỹ nội dung demo
* **TC-09 (Network Isolation):** Thử khởi chạy 1 container `alpine` nằm trong mạng `proxy-public` (cùng mạng với các web app) và dùng `nc` kết nối sang `mariadb:3306`. Kết quả **thất bại hoàn toàn** vì `mariadb` nằm riêng trong mạng `backend-internal` (`internal: true`) — chứng minh nếu 1 container web công khai như `whoami` bị chiếm quyền, hacker cũng không quét được MariaDB.
* **TC-10 (Nmap Port Scan):** Quét 10.000 port đầu tiên trên IP VM `10.0.2.15` cho thấy chỉ mở `22/tcp` (SSH), `80/tcp` (HTTP), `443/tcp` (HTTPS) *(cùng port `25/tcp` của dịch vụ Postfix cài sẵn trên host trước đó)*. **Không có bất kỳ cổng DB hay quản trị Docker nào (`3306`, `8080`, `3001`, `2375`) bị lộ ra ngoài.**

---

## Bước 8: Kiểm chứng Dữ liệu Bền vững với Named Volumes (TC-11)

![Kiểm chứng Named Volumes và persistence sau down/up](../evidence/screenshots/08_persistence_down_up.png)

### Lệnh thực thi lại bước này
```bash
docker volume ls | grep fp_
cd /opt/final-project
docker compose -f docker-compose.yml -f docker-compose.lab.yml down
docker compose -f docker-compose.yml -f docker-compose.lab.yml up -d
# Đợi container healthy rồi kiểm tra lại bài viết
curl -fsS --cacert /opt/final-project/traefik/certs/rootCA.pem https://web.lab.test/ | grep -o "Demo Backup INS3169"
```

### Giải thích kỹ nội dung demo
* Ba named volume (`fp_mariadb_data`, `fp_wordpress_data`, `fp_uptime_kuma_data`) lưu dữ liệu tách rời khỏi vòng đời container.
* Khi chạy `docker compose down` (**không** kèm `-v`), toàn bộ 7 container và 3 mạng Docker bị xóa sạch và tạo mới lại từ đầu bằng `up -d`, nhưng bài viết `"Demo Backup INS3169"` vẫn còn nguyên vẹn — phân biệt rõ với `down -v` (sẽ xóa luôn cả named volumes).

---

## Bước 9: Giám sát Thời gian thực bằng Uptime Kuma v2 — UP → DOWN → UP (TC-14)

![Uptime Kuma All Systems Operational](../evidence/screenshots/09a_uptime_kuma_up.png)

![Uptime Kuma phát hiện Whoami DOWN](../evidence/screenshots/09b_uptime_kuma_down.png)

### Lệnh thực thi lại bước này
```bash
# Mở trình duyệt vào https://status.lab.test/status/lab (thấy cả 5 dịch vụ XANH)
# Tạm dừng container whoami để kiểm chứng cảnh báo sự cố
docker stop whoami
# Chờ ~25 giây để Uptime Kuma kiểm tra lại -> thấy Whoami chuyển ĐỎ (Partially Degraded Service)

# Khởi động lại container whoami để hệ thống phục hồi trạng thái XANH
docker start whoami
```

### Giải thích kỹ nội dung demo
* **Giải quyết 2 bài toán kỹ thuật thực tế trong Docker:**
  1. Container Uptime Kuma bình thường không phân giải được tên miền ảo `*.lab.test` → Nhóm gắn `aliases:` trên `proxy-public` trong `docker-compose.lab.yml` trỏ thẳng các subdomain về Traefik.
  2. Container Node.js mặc định không tin cậy chứng chỉ `mkcert` → Nhóm mount public cert `rootCA.pem` và đặt `NODE_EXTRA_CA_CERTS=/etc/ssl/certs/mkcert-rootCA.pem`. Nhờ vậy Uptime Kuma kiểm tra TLS thật sự (hiển thị chính xác `Cert Exp.: 820 days`) mà không cần bật "Ignore TLS error".
* Kết hợp giám sát lớp ứng dụng (`HTTPS 200` cho WordPress/Whoami, `401` cho Traefik/Adminer) và lớp cơ sở dữ liệu (`MariaDB TCP:3306` qua mạng nội bộ). Khi tắt `whoami`, bảng điều khiển chuyển sang `Partially Degraded Service` và đánh dấu đỏ chỉ sau 1 chu kỳ heartbeat.

---

## Bước 10: Sao lưu Tự động (Cron) & Diễn tập Phục hồi Dữ liệu (TC-12)

![Cron Backup, SHA256SUMS và diễn tập Restore](../evidence/screenshots/10_backup_and_restore.png)

### Lệnh thực thi lại bước này
```bash
# 1. Xem lịch Cron chạy tự động 02:00 sáng hàng ngày
sudo crontab -l

# 2. Chạy sao lưu thủ công (tạo dump DB + nén volume WP & Kuma + SHA256SUMS)
sudo /opt/final-project/scripts/backup.sh

# 3. Giả lập sự cố: xóa bài viết "Demo Backup INS3169" khỏi MariaDB
source /opt/final-project/.env
docker exec -i -e MYSQL_PWD="${MYSQL_PASSWORD}" mariadb mariadb -u "${MYSQL_USER}" "${MYSQL_DATABASE}" \
  -e "DELETE FROM wp_posts WHERE post_title = 'Demo Backup INS3169';"

# 4. Chạy phục hồi (tự động kiểm tra sha256sum -c SHA256SUMS trước khi ghi đè)
sudo /opt/final-project/scripts/restore.sh /opt/final-project/backups/<TIMESTAMP>
```

### Giải thích kỹ nội dung demo
* **`backup.sh` chuẩn vận hành Linux:**
  * Dùng **`flock`** ngăn 2 tiến trình backup chạy chồng chéo.
  * Dump MariaDB bằng **`mariadb-dump --single-transaction`** (tạo snapshot nhất quán không khóa bảng) và truyền mật khẩu qua biến môi trường `MYSQL_PWD` của `docker exec -e` để **không bị lộ mật khẩu trên lệnh `ps aux` của host**.
  * Nén kèm 2 volume `fp_wordpress_data` + `fp_uptime_kuma_data`, sinh file `SHA256SUMS` và tự động dọn bản sao lưu cũ hơn 7 ngày.
* **`restore.sh`:** Luôn chạy `sha256sum -c SHA256SUMS` kiểm tra toàn vẹn trước, hỏi xác nhận `y/N` chống ghi đè nhầm, rồi phục hồi toàn bộ bài viết `"Demo Backup INS3169"` trở lại nguyên vẹn.

---

## Bước 11: Tổng kiểm tra Tự động `healthcheck.sh` & `test.sh` (TC-01..TC-09)

![Chạy healthcheck.sh và test.sh PASS 100%](../evidence/screenshots/11_test_suite_pass.png)

### Lệnh thực thi lại bước này
```bash
cd /opt/final-project
./scripts/healthcheck.sh
./scripts/test.sh
```

### Giải thích kỹ nội dung demo
* Cả hai script đều **tuyệt đối không dùng `curl -k`**, mà dùng `--cacert /opt/final-project/traefik/certs/rootCA.pem` để kiểm chứng bảo mật TLS thực sự.
* `healthcheck.sh` xác nhận trạng thái toàn bộ container, mã HTTP kỳ vọng (`200`, `401`, `302`) và ngày hết hạn chứng chỉ (`Mar 13 11:17:39 2029 GMT`).
* `test.sh` chạy tự động và ghi toàn bộ log kết quả `PASS=8 | FAIL=0` ra file thật trong `evidence/logs/test_run_*.log`.

---

## Bước 12: Khởi động lại VM (Reboot Recovery — TC-13)

![Kiểm chứng tự phục hồi sau reboot VM](../evidence/screenshots/12_reboot_recovery.png)

### Lệnh thực thi lại bước này
```bash
# Khởi động lại máy ảo (hoặc reset VM)
sudo reboot

# Sau khi máy khởi động lại (~30s), SSH vào kiểm tra uptime và docker compose ps:
uptime
cd /opt/final-project
docker compose -f docker-compose.yml -f docker-compose.lab.yml ps --format "table {{.Name}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"
```

### Giải thích kỹ nội dung demo
* Nhờ `systemctl enable docker` kết hợp chính sách `restart: unless-stopped` và `depends_on: condition: service_healthy`, ngay sau khi Ubuntu VM khởi động lại (`uptime 1 min`), toàn bộ 7 container tự động bật lên theo đúng thứ tự (`socket-proxy` & `mariadb` trước → `traefik`, `wordpress`, `adminer` sau) và hoạt động ổn định mà không cần thao tác thủ công.
