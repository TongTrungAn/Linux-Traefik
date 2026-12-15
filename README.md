# INS3169 Final Project — Linux System with Traefik Reverse Proxy

Đồ án cuối kỳ môn **INS3169 – Linux and Open Source Software** (Topic 5).

## Kiến trúc tổng quan
- **Hệ điều hành:** Ubuntu Server 26.04 LTS
- **Reverse Proxy:** Traefik `v3.8.2` (qua `tecnativa/docker-socket-proxy:lts`, không mount trực tiếp `docker.sock`)
- **Dịch vụ Web:** WordPress `7.2.0-php8.3-apache` (`web.lab.test`), Adminer `5.5.1` (`db.lab.test`), Whoami `v1.11.0` (`whoami.lab.test`), Traefik Dashboard (`traefik.lab.test`)
- **Database:** MariaDB `11.8` (cô lập hoàn toàn trong mạng `backend-internal`, không mở port ra host)
- **Mở rộng (Creativity):** Uptime Kuma `2.5.13-slim` (`status.lab.test`) + Bộ script Bash tự động Backup/Restore/Healthcheck/Test + Tài liệu Demo Walkthrough (`docs/09_DEMO_EXECUTION_WALKTHROUGH.md`)

## Cấu trúc thư mục
```text
final-project/
├── docker-compose.yml          # Stack gốc dùng chung
├── docker-compose.lab.yml      # Override cho VM local (lab.test + mkcert)
├── docker-compose.prod.yml     # Override cho VPS thật (Let's Encrypt)
├── .env.example                # Mẫu biến môi trường (copy thành .env)
├── traefik/
│   ├── traefik.lab.yml         # Static config cho Lab
│   ├── traefik.prod.yml        # Static config cho Production
│   └── dynamic/                # Dynamic config (middlewares.yml, tls.yml)
├── scripts/                    # setup.sh, backup.sh, restore.sh, healthcheck.sh, test.sh, demo.sh
├── docs/                       # Toàn bộ tài liệu, hướng dẫn, slide, demo, Q&A
└── evidence/                   # Chứa ảnh chụp màn hình & log chạy thật trên VM
```

## Khởi chạy nhanh (Chế độ Lab)
Xem hướng dẫn chi tiết từng bước tại [`docs/02_DEPLOYMENT_GUIDE.md`](docs/02_DEPLOYMENT_GUIDE.md).
```bash
cp .env.example .env
# Sửa mật khẩu trong .env và tạo file users bằng htpasswd (xem hướng dẫn)
docker compose -f docker-compose.yml -f docker-compose.lab.yml up -d
```

## Chạy Demo Trực tiếp
Xem kịch bản 6 phút tại [`docs/06_DEMO_SCRIPT.md`](docs/06_DEMO_SCRIPT.md) hoặc chạy trực tiếp trợ lý demo trên VM:
```bash
chmod +x scripts/demo.sh
./scripts/demo.sh                 # Chế độ thuyết trình tương tác (dừng chờ Enter từng bước)
./scripts/demo.sh --dry-run       # In trước toàn bộ lời thoại & lệnh (không thực thi)
./scripts/demo.sh --step 3        # Chạy riêng Bước 3 (Bảo mật & Cô lập mạng)
./scripts/demo.sh --auto          # Chạy liên tục tự động (bỏ qua downtime Uptime Kuma)
```
