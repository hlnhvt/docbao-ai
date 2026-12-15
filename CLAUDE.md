# Đọc Báo AI (web)

Web app tĩnh (Vite + Tailwind + JS thuần, localStorage) đọc điểm tin AI mỗi ngày bằng tiếng Việt.
Nội dung là các file JSON trong `public/data/issues/`, do Claude biên tập.
Tác vụ "DocBaoAI daily" của Windows Task Scheduler chạy `scripts/daily.ps1` lúc 6:00 sáng mỗi ngày (chạy lại lúc 9:00,
13:00, 19:00 nếu chưa có số): xoá số cũ, gọi `claude -p` (Sonnet) làm số mới theo `scripts/daily-prompt.md`
(claude.exe hỏng, thiếu hoặc quá cũ thì tự cài lại bằng npm, kiểm tra `--version`, rồi thử lại một lần),
rồi nếu kiểm tra đạt thì commit riêng `public/data` và `data` và push `main`. Không làm được số thì hiện thông báo Windows.
Log ở `work/logs/`. Quyền của Claude chạy nền ở `scripts/daily-settings.json` (luật đường dẫn phải viết `Edit(...)`, không `Write(...)`).
`daily.ps1` phải lưu UTF-8 có BOM (PowerShell 5.1).
Vercel tự build và triển khai. Cũng có thể làm số bằng tay khi người dùng yêu cầu.

## Quy trình mỗi ngày ("làm số hôm nay", "cập nhật tin")

1. `npm run collect` (mặc định 36 giờ gần nhất; thêm `-- --hours 48` nếu số trước đã cách hơn một ngày).
   Kết quả: `work/candidates-<ngày>.json`, `work/published-recent.txt` (tiêu đề 7 ngày qua) và danh sách in ra theo nhóm, có điểm.
   Bài đã đăng (cùng url, luồng HN hoặc mã arXiv) bị ẩn tự động. Dòng có `≈ĐÃ ĐĂNG?` là tiêu đề gần giống bài cũ: kiểm tra kỹ.
2. Chọn **30 đến 40 bài**, cân đối các nhóm: research, lab, newsletter, press, community.
   Không đủ bài tốt thì mở rộng: `--hours 48`, `--hn-min 50`, `--arxiv "agent,reasoning,benchmark"`. Không độn bài kém để đủ số.
   Ưu tiên: mô hình hoặc sản phẩm lớn, bài có mặt ở nhiều nguồn, HN nhiều điểm, paper HF nhiều upvote, phân tích sâu.
   Bỏ: tin quảng cáo, sự kiện, gọi vốn nhỏ, chuyện lặt vặt về sản phẩm tiêu dùng, bài trùng chủ đề.
   **Không trùng nội dung**: mỗi sự kiện chỉ một bài, kể cả khi nhiều nguồn cùng đưa (chọn nguồn đầy đủ nhất,
   nguồn khác chỉ nhắc trong thân bài). Đối chiếu với `work/published-recent.txt`: sự kiện đã đăng thì bỏ,
   trừ khi có diễn biến mới thật sự (khi đó tiêu đề và tóm tắt phải nói rõ diễn biến mới).
   Rồi chọn thêm **15 chủ đề "Tìm hiểu sâu"** (mục dưới), ngoài 30-40 bài tin.
3. `npm run text -- <url> <url> ...` để lấy toàn văn vào `work/text/`. Đọc từng file trước khi viết.
   Paper Hugging Face: abstract đã có trong file candidates. Trang chặn tải (Ars Technica) thì thử WebFetch;
   không đọc được nguồn thì **bỏ bài**, không viết dựa trên tiêu đề.
4. Viết `public/data/issues/<YYYY-MM-DD>.json` (ngày giờ Việt Nam) theo mẫu dưới. Số nhiều bài thì viết từng phần
   (mảng JSON khoảng 10 bài) vào `work/drafts/`, rồi `npm run assemble -- <ngày> work/drafts/*.json` để ghép;
   sau đó điền `title`, `intro` và đặt `hot`.
5. `npm run build`, sửa lỗi nếu có. Bước này xoá số cũ, kiểm tra JSON, chặn bài trùng và dựng lại `public/data/index.json`.
   Cảnh báo "tiêu đề gần giống" không chặn build nhưng phải xem và xử lý.
6. Commit `content: điểm tin <ngày>` và `git push`. Vercel tự triển khai.

## Văn phong

- Tiếng Việt dễ hiểu, súc tích. Câu ngắn, một ý một câu. Không sáo rỗng, không giật tít.
- **Tóm lược và biên tập lại bằng lời của mình, không dịch nguyên văn cả bài** (trang công khai, bài gốc có bản quyền).
  Trích dẫn trực tiếp chỉ vài chữ, đặt trong “ ”, ghi rõ ai nói.
- Giữ thuật ngữ tiếng Anh thông dụng (agent, benchmark, token, fine-tune...) và giải thích trong `glossary`.
- Đúng số liệu, tên riêng, tên mô hình như nguồn. Không thêm điều nguồn không nói.
- Số liệu do công ty tự công bố: thêm dòng `> Các số liệu ... do X tự công bố.`
  Tin cáo buộc hình sự: ghi rõ là cáo buộc. Bài Reddit/HN: ghi là chia sẻ của người dùng, chưa kiểm chứng.
- Nhận định riêng của người biên tập phải mở đầu bằng “Gợi ý của người biên tập:”.

## Bài "Tìm hiểu sâu" (`group: "explain"`)

Mỗi số có **15 bài** giới thiệu chi tiết một công nghệ mới, một repo mới, hoặc một kỹ thuật vừa xuất hiện trong ngày,
thuộc lĩnh vực IT nói chung (không chỉ AI). Tab "Tìm hiểu sâu" trên web. App Android (D:\DocBao, từ 3.4) đọc tiêu đề
và tóm tắt của chúng trong "Nghe tin nổi bật", sau các tin `hot`, và hiện khối mã ở màn hình đọc (`DocBaoAi.kt`).

- **Chọn chủ đề**: nhóm `tech` của collect (repo GitHub mới nhiều sao, tin công nghệ HN), repo đi kèm paper HF (`github`),
  công cụ, thư viện, giao thức, mô hình mới trong các nhóm khác. Ưu tiên thứ người làm IT dùng được hoặc cần hiểu.
  Bỏ: repo chỉ là danh sách link (awesome-*), repo mẫu, repo quảng cáo, repo chưa có README rõ ràng, repo có dấu hiệu
  thổi sao (nhiều sao nhưng không có mã thật, tài khoản mới), bot kiếm tiền/trading/crypto, công cụ gỡ kiểm duyệt,
  vượt bản quyền, tấn công hoặc phần mềm độc hại.
  Không lặp chủ đề đã có trong `work/published-recent.txt`. Một chủ đề đã có bài tin trong số này thì chỉ viết một
  trong hai: bài tìm hiểu sâu thay cho bài tin (cùng `url` sẽ bị chặn trùng).
- **Nguồn**: `npm run text -- <url>` với trang repo GitHub (lấy README), trang tài liệu, blog giới thiệu, paper.
  Chỉ viết điều nguồn nói. Không bịa lệnh cài đặt, tên hàm, cờ dòng lệnh, số liệu hiệu năng: chỉ dùng khi có trong nguồn.
- **Văn phong khoa học, dễ hiểu**: viết cho kỹ sư IT chưa biết công nghệ này. Đi từ vấn đề tới giải pháp.
  Mỗi khái niệm mới giải thích ngay lần đầu xuất hiện, kèm phép so sánh đời thường khi khó hình dung.
  Phân biệt rõ điều tác giả tuyên bố và điều đã được kiểm chứng.
- **Cấu trúc `body`** (ít nhất 8 khối, thường 12-20; khoảng 5-8 phút đọc, `readMinutes` ghi đúng):
  `## Vấn đề cần giải quyết`, `## Cách hoạt động`, `## Ví dụ`, `## So với cách làm cũ / công cụ tương tự`,
  `## Khi nào nên dùng, hạn chế`, `## Bắt đầu thử` (nếu nguồn có hướng dẫn). Có thể đổi tên mục cho hợp chủ đề.
- **Ví dụ**: khi giúp hiểu nhanh hơn thì thêm ví dụ: tình huống cụ thể, hoặc đoạn mã ngắn lấy hoặc rút gọn từ nguồn.
  Đoạn mã là **một phần tử** của `body`: `"```python\nimport x\nx.run()\n```"` (mở bằng ```` ```ngôn-ngữ ````, đóng bằng ```` ``` ````,
  xuống dòng bằng `\n`). Tối đa khoảng 15 dòng. Mã được hiển thị, không được đọc to: đoạn văn ngay trước phải nói đoạn mã làm gì.
- **`glossary` bắt buộc, ít nhất 3 thuật ngữ** (thường 4-8): thuật ngữ chuyên môn trong bài, giải thích 1-2 câu dễ hiểu.
- `source` là nơi công bố (GitHub, blog dự án...), `url` là trang gốc (trang repo). `hot: false`.
  `points` là số sao GitHub hoặc điểm HN nếu có. `tags` gồm lĩnh vực (ví dụ `database`, `security`, `rust`).
- Đặt 15 bài explain **sau các bài tin** trong file. `npm run build` cảnh báo khi số hôm nay có ít hơn 15 bài,
  báo lỗi khi bài explain thiếu thuật ngữ hoặc quá ngắn. Thiếu chủ đề tốt thì mở rộng `--gh-days 14`, `--hn-min 50`;
  vẫn thiếu thì đăng số bài đạt chuẩn, không độn.

## Mẫu một bài

```json
{
  "id": "chu-thuong-va-gach-noi",
  "group": "research | lab | newsletter | press | community | explain",
  "source": "Tên nguồn",
  "url": "https://bai-goc",
  "discussionUrl": "https://news.ycombinator.com/item?id=... (tuỳ chọn)",
  "pdfUrl": "https://arxiv.org/pdf/... (tuỳ chọn)",
  "points": 0,
  "comments": 0,
  "publishedAt": "2026-10-14T08:00:00Z",
  "hot": true,
  "readMinutes": 3,
  "tags": ["..."],
  "titleEn": "Tiêu đề gốc",
  "titleVi": "Tiêu đề tiếng Việt, nói rõ chuyện gì",
  "summary": "2-3 câu.",
  "keyPoints": ["3-5 ý, mỗi ý một câu"],
  "body": ["Đoạn văn", "## Tiêu đề phụ", "- Gạch đầu dòng", "> Ghi chú"],
  "glossary": [{ "term": "...", "explain": "..." }]
}
```

- `points` chỉ ghi khi chính nguồn có điểm (HN points, HF upvotes). `comments` có thể lấy từ luồng thảo luận HN.
- `hot: true` cho 6 đến 10 bài nổi bật nhất; tab "Nổi bật" và "Nghe điểm tin" dùng các bài này.
- Thứ tự bài trong file là thứ tự hiển thị ở tab "Tất cả".
- Số báo có `date`, `title` (một dòng nêu tin chính), `intro` (2-3 câu tổng quan), `articles`.

## Bản tiếng Anh (`en`) cho app song ngữ

App Android Đọc Báo có chế độ xem bài AI song ngữ / chỉ tiếng Anh / chỉ tiếng Việt. Mỗi bài có thể có trường `en`:
`{ "title", "summary", "keyPoints": [...], "body": [...], "glossary": [{ "term", "explain" }] }`, dịch từ bản tiếng Việt.

- `body`, `keyPoints`, `glossary` cùng số phần tử và thứ tự với bản tiếng Việt (app ghép từng đoạn); giữ dấu `## `, `- `, `> `;
  đoạn mã chép nguyên văn. Kiểm tra trong scripts/english.mjs (publish báo lỗi nếu `en` lệch).
- Không viết `en` khi làm số. Sau khi số qua kiểm tra, scripts/daily.ps1 chạy lượt riêng theo scripts/translate-prompt.md
  (quyền hẹp trong scripts/translate-settings.json): subagent viết work/drafts/en-*.json, rồi
  `npm run merge-en -- <ngày> work/drafts/en-*.json` chỉ ghép bài đúng. `npm run merge-en -- <ngày> --missing` liệt kê bài còn thiếu.
- Bài không có `en` vẫn hợp lệ: app tự dịch bằng máy trên điện thoại.

## Chuyên đề (series)

- Loạt bài chuyên sâu tự biên soạn, nằm ở `public/data/series/<slug>.json` (`slug`, `title`, `intro`, `updated`,
  `articles` theo thứ tự đọc). Mỗi bài như mẫu trên nhưng không cần `url`, `group`, `source`, `publishedAt`;
  có thêm `order` và `part` (tên phần, dùng để chia nhóm trong mục lục).
- Không bao giờ bị xoá tự động, không tính vào chống trùng tin. `npm run build` kiểm tra và dựng `series/index.json`.
- Web: mục "Chuyên đề" (`#/series`, `#/s/<slug>`, bài ở `#/a/s:<slug>/<id>`). App Android (D:\DocBao, từ 3.1):
  dòng "Chuyên đề" trên màn hình đọc, đọc theo thứ tự series. Đổi định dạng file series thì phải sửa cả `DocBaoAi.kt`.
- Ví dụ về doanh nghiệp thật phải ghi là minh hoạ; không bịa số liệu, nghiên cứu, thông tin nội bộ.

## Luyện thi (ngân hàng câu hỏi)

- `public/data/quiz/<slug>.json`: `series`, `title`, `intro`, `questions`. Quy cách câu hỏi ở `docs/quiz-spec.md`
  (dạng single, multi, truefalse, match, order; `level` 1-3; `scenario` + `context` cho câu tình huống; `explanation`;
  `article` + `section` để dẫn về bài). `npm run build` kiểm tra từng câu và dựng `quiz/index.json`.
- Web: `#/quiz/<slug>` (tổng quan, tiến độ theo bài), `/bank` (duyệt, lọc), `/new` (tạo đề theo điều kiện),
  `/run`, `/result/<id>`. Mã ở `src/quiz.js`. Bài làm, lịch sử và thống kê từng câu lưu ở localStorage (`dbai:quiz:*`).
- Thêm hoặc sửa bài trong series thì phải soạn lại câu hỏi của bài đó cho khớp.

## Kỹ thuật

- `npm run dev`: chạy thử (mở được trên điện thoại cùng mạng). `npm run build`: kiểm tra + build ra `dist/`.
- `scripts/sources.mjs`: danh sách nguồn. Reddit cần User-Agent riêng (đã có), giãn 3 giây giữa hai lần gọi.
- Lưu trữ: số cũ hơn 45 ngày (`KEEP_DAYS` trong `scripts/dedup.mjs`) bị xoá khi build; url và tiêu đề của chúng
  chuyển vào `data/seen.json` (giữ 365 ngày) để vẫn chặn đăng lại. Commit cả việc xoá file lẫn `data/seen.json`.
- arXiv tắt mặc định; dùng `npm run collect -- --arxiv "agent,reasoning"` để lọc theo từ khoá.
- localStorage (khóa `dbai:*`): settings, read, saved, tab. Bài đã lưu giữ bản tóm tắt để vẫn liệt kê được.
