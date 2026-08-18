# Reflection on Lakehouse Anti-Patterns

Trong 5 Anti-Patterns của Lakehouse, hệ thống dữ liệu của team mình dễ mắc phải lỗi **"Small-Files Problem" (Vấn đề tệp tin nhỏ)** nhất.

Nguyên nhân là do hệ thống phụ thuộc vào việc ingest dữ liệu streaming liên tục từ các sự kiện người dùng và telemetry. Các micro-batches kích hoạt mỗi vài giây giúp đảm bảo độ trễ thấp, nhưng lại tạo ra hàng ngàn tệp Parquet cực nhỏ. Nếu bỏ qua các tác vụ bảo trì định kỳ, số lượng tệp nhỏ tích tụ sẽ gây bùng nổ metadata (metadata bloat) và làm chậm quá trình truy vấn do engine phải mất thời gian scan từng tệp. Đồng thời, chi phí object storage sẽ tăng phi mã do số lượng request `GET` bị đội lên quá lớn.

**Giải pháp khắc phục:**
Cần thiết lập lịch bảo trì tự động (cron job) với các tác vụ bắt buộc:
1. **Compaction:** Chạy `OPTIMIZE` để gom các tệp nhỏ thành tệp kích thước tối ưu (128-512MB).
2. **Clustering:** Dùng `Z-ORDER` gom nhóm dữ liệu liên quan, giúp engine tận dụng min/max stats để skip tệp khi truy vấn.
3. **Dọn dẹp:** Dùng `VACUUM` (hoặc `expire_snapshots`) để xóa các phiên bản cũ và tệp mồ côi (orphan files), giải phóng bộ nhớ.
