# Checklist Nộp bài & Đối chiếu Rubric (`FINAL PROJECT INFORMATION.pdf`)

---

## 1. Đối chiếu Tiêu chí Chấm điểm (Evaluation Rubric — PDF trang 2)

| Tiêu chí | Trọng số | Cách đồ án của nhóm đáp ứng tối đa | Tự đánh giá |
|---|---|---|---|
| **Organization** | **20%** | Cấu trúc thư mục `final-project/` sạch sẽ, tách `lab`/`prod`, phân công rõ ràng 3 thành viên (A, B, C) trong Ma trận yêu cầu & Slide 10. | **Sẵn sàng (20/20%)** |
| **Topic Knowledge** | **20%** | Nắm chắc bản chất UFW vs Docker, Socket Proxy, Traefik v3 (`EntryPoints`/`Routers`/`Middlewares`), `mkcert` vs ACME, Volume persistence (`01_CORE_KNOWLEDGE.md` & `07_QA.md`). | **Sẵn sàng (20/20%)** |
| **Creativity** | **10%** | Vượt mức cơ bản: dùng Docker Socket Proxy (`POST=0`), tách 3 network, Uptime Kuma v2 với `NODE_EXTRA_CA_CERTS`, bộ script `backup`/`restore`/`healthcheck`/`test` chuẩn sản xuất (`flock`, `sha256sum`). | **Sẵn sàng (10/10%)** |
| **Visual Aids** | **15%** | Slide ≤ 10 trang ít chữ, sơ đồ Mermaid thể hiện đúng luồng Docker/UFW, 15 ảnh chụp màn hình sắc nét từ VM thật & trình duyệt thật. | **Đã hoàn tất ảnh thật** |
| **Summary** | **15%** | Slide 9–10 & tài liệu kiểm thử tổng kết đầy đủ 14/14 TC PASS, khó khăn thật gặp phải trên VirtualBox & giải pháp khắc phục *(nhóm hoàn thiện thêm phần Báo cáo riêng nếu nộp)*. | **Đã xong phần tổng kết** |
| **Stage Presence** | **20%** | Đã có kịch bản demo 6 phút (`06_DEMO_SCRIPT.md`), bộ 25 câu hỏi Q&A (`07_QA.md`) và hướng dẫn demo từng bước (`09_DEMO_EXECUTION_WALKTHROUGH.md`). | **Nhóm luyện tập theo kịch bản** |

---

## 2. Điều kiện Đạt (Passing Requirements — PDF trang 2)

- [x] **Đạt ≥ 70% yêu cầu kỹ thuật:** Đã triển khai và kiểm chứng **14/14 Test Cases PASS (100%)** trên VM Ubuntu 26.04.1 LTS thật.
- [ ] **Nộp đúng hạn và có mặt buổi thuyết trình:** Nhóm kiểm tra ngày giờ nộp trên LMS và hoàn thiện file Slide `.pptx` + Báo cáo *(nếu cần)* từ bộ Markdown đã tạo.
- [x] **Có bằng chứng kỹ thuật hợp lệ:**
  - [x] Đủ 15 ảnh chụp màn hình thật trong `evidence/screenshots/`.
  - [x] Có log chạy thật từ `scripts/test.sh`, `healthcheck.sh`, `backup.sh` và `full_drill.log` trong `evidence/logs/`.
  - [ ] Quay thêm 1 video màn hình dự phòng theo checklist ở `docs/06_DEMO_SCRIPT.md`.
- [ ] **Không đạo văn / sao chép giữa các nhóm:** Giữ nguyên nội dung cá nhân hóa `lab.test`, ghi rõ nguồn tài liệu tham khảo và khai báo sử dụng AI theo quy định môn học.

---

## 3. Kiểm tra Bảo mật Trước Khi Nộp / Đẩy Lên Git

- [x] **KHÔNG** có file `.env` thật trong `d:\Linux\final-project\`.
- [x] **KHÔNG** có file `traefik/users/*.htpasswd` trong `d:\Linux\final-project\`.
- [x] **KHÔNG** có `rootCA-key.pem` hay `*-key.pem` trong `d:\Linux\final-project\`.
- [x] **KHÔNG** có `traefik/acme.json` hay thư mục `backups/` trong `d:\Linux\final-project\`.
- [x] Tất cả kết quả kiểm thử trong `00_REQUIREMENTS_MATRIX.md` và `03_ARCHITECTURE_AND_TESTING.md` đều là kết quả chạy thật, không có dữ liệu bịa đặt.
- [ ] Nhóm tập chạy demo theo `06_DEMO_SCRIPT.md` ít nhất **2 lần**, mỗi lần **≤ 6–7 phút**.
