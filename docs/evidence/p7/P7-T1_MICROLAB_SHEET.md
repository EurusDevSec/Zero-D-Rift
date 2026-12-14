---
evidence_id: P7-T1-MICROLAB
phase: P7
task: P7-T1 (DRF-82), owner micro-lab, 15 minutes
inputs: SYNTHETIC (same as tests/experiments/test_cost_calc.py MicroLabPair)
status: DONE_BY_OWNER_20261214 (skipped 02/12, done 14/12 17:03-17:15Z; answers verbatim below; all numbers match cost_calc.py, MicroLabPair PASS). Earlier: SKIPPED_BY_OWNER_20261202, supplemented by P7-T1_HAND_PAIR_20261202.md for the SPEC-P7 §8 real-run condition
---

# Micro-lab P7-T1: tính tay một cặp H5

Mục tiêu: bạn tự tính chi phí biến đổi của **hai arm** trong một cặp, rồi tính **saving ratio** bằng giấy bút hoặc máy
tính bỏ túi, **trước khi** xem đáp án trong test. Số của bạn phải khớp với `cost_calc.py` tới 6 chữ số thập phân. Nếu không
khớp thì phải tìm ra bên nào sai: bạn, hay code.

So sánh: đây là phép tính **tiền taxi**. Đồng hồ chạy theo giây (tối thiểu 60 giây), nhân đơn giá theo giờ, cộng tiền
gửi xe (ổ đĩa 20 GB tính theo tháng, chia theo giây).

## Dữ liệu (giả, cố định)

| | Baseline (thủ công) | Optimized (nền tảng) |
|---|---|---|
| Loại máy | m5.large On-Demand | m5.large Spot |
| Đơn giá | 0.096 USD/giờ | 0.0397 USD/giờ |
| Launch → terminate | 01:00:00 → 01:36:00 | 02:00:00 → 02:07:00 |
| Ổ đĩa | gp3 20 GB, 0.08 USD/GB-tháng | như bên trái |
| Tháng | tháng 11 = 30 ngày | như bên trái |

Công thức ([COST_MEASUREMENT](../../finops/COST_MEASUREMENT.md) §3):

```text
billed_seconds = max(60, ceil(terminate − launch))
compute = billed_seconds / 3600 × USD/giờ
volume  = GB × billed_seconds × USD/GB-tháng / (30 × 86400)
saving_ratio = (baseline − optimized) / baseline
```

## Bạn điền (không xem test trước)

| Câu | Đáp án của bạn |
|---|---|
| 1. billed_seconds baseline | |
| 2. compute baseline (6 số lẻ) | |
| 3. volume baseline | |
| 4. tổng baseline | |
| 5. billed_seconds optimized | |
| 6. tổng optimized | |
| 7. saving ratio (4 số lẻ) | |
| 8. Vì sao ratio này **không** chứng minh được H5? (một câu) | |
| 9. Nếu idle window của baseline là 0 thay vì 1,800 s, ratio tăng hay giảm? Đoán trước rồi tính lại. | |

Sau khi điền, chạy để so:

```bash
cd /r/_Projects/Eurus_Workspace/Zero-D-Rift && python -I -m unittest discover -s tests/experiments -p 'test_cost_calc.py' -v 2>&1 | grep -i hand
```

```bash
grep -n -A14 'class MicroLabPair' tests/experiments/test_cost_calc.py
```

Kết quả (Claude ghi lại lời bạn, nguyên văn): xem mục "14/12/2026: owner làm micro-lab" ở cuối file.

## 02/12/2026: owner bỏ qua micro-lab

Owner quyết định bỏ qua bài này để chốt P7 nhanh (lời owner trong chat: "chả hiểu gì hết nhanh mà chốt phase 7 đi").
Không ai điền đáp án.

Hệ quả, ghi rõ để audit P7 không đếm sai:
- Điều kiện SPEC-P7 §8 "the cost of one real run has been computed by the calculator **and by the owner by hand**" **chưa đạt**.
- Trạng thái học về phép tính chi phí **không** được nâng.
- Có thể làm bù bất cứ lúc nào trước buổi bảo vệ. Cách làm bù gọn hơn: tính tay một run thật của window P7, theo từng bước có ví dụ mẫu.

Cập nhật 02/12 (sau window): owner đã tính tay run smoke thật và khớp (`P7-T1_HAND_PAIR_20261202.md`), nên điều kiện §8
ở trên nay **đạt**. Bài micro-lab này (hai arm, saving ratio) vẫn **chưa làm**; trạng thái học vẫn chưa được nâng.

## 14/12/2026: owner làm micro-lab

Owner chọn làm bù ("đã merge làm luôn micro lab", 16:57Z). Claude hỏi từng bước, có gợi ý, **không** cho xem test
trước. Các lời trích dưới đây là nguyên văn, kể cả lỗi gõ; giờ ghi theo UTC.

| Câu | Owner (nguyên văn) | `cost_calc.py` / test | Kết quả |
|---|---|---|---|
| 1–4 (baseline) | 17:03Z: "số giây tính tiền là 2160s / tiền máy là 0,0576 / tiền ổ đĩa  = 0,001333 / tổng tiền baseline = 0,0576 + 0,001333=0.058933" | 2160 s; 0.057600; 0.001333; 0.058933 | khớp |
| 5–6 (optimized) | 17:06Z: "1. 420s / 2. 0.00463166666 / 3. tiền ổ đĩa = 20x 420 x 0,08 /(30 x86400) = 0.00025925925 / 4. tổng tiền baseline = 0.00463166666 + 0.00025925925= 0.00489092591" | 420 s; 0.004632; 0.000259; 0.004891 | khớp; dòng 4 ghi nhầm chữ "baseline", số là của nhánh optimized |
| 7 (saving ratio) | 17:11Z: "tỉ lệ = (0,058933-0,004891)/0,058933= 0.91700744913" | `saving_ratio` 0.9170 | khớp |
| 8 (vì sao không chứng minh H5) | 17:11Z: "một cặp với số liệu giả chỉ để luyện cách tính , H5 cần ít nhất 5 cặp spot đo thật trong campaign đã khoá" | `h5_decision` `INCONCLUSIVE` (một cặp < 5) | đạt |
| 9 (bỏ idle window 1.800 s) | 17:11Z, đoạn **dán vào**, không có phần đoán trước: "Baseline 6 phút = (0,009822 − 0,004891) / 0,009822 ≈ 0,5020, tức tiết kiệm 50 % … → Giảm từ khoảng 92 % xuống khoảng 50 %." Claude hỏi lại vì sao; owner tự trả lời 17:15Z: "vì phần lớn tiền của baseline là tiền 30 phút giữ máy , bỏ phần đó đi thì baseline 6phút chỉ tốn ~0,010 nên khoảng cách với nền tảng là 0,049 / con số 92% phụ thuộc nhiều vào giả định người làm tay không tắt máy ngay nếu ngườii làm tay tắt mayws ngay thì chỉ còn khoảng 50%…" | Claude tính lại: baseline 360 s = 0.009822, ratio từ số chưa làm tròn **0.5021** | đạt sau khi hỏi lại. Ý chính đúng: con số tiết kiệm phụ thuộc mạnh vào giả định giữ máy (SPEC-P7 D9). Sai số: khoảng cách là 0,0049, không phải 0,049; 0,5020 lệch 0,0001 vì chia từ tổng đã làm tròn. Phần ~50 % còn lại đến từ giá Spot so với On-Demand (0,0397 so với 0,096), bù trừ một phần vì nhánh optimized chạy lâu hơn (420 s so với 360 s), không phải "từ baseline 6 phút" |

Kiểm tra: `python -I -m unittest discover -s tests/experiments -p 'test_cost_calc.py' -k MicroLabPair` → `OK`
(14/12, `main` `379c440`).

Kết luận: micro-lab P7-T1 **xong**. Owner tự tính đúng cả hai nhánh và tỉ lệ tiết kiệm tới 4–6 số lẻ, và giải thích
được vì sao tỉ lệ phụ thuộc vào idle window của baseline.
