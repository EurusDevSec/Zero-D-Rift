# DRF-110 (P9-T6): teach-back gộp P7–P9 (14/12/2026)

- Một buổi duy nhất sau P9, theo quyết định của owner ngày 10/12. Câu 0 (dự đoán RPO bị bỏ qua ở P8) hỏi đầu tiên.
- Câu hỏi lấy từ §7 của các SPEC: P9 (`.agent/specs/SPEC-P9_OFFICIAL_CAMPAIGN.md`), P8
  (`SPEC-P8_REMEDIATION_RECOVERY_AND_FREEZE.md`) và P7 (`SPEC-P7_COST_OBSERVABILITY_AND_BASELINE.md`).
- Owner trả lời trong chat bằng lời của mình. Claude chép **nguyên văn**, kể cả lỗi gõ, và ghi giờ UTC của câu trả lời.
- Từ 09:34Z, theo yêu cầu của owner ("nói vậy thì tôi không hiểu đâu, tôi không hiểu bối cảnh, phải có gợi ý"),
  mỗi câu được hỏi kèm phần bối cảnh, một ví dụ đời thường và gợi ý. Vì vậy kết quả dưới đây là kết quả **có gợi ý**.
- Ký hiệu kết quả:
  - **đạt**: đúng ngay lần đầu.
  - **đạt khi hỏi lại**: sai hoặc thiếu lần đầu, đúng sau một câu hỏi thêm của Claude.
  - **một phần**: còn sai hoặc còn thiếu sau khi hỏi lại.
  - **chưa đạt**: owner không trả lời được, Claude giải thích.

## 1. P9 (SPEC-P9 §7)

| # | Câu hỏi | Owner (nguyên văn) | Đối chiếu | Kết quả |
|---|---|---|---|---|
| 0 | Snapshot xong lúc 10:00:00, sự cố lúc 10:05:30. RPO bao nhiêu, cái gì quyết định nó? | 13:10Z: "rpo khoảng 5phút 30 sây còn cái quyết định con số đó là snapshot tức là rpo nếu save (snapshot) càng thường xuyên thì khả năng quay lại với phiên bản gần nhất càng dễ" | 5 phút 30 giây; quyết định bởi thời điểm snapshot được dùng để restore. H6 đo được RPO 204,7–417,0 s | đạt |
| 1 | Trial batch 14 timeout vì chờ máy. Có trong mẫu số H3 không? Có trong p95 của H2 không? | 13:15Z: "tôi nghĩ trial này có nằm trong mẫu số H3 vì luật đã chót trước trial bắt đầu mà hỏng vẫn giữ lại không được loại / 2. không tính p95 của H2 vì trial fail do timeout thì không thể tính là p95 vì p95 là phép đo thời gian hoàn thành" | Có trong mẫu số H3, tính là thất bại. Không có trong p95 H2, vì p95 chỉ tính trên các lần thành công | đạt |
| 2 | p95 theo hạng gần nhất cho 18 lần thành công là giá trị thứ mấy? | 13:25Z: "có 18 trial thành công thì p95 là giá trị thứ 17 vì 0.95 x 18 = 17,1 làm tròn lên 17 theo quy tắc dưới năm làm tròn xuống"; hỏi lại với n = 20, 13:40Z: "là 19 vì 0.95 x 20 = 19" | Hạng = ceil(0,95 × n). Với n = 18: ceil(17,1) = **18**, không phải 17; luật là luôn làm tròn **lên**. Với n = 20: 19, owner đúng | đạt khi hỏi lại; chưa tự sửa ca n = 18 |
| 3 | Collector sập nên mất sự kiện kết thúc. Trial đó và cỡ mẫu ra sao? | 13:43Z: "1. khi collector bị crash nên mất sự kiện kế thúc thì trial đó xử lý bằng cái loại bỏ thước đo đó luôn / 2. Không vì ta sẽ chạy bù các trial đảm bảo đú số thí nghiệm" | Trial bị loại với mã `EVIDENCE_PIPELINE_FAILURE` nhưng **vẫn nằm trong ledger**, không bị xoá. Chạy bù để giữ cỡ mẫu đã đăng ký (ví dụ H4 13 và H4 2, bù bằng H4 21 và 22) | đạt; cách nói "loại bỏ" nên là "loại khỏi phân tích, vẫn giữ trong ledger" |
| 4 | Hai trong năm cặp có nhánh tối ưu chạy On-Demand. H5 kết luận được gì, cái gì kích hoạt cặp 6? | 14:02Z: "…ta chỉ có được 3 cặp chạy đúng / 2. để cặp 6 chạy thì nền tảng phải không lấy được máy spot từ đó theo luật đã chốt nó tự fallback sang các cặp dự phòng"; hỏi lại 14:05Z: "1. quy trình thực nghiệm (tôi và bạn) theo luật đã chốt quyết định chạy cặp 6 / 2. chạy hết cặp 8 mà vẫn chỉ có 4 cặp spot thì h5 chưa ra kết luận được vì cần đủ 5 cặp spot" | Chỉ 3 cặp Spot thì chưa kết luận được. Cặp 6 do luật đã chốt kích hoạt, không phải do nền tảng. Hết cặp dự phòng mà dưới 5 cặp Spot thì `INCONCLUSIVE`. Lần đầu owner lẫn fallback của nền tảng (Spot → On-Demand) với cặp dự phòng | đạt khi hỏi lại |
| 5 | Vì sao không được thêm 5 trial RAG khi thấy p95 vừa vượt mục tiêu? | 14:08Z: "không được thêm 5 trial đó bởi vì đó là làm đẹp kết quả khi đã chạy xong trial cho nên ta mới có freeze để chốt 20 mẫu trước khi chạy trial đảm bảo đúng luật không bị bias / người ta sẽ đọc con số chốt trưuóc bởi vì lúc chưa chạy thì chưa chỉnh sửa được gì cả" | Cỡ mẫu chốt trước khi thấy kết quả, theo ver3 §15.2 và bản freeze. Thêm mẫu sau khi xem kết quả là thiên lệch | đạt |
| 6 | Bills ngày 11/12 chưa thấy vào ngày 12/12. Dataset ghi gì cho tới khi có? | 14:16Z: "chi phí ngày 11/12 sẽ ghi là pending ta không thể ghi 0 vì chưa có billing mà cũng không thể ghi số ước tính như thể là sự thật" | Ghi `PENDING`; không ghi 0; không ghi số ước tính như số thật (COST_MEASUREMENT) | đạt |
| 7 | H4 đạt với chu kỳ kiểm tra 60 s. Viết một câu mà người phản biện không thể gọi là gây hiểu nhầm | 14:21Z: "…ở đây ta có 60,6s mà thời gian thật thì do p95 quyế tđịnh / Khi cấu hình bị drift thì phải chờ ít nhất là 60s do crossplane cứ khoảng 60s kiểm tra một lần…"; hỏi lại 14:32Z: "với chu kì kiểm tra 60s, Crossplane đã sửa 16/20 drift kiểu; thời gian sửa nằm trong khoảng 0 đến ~60s tuỳ lúc xảy ra , p95 = 60,6s dưới mục tiêu 60s" | Câu đúng: "Với chu kỳ kiểm tra 60 s, Crossplane sửa 20/20 drift kiểu M3; thời gian sửa nằm trong 0 đến khoảng 60 s tuỳ lúc drift xảy ra so với lần kiểm tra; p95 = 60,6 s, dưới mục tiêu 120 s." Owner đúng phần khoảng 0–60 s, nhưng ghi sai 16/20 (thật là 20/20), sai mục tiêu (60 thay vì 120), thiếu M3 | một phần |
| 8 | Kết quả nào không đạt mục tiêu, và chúng vẫn cho thấy gì? | 14:38Z: "* kết quả H nào cũng đạt / * đề cương muốn train trên gpu nhưgn aws khong cấp quota gpu nên buộc phải chạy cpu thay thế cho nên kết quả H2 không nói được gì về gpu / * Kiểu drift mà crossplane không sửa là những cái nằm ngoài rule có sẵn / * kết quả không khẳng định các lần pass thì chắc chắn tuyệt đối được / *" | Cả sáu giả thuyết đều PASS. Giới hạn: CPU thay GPU; M1 (rule thêm tay) không được sửa; n nhỏ (20/20 cho cận dưới khoảng 83 %, 5/5 cho khoảng 48 %). Thiếu: chi phí Spot lệch với Bills, ghi là chưa giải thích được | đạt; thiếu giới hạn chi phí Spot |

## 2. P8 (SPEC-P8 §7)

| # | Câu hỏi | Owner (nguyên văn) | Đối chiếu | Kết quả |
|---|---|---|---|---|
| 1 | Có người thêm tay một rule vào nhóm Security Group thí nghiệm. Crossplane có xoá không, vì sao, theo nghĩa nó sở hữu cái gì? | 14:46Z: "crossplane chắc chắn không thể xoá được rule vì crossplane chỉ đọc cấu hình git và tạo một object cho mỗi rule đã khai báo cứ khoảng 60s mỗi object kiểm tra rule của nó trên aws một lần nếu drift thì nó sửa lại cho giống git" | Không xoá. Mỗi managed resource sở hữu đúng một rule đã khai báo; rule thêm tay không thuộc object nào (M1, giới hạn ghi trong ADR-0010). Chính xác hơn là "không xoá" chứ không phải "không thể xoá" | đạt |
| 2 | Một trial sửa mất 48 s, trial sau 6 s. Vì sao? | 14:47Z: "đó chính là rto và rpo thời gian phục hồi và phục hồi được bao nhiêu dữ liệu trong thời gian đó"; hỏi lại bằng ví dụ xe buýt 60 phút một chuyến, 14:52Z: "tất nhiên bạn a chờ lâu hơn và chờ 48 phút cho đến khi có chuyến 9h" | Phụ thuộc lúc drift rơi vào đâu trong nhịp kiểm tra 60 s. Lần đầu owner nhầm sang RTO/RPO (H6). Lần hỏi lại owner trả lời đúng ví dụ; phần ghép ví dụ vào trial là do Claude nói | đạt khi hỏi lại (qua ví dụ) |
| 3 | Argo CD làm gì khi Security Group bị drift, vì sao? | 14:57Z: "argocd sẽ so lại trong git và object có khớp nhau không"; hỏi lại 14:58Z: "argo cd không thấy  phần aws nên không biết khớp hay lệch nên argo không sửa gì cả lúc đó chỉ có crossplane là đang giám sát aws và object cluster thì nó mới sửa lại rule trên aws" | Git và object trong cluster vẫn khớp, nên Argo CD báo đã đồng bộ và không làm gì. Crossplane so object với AWS và sửa | đạt khi hỏi lại |
| 4 | Snapshot lúc 10:00:00, sự cố lúc 10:02:30. RPO bao nhiêu, cái gì có thể làm nó lớn hơn? | 15:02Z: "rpo là 2 phút 30 s / nếu snapshot ở một thời điểm cũ hơn 10:00:00 thì chắc chắn rpo sẽ lớn hơn con số đó / rpo càng nhỏ thì càng an toàn" | 150 s; dùng snapshot cũ hơn (snapshot mới hỏng, chưa xong, hoặc chọn nhầm) thì RPO lớn hơn | đạt |
| 5 | Restore xong mà app vẫn lỗi. Ba chỗ cần xem, theo thứ tự | 15:04Z (theo ví dụ kho hàng): "đau tiên kiểm tra kho đã mở cửa chưa sau đó kiểm tra nhân viên có cầm đúng địa chỉ kho mới không và đường đi từ cửa hàng tới kho mới có đúng không hay bị chặn không"; ghép với danh sách 4 lựa chọn đã xáo trộn có một lựa chọn thừa, 15:07Z: "1 c, 2d, 3a" | (1) DB mới đã `available`; (2) cấu hình kết nối của app trỏ sang endpoint mới và app đã khởi động lại; (3) Security Group của DB mới cho app vào. Owner đúng thứ tự, nhưng chỉ gọi tên thứ thật bằng cách chọn từ danh sách | đạt khi hỏi lại (chọn từ danh sách) |
| 6 | Vì sao quy trình hỏi người hai lần, và cần điều gì để bỏ hai lần hỏi đó? | 15:11Z: "1. vì 2 việc đó đều mang tính chất sống còn khi làm sai thì việc quay lại không dễ mà còn mất thời gian, dữ liệu , sự uy tín, cho nên cần phải có sự xác nhận của con người / 2.  câu 2 tôi khong rõ lắm"; sau khi Claude giải thích, 15:15Z: "p8-6 ý 2 để bỏ 2 lần hỏi đó thì cần đảm bảo script phải chạy thử 5 lần sạch liên tiếp không lần nào lỗi / các chốt chặn cũng phải được chứng minh chạy đúng thì khi đó tôi mới duyệt" | Ý 1: xoá dữ liệu và chuyển app là hai việc khó quay lại; ghi là "operator-approved runbook automation" (D7). Ý 2: theo D7, cần 5 lần chạy thử sạch, các chốt chặn đã được chứng minh, rồi owner quyết định bằng ADR | ý 1 đạt; ý 2 chưa đạt (chỉ nhắc lại sau khi Claude giải thích) |
| 7 | Vì sao không bao giờ chạy thí nghiệm Security Group và thí nghiệm database cùng lúc? | 15:15Z: "nếu chạy 2 thí nghiệm cugnf lúc thì khi xảy ra sự cố ta sẽ khó xác định được do thí nghiệm nào xảy ra  và không chắc là nó có giải quyết được vấn đề hay làm nó tệ hơn" | Hai nguyên nhân trộn vào nhau, nên không biết lỗi do thí nghiệm nào. Ví dụ: drift chặn mạng làm phục hồi DB thất bại, ghi oan cho H6 | đạt |
| 8 | Pilot cho thấy H1 mất 7 phút. Trước freeze được sửa gì, không được sửa gì? | 15:18Z: "trưuóc freeze được đổi nền tảng , cấu hình và script nhưng không được sửa các chuẩn  như mục tiêu 300s , timeout, luật thành công và số mẫu" | Đúng theo SPEC-P8 ranh giới 9. Thiếu: mỗi thay đổi thiết kế phải ghi lý do trong ADR hoặc changelog (ver3 §15.2); pilot không bao giờ thành trial chính thức. Câu trả lời khá sát gợi ý | đạt; thiếu phần ghi lý do |

## 3. P7 (SPEC-P7 §7)

| # | Câu hỏi | Owner (nguyên văn) | Đối chiếu | Kết quả |
|---|---|---|---|---|
| 1 | Máy batch chạy 02:00:10 – 02:14:40 UTC. Tính tiền những giây nào, giá nào, mỗi số lấy từ đâu? | 15:23Z: "1. tính tiền 1070s / 2. dùng giá spot vì ta chạy bằng batch / 3. giờ bật và tắt lấy từ chính ec2"; hỏi lại 15:26Z: "từ 02:00:10 đến 02:14:10 là 14 phút / từ 02:14:10 đến 02:14:40 là 30s / mà 14 phút = 840s + 30s =870s số này lớn hơn mức tối thiểu 60 / ý 2 giá spot lấy từ lịch sử giá spot đúng loại máy và zone đó và nó thay đổi theo thời gian" | max(60, 870) = 870 s. Giá theo loại máy của từng máy: Spot lấy từ lịch sử giá Spot (đúng loại máy, đúng zone, cộng từng đoạn), On-Demand lấy từ Price List. Giờ bật và tắt lấy từ EC2 (COST_MEASUREMENT §3–4). Lần đầu tính sai (1070) và cho rằng batch luôn là Spot; thiếu nguồn giá On-Demand | đạt khi hỏi lại; thiếu nguồn giá On-Demand |
| 2 | OpenCost ra số thấp hơn hoặc cao hơn phép tính của bạn. Nêu hai lý do không phải lỗi | 15:30Z: "lý do đầu tiên nếu một pod chỉ chạy 75s mà opencost 1 phút mới nhìn một lần thì nó có khả năng bỏ sót pod đó thì như vậy số nó sẽ cao hơn / máy spot rẻ nhưng open cost lại tính theo giá on demand thì số của nó cao hơn"; hỏi lại 15:32Z: "à bỏ sót một pod thì tổng tiền opencost sẽ ra thấp hơn số thật còn một pod chạy 5,5 phút mà opencost chỉ ghi được 4,29 phút thì chứng tỏ nó bỏ sót 1,26 phút" | C1: lấy mẫu 1 phút nên bỏ sót, số thấp hơn. C2: Spot bị tính theo giá On-Demand, số cao hơn. C3: tính theo max(request, use), số cao hơn (COST_MEASUREMENT §6). Lần đầu lý do 1 bị ngược chiều; 5,5 − 4,29 = 1,21, không phải 1,26 | đạt khi hỏi lại |
| 3 | Bills hôm qua chưa có. Dataset ghi gì, không ghi gì? | không hỏi riêng | Trùng nội dung với câu P9-6 (owner đạt): ghi `PENDING`, không ghi 0, không ghi số ước tính như số thật | tính theo câu P9-6 |
| 4 | Pod về 0 trong một giờ. Giờ đó còn bị tính tiền những gì? | 15:35Z: "trong giờ đó vẫn tính  tiền cluster eks nó là quán ăn không thể tắt đi được / argo cd, crossplane, keda, karpenter, prometheus , opencost chạy trên eks , máy có cả ip công khai nữa  và rds share cũng tính tiền" | EKS control plane, IP công khai, RDS dùng chung: đúng. Thiếu: máy EC2 hệ thống (không bao giờ về 0) và ổ EBS của nó. Dự án không có NAT Gateway (COST_PLAN) | đạt; thiếu máy hệ thống |
| 5 | Vì sao chạy một script là một interaction, không phải 0, không phải 20? | 15:38Z: "việc đó tính là một interaction vì phải có người duyệt nên bắt buộc phải lớn hơn không 20 bước bên trong là do scỉpt hoặc controllẻ chạy" | Một lần người kích hoạt là 1 interaction; các bước bên trong là automated action, đếm riêng (BASELINE_INTERACTION_SHEET). Chữ đúng là "kích hoạt", không phải "duyệt" | đạt |
| 6 | Điều gì làm baseline bất công cho nền tảng, điều gì làm bất công cho bên làm tay? | 15:42Z: "nếu nền tảng phải giữ máy 30 phút (1800s) như bên baseline thì đó sẽ bất công quá mức cho nền tảng / 2. nếu chỉ tính phần tiền thay đổi theo việc mà không nhắc tới chi phí cố định thì rõ ràng là sẽ baát công cho baseline / mà nếu baseline dùng máy to hơn đắt hơn như m5.large mà phải giữ máy 30 phút nữa thì quá bất lợi so nền tảng tạo xong thì tắt nhanh hơn nhiều" | Đúng: bỏ qua chi phí cố định là thiên vị nền tảng. Thiếu ví dụ baseline được lợi (giữ máy 0 phút). Nhầm: `m5.large` là loại máy chung của hai bên (D9); giữ máy 1.800 s là giả định đã khoá, không phải bất công. Bất công cho bên làm tay chỉ khi kéo dài thời gian giữ máy hoặc dùng máy to hơn | một phần |
| 7 | Vì sao profile phải khoá trước cặp chi phí đầu tiên? | 15:45Z: "điều này sẽ gây ra optional stopping" | Đúng hướng: chọn hoặc đổi profile sau khi thấy chi phí là thiên lệch (SPEC-P7 ranh giới 10). Tên chính xác hơn là chọn điều kiện sau khi xem kết quả; optional stopping là dừng thu mẫu khi kết quả đẹp. Thiếu: các cặp chạy profile khác nhau thì không cộng chung để tính tỉ lệ tiết kiệm | một phần |

## 4. Tổng kết

| Phần | Số câu | đạt | đạt khi hỏi lại | một phần | chưa đạt |
|---|---|---|---|---|---|
| P9 | 9 | 6 (0, 1, 3, 5, 6, 8) | 2 (2, 4) | 1 (7) | 0 |
| P8 | 8 | 4 (1, 4, 7, 8) | 3 (2, 3, 5) | 0 | ý 2 câu 6 |
| P7 | 6 hỏi + 1 trùng | 2 (4, 5) | 2 (1, 2) | 2 (6, 7) | 0 |

## 5. Trạng thái học (đề xuất từ câu trả lời; owner xác nhận khi duyệt PR)

`PRACTICED` lấy từ việc owner đã tự làm. Riêng `EXPLAINED` chỉ lấy từ chính câu trả lời trong bảng trên, không lấy từ phần Claude giải thích.

| Phase | Mảng (theo luật hoàn thành của SPEC §8) | `PRACTICED` | `EXPLAINED` | Căn cứ |
|---|---|---|---|---|
| P9 | Hạch toán trial | có: owner duyệt mọi window, tự quyết mọi exclusion (A7, A9, A10) | có | P9-1, 3, 4, 5 |
| P9 | Thống kê đã dùng | có | có, sau ôn lại (§6) | lần đầu: P9-2 làm tròn sai ở n = 18, P9-7 sai số trial và mục tiêu; ôn lại: đạt cả hai |
| P8 | Sở hữu khi reconcile | có: owner chạy lab drift | có | P8-1, 3 |
| P8 | Phục hồi từ snapshot | có: owner tự chạy runbook phục hồi và mọi lần duyệt H6 | có, sau ôn lại (§6) | lần đầu: P8-5 chỉ chọn từ danh sách, P8-6 ý 2 không trả lời được; ôn lại: đạt cả hai |
| P8 | RTO và RPO | có | có | P9-0, P8-4 |
| P7 | Tính chi phí | có: owner tính một lần chạy bằng tay (P7-T1) | có, sau khi hỏi lại | P7-1 |
| P7 | Phân bổ của OpenCost | có | có, sau khi hỏi lại | P7-2 |
| P7 | Phương pháp baseline | có: owner tự gõ cả 12 baseline | có, sau ôn lại (§6) | P7-5 đạt; lần đầu P7-6 và P7-7 một phần; ôn lại: đạt cả hai |

## 6. Ôn lại sáu câu (14/12, 15:53–16:33Z)

Owner chọn "Ôn 6 câu trước" (15:53Z) thay vì push ngay. Mỗi câu chỉ có bối cảnh, **không có gợi ý**. Hai điều cần ghi
rõ: đáp án câu 1 (n = 18) đã xuất hiện trong bản tổng kết Claude gửi trước đó, nên Claude hỏi thêm hai giá trị n mới;
ý trả lời của câu 4 và lý do 2 của câu 6 đã được Claude giải thích ở lần hỏi đầu, nên hai câu này chứng minh owner
**nhớ và tự nói lại được**, không phải tự suy ra lần đầu.

| # | Câu | Owner (nguyên văn) | Đối chiếu | Kết quả |
|---|---|---|---|---|
| 1 | P9-2: p95 với n = 18; thêm n = 21 và n = 13 | 15:56Z: "p95 là giá trị đừng thứ 18 vì 0,95 x 18 = 17.1 làm tròn lên là 18"; 15:57Z: "n= 21: p95 là giá trị thứ 20 vì 21x0,95 = 19.95 làm tròn lên 20 / n=13:p95 là giá trị thứ 13 vì 13x0,95 = 12.35 làm tròn lên 13" | ceil(17,1) = 18; ceil(19,95) = 20; ceil(12,35) = 13 | đạt |
| 2 | P9-7: một câu báo cáo H4 không gây hiểu nhầm | 16:17Z: "crossplane đã sửa 20/20 drift kiểu m3 (sửa một rule đã khai báo trong git ) trong khoảng 5,3 - 60,6 s p95 là 60,6 và đạt mục tiêu <=120s" | Đúng 20/20, M3, min–max 5,3–60,6 s, p95 60,6 s, mục tiêu ≤ 120 s (audit §3). Thiếu lý do của khoảng (chu kỳ 60 s), ý owner đã giải thích ở P8-2 | đạt |
| 3 | P8-5: ba chỗ cần xem, gọi tên thứ thật, không dùng ví dụ | 16:22Z: "đầu tiên kiểm tra cái db mới nó đã available chưa thứ 2 kiểm tra cấu hình kết nối từ app đến db mới có đúng chưa , thứ 3 sg của db mới có cho kết nối vào không" | Đúng ba chỗ và thứ tự. Thiếu: app phải khởi động lại hoặc đọc lại cấu hình | đạt |
| 4 | P8-6 ý 2: cần gì để bỏ hai lần hỏi; ai quyết, ghi ở đâu | 16:24Z: "muốn bỏ 2 lần hỏi đó phải đảm bảo script phải chạy thử 5 lần sạch liên tipế không lần nào lỗi , các chốt chặn cũng phải được chứng minh chạy đúng  và khi duyệt  phải có tôi duyệt ghi lại bằng ADR" | Đúng D7: 5 lần chạy thử sạch, chốt chặn đã chứng minh, owner quyết bằng ADR | đạt (nhắc lại) |
| 5 | P7-6: một điều có lợi quá mức và một điều có hại quá mức cho baseline | 16:31Z: "đièu có lợi cho baseline  là H5 chỉ tính tiền máy còn 22-28 thao tác thì không bị tính tiền / còn điều có hại cho baseline giữ máy 1800s không làm gì. MỘt người cẩn thận sẽ xoá máy ngay khi xong giả định này làm baseline tốn tiền hơn" | Có lợi: H5 không tính công người (batch baseline 22–28 interaction, audit §2.1 dòng 7). Có hại: giữ máy 1.800 s là giả định; người vận hành cẩn thận xoá ngay, nên giả định này làm baseline đắt hơn. Đây là giới hạn SPEC-P7 D9 đã ghi (profile có lợi cho nền tảng, không khái quát) | đạt |
| 6 | P7-7: hai lý do khoá profile trước cặp đầu | 16:33Z: "thứ nhất là nếu đổi profile khi đã thấy chi phí sẽ gây bias không đúng sự thật / thứ 2 nếu cặp 1 chạy profile A còn cặp 4 chạy profile B thì không cộng chung được để tính tỉ lệ tiết kiệm" | Đúng SPEC-P7 ranh giới 10 và cách tính tổng theo nhánh của COST_MEASUREMENT §2 | đạt (lý do 2 nhắc lại) |

Kết quả: 6/6 đạt. Ba mảng còn thiếu ở §5 chuyển sang `EXPLAINED` (đề xuất, owner xác nhận khi duyệt PR).
