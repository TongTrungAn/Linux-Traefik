# Hướng dẫn Triển khai Chi tiết trên Ubuntu Server 26.04 LTS

> **Lưu ý:** Toàn bộ thao tác dưới đây tuân thủ định dạng xuống dòng `LF`. Nếu chỉnh sửa file trên Windows, hãy đảm bảo trình soạn thảo để chế độ `LF` (không dùng `CRLF`).  
> Các vị trí đánh dấu `[ẢNH n: ...]` là điểm nhóm **bắt buộc chụp màn hình** để đưa vào Báo cáo & Slide.

---

## Bước 1: Chuẩn bị VM Ubuntu 26.04 LTS & Kết nối SSH an toàn (Thành viên A)

1. Tạo VM VirtualBox/VMware: **2 vCPU, 4 GB RAM, 30 GB đĩa**, cài Ubuntu Server 26.04 LTS với user sudo riêng (ví dụ `devops`), bật OpenSSH Server khi cài.
2. Trên máy thật (Windows/macOS), tạo SSH key (nếu chưa có) và chép public key lên VM:
   ```bash
   ssh-keygen -t ed25519
   # Chép nội dung ~/.ssh/id_ed25519.pub vào ~/.ssh/authorized_keys trên VM (chmod 600)
   ```
3. Đăng nhập SSH vào VM và kiểm tra hệ điều hành:
   ```bash
   lsb_release -a
   ```
   - **Kết quả mong đợi:** Hiển thị Ubuntu 26.04 LTS.

---

## Bước 2: Chạy Script Setup Host & Tường lửa UFW (Thành viên A)

1. Chép thư mục `final-project/` lên `/opt/final-project` trên VM (dùng `scp` hoặc `git clone`).
2. Cấp quyền thực thi cho toàn bộ script và kiểm tra không có lỗi CRLF:
   ```bash
   cd /opt/final-project
   chmod +x scripts/*.sh
   sed -i 's/\r$//' scripts/*.sh traefik/*.yml traefik/dynamic/*.yml .env.example
   ```
3. Chạy `setup.sh` để cài Docker Engine, công cụ bổ trợ, bật `unattended-upgrades`, mở UFW (OpenSSH, 80, 443) và tạo `acme.json` quyền `600`:
   ```bash
   sudo ./scripts/setup.sh
   ```
   - **Kiểm tra:**
     ```bash
     docker --version && docker compose version
     sudo ufw status verbose
     ls -la traefik/acme.json
     ```
   - **Chụp bằng chứng:** `[ẢNH 1: Kết quả lệnh docker --version, docker compose version và sudo ufw status verbose]`

---

## Bước 3: Tạo Chứng chỉ SSL với `mkcert` cho Môi trường Lab (Thành viên A)

> Thực hiện bước tạo CA trên **máy thật (nơi chạy trình duyệt)** để trình duyệt tự động tin cậy chứng chỉ.

1. Trên **máy thật (Windows/macOS)**:
   ```bash
   # Cài đặt mkcert (Windows: choco install mkcert hoặc winget install FiloSottile.mkcert)
   mkcert -install
   mkcert -cert-file lab.test+wildcard.pem -key-file lab.test+wildcard-key.pem "lab.test" "*.lab.test"
   ```
2. Tìm vị trí `rootCA.pem` trên máy thật:
   ```bash
   mkcert -CAROOT
   ```
3. Chép **CHỈ 3 FILE** sau lên `/opt/final-project/traefik/certs/` trên VM:
   - `lab.test+wildcard.pem`
   - `lab.test+wildcard-key.pem`
   - `rootCA.pem` *(chỉ là public cert để Uptime Kuma & curl trên VM tin cậy)*
   > **CẢNH BÁO:** Tuyệt đối **KHÔNG** chép `rootCA-key.pem` lên VM!
4. Trên VM, thiết lập quyền an toàn cho thư mục certs:
   ```bash
   chmod 600 /opt/final-project/traefik/certs/lab.test+wildcard-key.pem
   chmod 644 /opt/final-project/traefik/certs/lab.test+wildcard.pem /opt/final-project/traefik/certs/rootCA.pem
   ```
5. Cấu hình phân giải tên miền `*.lab.test` trỏ về IP của VM trên **máy thật** (file `C:\Windows\System32\drivers\etc\hosts` trên Windows hoặc `/etc/hosts` trên Linux/macOS):
   ```text
   <IP_CUA_VM>  traefik.lab.test web.lab.test db.lab.test whoami.lab.test status.lab.test
   ```
   *(Nếu test `curl` trực tiếp trên VM, thêm dòng tương tự vào `/etc/hosts` của VM trỏ về `127.0.0.1`)*
   - **Chụp bằng chứng:** `[ẢNH 2: Lệnh mkcert tạo cert và nội dung file hosts]`

---

## Bước 4: Cấu hình `.env` & File `htpasswd` (Thành viên B)

1. Tạo file `.env` từ mẫu:
   ```bash
   cd /opt/final-project
   cp .env.example .env
   chmod 600 .env
   nano .env
   ```
   *Đổi `MYSQL_ROOT_PASSWORD` và `MYSQL_PASSWORD` thành chuỗi ngẫu nhiên mạnh (tránh ký tự `$` nếu không escape).*
2. Tạo file mật khẩu BasicAuth bằng `htpasswd` (lưu vào `traefik/users/`, không nhét vào `.env`):
   ```bash
   htpasswd -nbB admin 'MatKhauManhDashboard123!' > traefik/users/dashboard.htpasswd
   htpasswd -nbB dbadmin 'MatKhauManhAdminer123!' > traefik/users/adminer.htpasswd
   chmod 640 traefik/users/*.htpasswd
   ```

---

## Bước 5: Kiểm tra tĩnh & Khởi chạy Stack (Thành viên A & B)

1. Kiểm tra cú pháp Compose trước khi chạy:
   ```bash
   docker compose -f docker-compose.yml -f docker-compose.lab.yml config -q
   ```
   - **Kết quả mong đợi:** Không in ra lỗi gì (exit code 0).
2. Kéo image và khởi chạy hệ thống ở chế độ nền:
   ```bash
   docker compose -f docker-compose.yml -f docker-compose.lab.yml pull
   docker compose -f docker-compose.yml -f docker-compose.lab.yml up -d
   ```
3. Kiểm tra trạng thái container (đợi khoảng 30 giây cho MariaDB & WordPress `healthy`):
   ```bash
   docker compose ps
   ```
   - **Chụp bằng chứng:** `[ẢNH 3: Đầu ra docker compose ps hiển thị tất cả container Up / healthy]`
4. Mở trình duyệt trên máy thật:
   - Truy cập `https://traefik.lab.test` → Đăng nhập user `admin` → `[ẢNH 4: Giao diện Traefik Dashboard hiển thị HTTP Routers & Services]`
   - Truy cập `https://web.lab.test` → Hoàn tất cài đặt WordPress 5 phút đầu tiên → `[ẢNH 5: Trình duyệt hiển thị WordPress kèm biểu tượng khóa SSL hợp lệ]`
   - Truy cập `https://db.lab.test` → Đăng nhập BasicAuth (`dbadmin`) rồi đăng nhập Adminer bằng `wp_app_user` (server `mariadb`).

---

## Bước 6: Thiết lập Uptime Kuma & Cron Backup (Thành viên C)

1. Mở `https://status.lab.test`, tạo tài khoản quản trị Uptime Kuma.
2. Thêm các Monitor sau vào Uptime Kuma:
   - **HTTPS:** `https://web.lab.test`, `https://whoami.lab.test`, `https://traefik.lab.test` (chấp nhận status 401 cho traefik), `https://db.lab.test` (chấp nhận status 401). *(Không cần bật "Ignore TLS/SSL error" vì container đã tin cậy `rootCA.pem` qua `NODE_EXTRA_CA_CERTS`!)*.
   - **TCP Port:** Host `mariadb`, Port `3306`.
   - **Chụp bằng chứng:** `[ẢNH 9: Dashboard Uptime Kuma hiển thị toàn bộ service màu xanh UP]`
3. Gắn `backup.sh` vào Cronjob của root (chạy 02:00 sáng mỗi ngày):
   ```bash
   sudo crontab -e
   # Thêm dòng sau (dùng đường dẫn tuyệt đối):
   0 2 * * * /opt/final-project/scripts/backup.sh >> /opt/final-project/backups/cron.log 2>&1
   ```
4. Chạy thử nghiệm `backup.sh`, `healthcheck.sh` và `test.sh`:
   ```bash
   ./scripts/healthcheck.sh
   ./scripts/backup.sh
   ./scripts/test.sh
   ```
   - **Chụp bằng chứng:** `[ẢNH 10: Kết quả chạy backup.sh + file trong backups/]`, `[ẢNH 11: Kết quả test.sh PASS toàn bộ]`, `[ẢNH 12: Giao diện WordPress trước và sau khi diễn tập restore.sh]`.

---

## Bước 7: Xử lý các lỗi thường gặp (Troubleshooting)

| Lỗi gặp phải | Nguyên nhân gốc rễ | Cách kiểm tra & Khắc phục |
|---|---|---|
| **1. `404 page not found` từ Traefik** | Container chưa có label `traefik.enable=true`, sai tên `Host(...)`, hoặc router/entrypoint không khớp. | Chạy `docker compose logs traefik \| grep -i error` và xem tab Routers trên Dashboard. Kiểm tra `.env` biến `DOMAIN`. |
| **2. `502 Bad Gateway`** | Container đích đang khởi động/crash, hoặc khai báo sai `loadbalancer.server.port` (VD: Adminer là 8080, Kuma là 3001). | Chạy `docker compose ps` xem container đích có bị restart không; kiểm tra log container đích bằng `docker compose logs <service>`. |
| **3. `504 Gateway Timeout`** | Service nối 2 mạng (`proxy-public` và `backend-internal`) nhưng thiếu `traefik.docker.network=proxy-public`, khiến Traefik gọi nhầm IP mạng internal. | Đảm bảo cả `providers.docker.network` trong `traefik.lab.yml` và label `traefik.docker.network=proxy-public` đều đặt đúng. |
| **4. Cảnh báo chứng chỉ không an toàn trên trình duyệt** | Quên chạy `mkcert -install` trên máy thật, hoặc `tls.yml` trỏ sai tên file `.pem`. | Kiểm tra `ls -la traefik/certs/` và xem log Traefik xem có load được `tls.yml` không. |
| **5. `client version ... is too old` từ Docker provider** | Dùng image Traefik cũ (< 3.6.1) với Docker Engine 29+ (API ≥ 1.44). | Đã khắc phục bằng cách pin `traefik:v3.8.2`. Kiểm tra bằng `docker version`. |
| **6. Lỗi quyền Docker socket / không đọc được container** | `socket-proxy` chưa chạy hoặc chặn biến môi trường `CONTAINERS=1`. | Kiểm tra `docker compose logs socket-proxy` và đảm bảo Traefik `depends_on: socket-proxy: condition: service_healthy`. |
| **7. WordPress báo `Error establishing a database connection`** | MariaDB chưa khởi tạo xong mà WordPress đã kết nối, hoặc sai `MYSQL_USER`/`MYSQL_PASSWORD` trong `.env`. | Kiểm tra `docker inspect -f '{{.State.Health.Status}}' mariadb` và đối chiếu `.env` với biến `WORDPRESS_DB_*`. |
| **8. Script `.sh` báo `bad interpreter: /bin/bash^M`** | File bị lưu theo định dạng CRLF của Windows. | Chạy `sed -i 's/\r$//' scripts/*.sh` trên VM và đảm bảo `.gitattributes` có `eol=lf`. |
