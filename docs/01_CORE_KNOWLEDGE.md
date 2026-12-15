# Bản đồ Kiến thức Cốt lõi (Core Knowledge)

Tài liệu này giúp cả 3 thành viên hiểu sâu bản chất từng công nghệ dùng trong đồ án để tự tin trả lời vấn đáp trước giảng viên.

---

## 1. Linux System Administration (Ubuntu Server 26.04 LTS)

### 1.1 `systemd` — Quản lý dịch vụ hệ thống
- **Bản chất:** Hệ thống init (PID 1) khởi chạy và giám sát các daemon nền như `docker.service`, `ssh.service`, `ufw.service`.
- **Áp dụng trong đồ án:**
  - `systemctl enable --now docker` bật Docker ngay lập tức và tự khởi động khi VM reboot (phục vụ TC-13).
  - `journalctl -u docker -n 50` xem log khi Docker Engine gặp sự cố.

### 1.2 Tường lửa `UFW` và Lý do Docker "đi vòng" qua UFW
- **UFW (Uncomplicated Firewall):** Giao diện đơn giản quản lý rule trên `iptables`/`nftables` cho các kết nối đi vào host (chuỗi `INPUT`).
- **Điểm bẫy kinh điển (Rất hay bị hỏi khi vấn đáp):**
  - Khi container dùng `ports: "80:80"`, Docker tạo rule DNAT trong chuỗi **`PREROUTING`** (bảng `nat`) và cho phép đi qua chuỗi **`DOCKER`** trong **`FORWARD`**, **bỏ qua hoàn toàn chuỗi `INPUT` nơi UFW kiểm soát**!
  - Vì vậy, nếu bạn lỡ mở `ports: "3306:3306"` trên MariaDB, dù UFW không mở 3306 thì máy ngoài vẫn quét thấy port 3306!
  - **Cách giải quyết chuẩn trong đồ án:**
    1. Chỉ duy nhất container `traefik` được khai báo `ports:` (80 và 443). MariaDB, WordPress, Adminer, Uptime Kuma **không** dùng `ports:`.
    2. Nếu cần lọc thêm lưu lượng tới container, cấu hình rule trên chain **`DOCKER-USER`** của iptables (chain này chạy trước chain `DOCKER`).
    3. Luôn chạy `ufw allow OpenSSH` **trước** `ufw --force enable` để không tự cắt mất phiên SSH đang thao tác.

### 1.3 Phân quyền File & Rủi ro của nhóm `docker`
- **Phân quyền nhạy cảm:**
  - `chmod 600 traefik/acme.json` và `.env`: Chỉ chủ sở hữu (`root` hoặc user triển khai) được đọc/ghi; Traefik yêu cầu `acme.json` phải có quyền `600` nếu không sẽ từ chối khởi động để bảo vệ private key SSL.
- **Vì sao user thuộc nhóm `docker` tương đương quyền `root`?**
  - Docker daemon chạy dưới quyền `root` và lắng nghe qua `/var/run/docker.sock`. Bất kỳ ai gọi được socket này đều có thể chạy lệnh `docker run -v /:/host alpine chroot /host` để đọc/sửa toàn bộ file hệ thống của host (kể cả `/etc/shadow`).
  - **Giải pháp trong đồ án:** Traefik không mount thẳng `docker.sock` mà đi qua **`socket-proxy`** (`POST=0`, chỉ cho phép đọc metadata container).

### 1.4 `cron` — Tự động hóa định kỳ
- Dùng để chạy `scripts/backup.sh` mỗi ngày (ví dụ `0 2 * * *`).
- **Quy tắc viết script cho Cron:** Phải dùng đường dẫn tuyệt đối (không dựa vào `PATH` ngắn gọn của cron), tự nạp `.env`, và dùng `flock` tránh chạy chồng chéo.

---

## 2. Docker & Network Isolation

### 2.1 Tách 3 mạng Docker (`proxy-public`, `backend-internal`, `socket-internal`)
- `proxy-public`: Nối Traefik với các web app (`wordpress`, `adminer`, `whoami`, `uptime-kuma`).
- `backend-internal` (`internal: true`): Chỉ nối `mariadb` với `wordpress`, `adminer` (và `uptime-kuma` để TCP check port 3306). Cờ `internal: true` ngắt hoàn toàn đường ra Internet của mạng này.
- `socket-internal` (`internal: true`): Chỉ nối `traefik` và `socket-proxy`. Không web app nào chạm được vào Docker API.
- **Tránh lỗi 504 Gateway Timeout:** Khi `wordpress` nối 2 mạng, nó có 2 địa chỉ IP khác nhau. Nếu không khai báo `traefik.docker.network=proxy-public`, Traefik có thể chọn nhầm IP của `backend-internal` (mà Traefik không nối vào mạng này) → dẫn tới timeout `504`.

### 2.2 Named Volumes & `down` vs `down -v`
- `fp_mariadb_data`, `fp_wordpress_data`, `fp_uptime_kuma_data` lưu dữ liệu bền vững trên đĩa host (`/var/lib/docker/volumes/`).
- `docker compose down`: Xóa container và network nhưng **giữ nguyên** named volumes → dữ liệu còn nguyên (TC-11).
- `docker compose down -v`: Xóa luôn cả named volumes → **mất sạch database và bài viết**!

---

## 3. Traefik v3 Reverse Proxy

### 3.1 So sánh Traefik v3 và Nginx Reverse Proxy
| Tiêu chí | Nginx Reverse Proxy | Traefik v3 |
|---|---|---|
| Cách cấu hình | Tĩnh: sửa file `/etc/nginx/conf.d/*.conf` rồi `nginx -s reload` thủ công. | Động (Cloud-native): tự phát hiện container mới qua Docker Labels / Socket Proxy, không cần reload. |
| SSL Let's Encrypt | Phải cài thêm `certbot` và tự viết cron gia hạn. | Tích hợp sẵn ACME client (`certificatesResolvers`), tự cấp và tự gia hạn vào `acme.json`. |
| Dashboard | Không có sẵn (bản miễn phí). | Có sẵn Web Dashboard trực quan xem Router/Middleware/Service theo thời gian thực. |

### 3.2 Bốn thành phần cốt lõi trong hệ thống này
1. **EntryPoints** (`traefik.lab.yml`): Cổng vào mạng của Traefik (`web` ở `:80` redirect 301 sang `websecure` ở `:443`).
2. **Routers** (`labels` trong `docker-compose.yml`): Luật bắt request dựa trên tên miền, ví dụ `Host(\`web.lab.test\`)`.
3. **Middlewares** (`traefik/dynamic/middlewares.yml`): Bộ lọc xử lý trung gian trước khi vào app:
   - `dashboard-auth`, `adminer-auth`: BasicAuth bằng `usersFile`.
   - `adminer-allowlist`: Chỉ cho dải IP mạng lab truy cập `db.lab.test`.
   - `security-headers`: Thêm `X-Frame-Options: DENY`, `HSTS`, `X-Content-Type-Options`.
   - `strict-ratelimit` / `wp-ratelimit`: Chống spam/DoS trả mã `429`.
4. **Services**: Đích chuyển tiếp nội bộ (ví dụ `loadbalancer.server.port=80` cho WordPress, `8080` cho Adminer, `3001` cho Uptime Kuma).

---

## 4. SSL/TLS, ACME & `mkcert`

| Phương thức | Cơ chế xác thực | Khi nào dùng? |
|---|---|---|
| **Let's Encrypt HTTP-01** | CA bên ngoài gọi vào `http://<domain>/.well-known/acme-challenge/...` ở port 80. | Chỉ dùng được khi có **VPS IP Public + Domain thật**. |
| **Let's Encrypt DNS-01** | Traefik tạo bản ghi `TXT` tự động qua API (VD: Cloudflare) để chứng minh sở hữu domain. | Dùng được cho máy ở LAN/private **nếu sở hữu domain thật**. |
| **`mkcert` (Local CA)** | Tự tạo Root CA cài trên máy trình duyệt, ký chứng chỉ wildcard `*.lab.test` cho Traefik. | Dùng cho **VM local (`lab.test`)** không có domain thật. Trình duyệt hiện khóa xanh hợp lệ, không cần `-k`. |

> **Bảo mật khóa CA:** File `rootCA-key.pem` (khóa bí mật của Root CA) **tuyệt đối giữ trên máy thật tạo cert**, không bao giờ chép lên VM hay đưa lên Git. Chỉ chép `lab.test+wildcard.pem`, `lab.test+wildcard-key.pem` và `rootCA.pem` (public cert để Uptime Kuma & `curl` tin cậy).
