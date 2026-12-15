# Kịch bản Demo Trực tiếp (Mục tiêu: 6 phút | Giới hạn: 5–7 phút)

---

## 1. Checklist Bắt buộc Trước Giờ Demo (Kiểm tra trước 30 phút)

- [ ] **Snapshot VM:** Đã chụp 1 bản Snapshot sạch đang ở trạng thái chạy ổn định trên VirtualBox/VMware.
- [ ] **Offline-ready:** Đã `docker compose pull` toàn bộ 7 images về VM; tắt thử Wi-Fi kiểm tra stack vẫn `up -d` và chạy bình thường khi mất Internet.
- [ ] **Hosts & CA:** Máy laptop trình chiếu đã cấu hình file `hosts` trỏ `*.lab.test` về IP VM và đã chạy `mkcert -install` (mở sẵn trình duyệt ẩn danh hoặc tab sạch không dính cache).
- [ ] **Cửa sổ chuẩn bị sẵn:**
  - Cửa sổ 1: Terminal SSH vào `/opt/final-project` trên VM (cỡ chữ to `16pt+` để giảng viên nhìn rõ).
  - Cửa sổ 2: Trình duyệt mở sẵn tab `status.lab.test` (Uptime Kuma) và 1 tab mới để gõ URL.
- [ ] **Phương án dự phòng:** Đã quay sẵn 1 video màn hình toàn bộ 4 bước demo (lưu ở Desktop) + bộ ảnh trong `evidence/screenshots/`.

---

## 2. Kịch bản Chi tiết Theo Mốc Thời gian (6 Phút)

| Thời gian | Người nói | Lời thoại ngắn gọn | Lệnh / Thao tác trực tiếp | Màn hình mở sẵn | Kết quả mong đợi |
|---|---|---|---|---|---|
| **0:00 – 1:00** *(1 phút)* | **Thành viên A** | "Em xin demo kiến trúc hệ thống đang chạy trên Ubuntu 26.04. Toàn bộ 7 container đều healthy; UFW chỉ mở 22, 80, 443 và chỉ có Traefik publish port." | `docker compose ps`<br>`sudo ufw status` | Terminal SSH | Thấy 7 container `Up (healthy)`, cột `PORTS` chỉ có `traefik` (`80, 443`). |
| **1:00 – 2:30** *(1.5 phút)* | **Thành viên A** | "Em kiểm tra định tuyến subdomain, redirect HTTP sang HTTPS và chứng chỉ SSL hợp lệ do `mkcert` cấp, không dùng `curl -k`." | `curl -sI http://whoami.lab.test/`<br>Mở trình duyệt vào `https://web.lab.test` (click vào biểu tượng khóa SSL). | Terminal + Trình duyệt | `curl` trả `301` → `https://`; trình duyệt hiện WordPress với khóa SSL hợp lệ. |
| **2:30 – 4:00** *(1.5 phút)* | **Thành viên B** | "Về bảo mật: Dashboard và Adminer bị chặn 401 nếu chưa đăng nhập; `whoami` bị giới hạn RateLimit trả 429; và mạng ngoài không thể chạm tới MariaDB." | Mở `https://traefik.lab.test` (gõ hủy → 401, sau đó đăng nhập).<br>Chạy `./scripts/test.sh` (hiển thị TC-07, TC-08 `429`, TC-09 chặn DB). | Trình duyệt + Terminal | Dashboard hiện đầy đủ Router; `test.sh` in `[PASS]` cho 401, Headers, 429 và cô lập DB. |
| **4:00 – 5:30** *(1.5 phút)* | **Thành viên C** | "Phần mở rộng gồm giám sát Uptime Kuma và sao lưu/phục hồi. Em thử tắt container `whoami` để Uptime Kuma báo DOWN, bật lại sẽ UP; đồng thời chạy kiểm tra bản backup có SHA256." | `docker stop whoami` (xem Uptime Kuma) → `docker start whoami`.<br>`ls -lh backups/` | Trình duyệt (`status.lab.test`) + Terminal | Uptime Kuma đổi trạng thái `whoami` ĐỎ (DOWN) rồi XANH (UP); thấy file backup `.sql.gz`, `.tar.gz`, `SHA256SUMS`. |
| **5:30 – 6:00** *(0.5 phút)* | **Thành viên C** | "Hệ thống giữ nguyên dữ liệu sau restart/reboot và tự động hóa hoàn toàn. Nhóm em xin kết thúc phần demo và sẵn sàng trả lời câu hỏi của thầy/cô." | Kiểm tra `https://web.lab.test` vẫn còn bài viết mẫu. | Trình duyệt | Tổng kết gọn gàng, đúng giờ (≤ 6 phút). |

---

## 3. Xử lý Sự cố Khi Demo Trực tiếp

1. **Trình duyệt báo lỗi cache hoặc không phân giải được `*.lab.test`:** Chuyển ngay sang lệnh `curl --cacert traefik/certs/rootCA.pem --resolve web.lab.test:443:127.0.0.1 https://web.lab.test/` ngay trên Terminal VM để chứng minh Traefik + SSL vẫn hoạt động hoàn hảo.
2. **Uptime Kuma cập nhật chậm hơn 20–30 giây khi dừng `whoami`:** Trong lúc chờ Uptime Kuma chuyển màu, Thành viên C giải thích nhanh cơ chế `backup.sh` (`flock` + `SHA256SUMS`) để không tạo khoảng lặng.
3. **VM treo nặng hoặc mất mạng LAN với laptop:** Không loay hoay sửa quá 30 giây — bật ngay **video quay sẵn** hoặc mở **ảnh trong `evidence/screenshots/`** và thuyết minh trên bằng chứng đã thu thập.
