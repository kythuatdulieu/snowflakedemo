# Data Pipeline trên Snowflake: Dữ liệu Tài chính

> 📖 **Đọc bài viết phân tích kiến trúc chi tiết bằng Tiếng Việt tại:** [Sổ Tay Kỹ Thuật Dữ Liệu](https://kythuatdulieu.github.io/projects/e2e/snowflakedemo/)
![System Architecture](assets/media/system_architecture.png)

Dự án này mô phỏng một luồng dữ liệu (data pipeline) dành cho dữ liệu tài chính. Hệ thống bao gồm việc thu thập (crawling) dữ liệu từ nhiều nguồn khác nhau, lưu trữ vào Google Cloud Storage (GCP), và đưa vào Snowflake để xử lý và phân tích.

> [!WARNING]
> **Disclaimer:** Nội dung assignment này được tìm hiểu và thực hiện trong thời gian ngắn (2 ngày) nhằm mục đích demo các concept kiến trúc dữ liệu. Giải pháp hiện tại **chưa ở mức Production-ready**.

---

## 1. Giới thiệu Nguồn Dữ liệu

Luồng dữ liệu thu thập từ 4 nguồn chính:

1. **Yahoo Finance - Hàng hóa (Commodities):** `https://finance.yahoo.com/markets/commodities/`
2. **Yahoo Finance - Chỉ số thế giới (World Indices):** `https://finance.yahoo.com/markets/world-indices/`
3. **Yahoo Finance - Tiền tệ (Currencies):** `https://finance.yahoo.com/markets/currencies/`
4. **Investing.com - Lịch Kinh tế (Economic Calendar):** `https://www.investing.com/economic-calendar/`

**Định dạng file & Tần suất:**
- **Tần suất:** Dữ liệu được thu thập mỗi 15 phút.
- **Quy tắc đặt tên:** Các file được thêm hậu tố là timestamp của thời điểm crawl.
- **Định dạng:**
  - `finance.yahoo.com/commodities/*.json`
  - `finance.yahoo.com/currencies/*.json`
  - `finance.yahoo.com/world_indices/*.json`
  - `investing.com/investing_calendar/*.csv`

---

## 2. Cấu trúc Dự án

![Project Structure](assets/media/project_structure.png)

---

## 3. Chi tiết Luồng Dữ liệu (Data Flow)

### 3.1. Lớp Ingestion (Bronze)

Quá trình thu thập dữ liệu (ingestion) hoạt động theo cơ chế hướng sự kiện (event-driven) để đảm bảo độ trễ thấp nhất cho dữ liệu thô.

1. **Tích hợp GCP:** Một Notification Integration (`GCS_PUBSUB_INT`) kết nối Snowflake với GCP Pub/Sub.
2. **Snowpipe:** Khi có file mới được đẩy vào GCS bucket, một thông báo sẽ tự động kích hoạt Snowpipe tương ứng.
3. **Bảng dữ liệu thô (Raw Tables):** Dữ liệu được tải ngay lập tức vào các bảng `RAW_*` (ví dụ: `RAW_YFH_COMMODITIES`).

> **Tại sao lại dùng Snowpipe?** Chúng tôi sử dụng Snowpipe thay vì các tác vụ chạy theo lịch (scheduled task) vì muốn dữ liệu thô có mặt tại lớp Bronze ngay khi vừa được thu thập, không cần phải chờ đến khung giờ chạy batch.

![Bronze Ingestion Flow](assets/media/bronze_ingestion.png)

### 3.2. Chiến lược Điều phối (Orchestration)

Trong khi bước ingestion là event-driven, quá trình biến đổi dữ liệu (transformation) phía sau được quản lý bởi một chuỗi các Snowflake Tasks phức tạp.

**Mô hình "Hàng đợi" (Queue Pattern):** Thay vì xử lý ngay lập tức mọi file ở lớp Silver, chúng tôi triển khai hệ thống Hàng đợi (Queue) để kiểm soát luồng và đảm bảo tính nhất quán của dữ liệu.

1. **Kiểm toán & Đưa vào hàng đợi (Audit & Enqueue):**
   - `TASK_BRONZE_AUDIT`: Chạy định kỳ để phát hiện các dòng mới trong Raw streams, tính toán mã băm (hashes) và ghi log vào `SNAPSHOT_AUDIT`.
   - `TASK_QUEUE_ENQUEUE`: Đẩy các file mới vào bảng `FILE_QUEUE` với trạng thái 'PENDING'.
2. **Xử lý (Processing):**
   - `TASK_QUEUE_START`: Lấy một batch các file 'PENDING' (được giới hạn bởi tham số `SILVER_BATCH_LIMIT` trong config để dễ mở rộng) và chuyển trạng thái thành 'RUNNING'.
3. **Hoàn thành (Completion):**
   - `TASK_QUEUE_COMPLETE`: Chỉ chạy sau khi tất cả các task transformation đã hoàn tất, đánh dấu các file thành 'DONE'.

> **Tại sao lại tiếp cận theo cách này?**
> - **Kiểm soát luồng (Flow Control):** Ngăn chặn hệ thống bị quá tải nếu có hàng ngàn file đến cùng một lúc.
> - **Quản lý trạng thái (State Management):** Đảm bảo rằng dữ liệu lịch sử (`H_*`) và trạng thái mới nhất (`L_*`) được cập nhật một cách có kiểm soát và đảm bảo tính toàn vẹn giao dịch (transactional).

![Orchestration Strategy](assets/media/orchestration_strategy.png)

### 3.3. Lớp Biến đổi (Silver)

Logic biến đổi được chia thành hai loại bảng cho mỗi thực thể (Commodities, FX, Indices, Events):

#### 1. Các View Chuẩn hóa (`VW_*_NORMALIZED`)
Các view này parse dữ liệu thô (JSON/CSV variant) thành các cột có cấu trúc.

**Định dạng dữ liệu thô:**
![Raw Data Format](assets/media/raw_data_format.png)

**Logic của View:**
![View Logic](assets/media/view_logic.png)

**Kết quả:**
![View Result](assets/media/view_result.png)

#### 2. Bảng Lịch sử (`H_*` - History Tables)
- **Vai trò:** Lưu trữ toàn bộ lịch sử thay đổi. Mỗi bản ghi snapshot từ crawler đều được append vào đây.
- **Logic:** Chỉ Insert (Insert-only).

![History Tables](assets/media/history_tables.png)

#### 3. Bảng Trạng thái Hiện tại (`L_*` - Last/Current Tables)
- **Vai trò:** Chỉ lưu trạng thái mới nhất của mỗi symbol/event.
- **Logic:** Sử dụng lệnh `MERGE`. Cập nhật các bản ghi đã tồn tại nếu mã hash thay đổi, hoặc thêm mới nếu chưa có.

![Current State Tables](assets/media/current_state_tables.png)

**Luồng dữ liệu ví dụ:** 
`RAW_JSON` ➔ `RAW_TABLE` ➔ `VW_FX_NORMALIZED` ➔ `TASK_SILVER_FX_HISTORY` (Insert vào `H_FX`) ➔ `TASK_SILVER_FX_LAST` (Merge vào `L_FX`).

### 3.4. Chất lượng Dữ liệu (Data Quality - DQ)

Chất lượng dữ liệu được thực thi thông qua **Data Metric Functions (DMFs)** của Snowflake. Các DMFs này được lên lịch chạy trên các bảng Silver để liên tục theo dõi "sức khỏe" của dữ liệu.

![DQ Application](assets/media/dq_application.png)
![DQ Results](assets/media/dq_results.png)

**Các Metrics được định nghĩa:**
- `COUNT_NULLS`: Kiểm tra các giá trị quan trọng bị thiếu (null).
  ![Count Nulls](assets/media/dq_count_nulls.png)

- `COUNT_NEGATIVE_VALUES`: Đảm bảo giá trị giá cả (prices) hoặc khối lượng (volumes) không bị âm.
  ![Count Negative Values](assets/media/dq_count_negative.png)

- `COUNT_DUPLICATES`: Kiểm tra các vi phạm về tính duy nhất (uniqueness).
  ![Count Duplicates](assets/media/dq_count_duplicates.png)

### 3.5. Khả năng Mở rộng & Linh hoạt (Scalability & Flexibility)

Hệ thống được thiết kế để dễ dàng scale tự động:

- **Tham số hóa (Parameterization):** Các giới hạn batch (`BRONZE_BATCH_LIMIT`, `SILVER_BATCH_LIMIT`) được lưu trữ trong một bảng cấu hình. Điều này cho phép tinh chỉnh hiệu suất mà không cần thay đổi code bên dưới.
  
  ![Scalability Config](assets/media/scalability_config.png)
  ![Scalability Code](assets/media/scalability_code.png)

- **Sự tách biệt (Decoupling):** Quá trình ingestion (Snowpipe) được tách biệt hoàn toàn khỏi logic biến đổi (Tasks), cho phép chúng scale một cách độc lập với nhau.

### 3.6. Lớp Gold: Demo Truy vấn & Insight

Lớp Gold chứa các bảng đã được denormalize (khử chuẩn) và aggregate (tổng hợp), tối ưu cho các công cụ BI và các truy vấn ad-hoc.

![Gold Layer Demo](assets/media/gold_layer_demo.png)
