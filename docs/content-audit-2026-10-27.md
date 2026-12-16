# Content audit — text vs. claimed source (27 Oct 2026)

**Status: list only. Nothing in `content/` has been edited.**

## Scope

Everything a user reads, checked item by item against the source each item cites:

- 38 eras (`content/eras/*.json`): title, kicker, subtitle, overview, primary source, era-specific bios
- 249 events (`content/events.json`): title, summary, body, details, pull quote, year, citation
- 312 people (`content/people.json`): name, epithet, bio, lifespan
- 17 periods (`content/periods.json`): title, kicker, subtitle, year range

How it was checked: Vietnamese (the canonical text) was read in full. English was compared to Vietnamese mechanically, looking for dates and numbers that differ; nothing beyond formatting turned up. Facts were checked against what the cited works contain (Toàn thư, ĐNTL, HLNTC, Viện Sử học and Viện LSQS histories, Party documents, government portals). Items marked **verify** are ones I'm fairly sure of but you should confirm against the source text before editing.

Where things are: events → `content/events.json`; people → `content/people.json`; overviews and era bios → `content/eras/<slug>.json`; periods → `content/periods.json`. Items below are referred to by `id`.

## Summary

| Severity | Count | What it means |
|---|---|---|
| **High** | 22 | A quote or statement is credited to a named source or person who didn't say it, or a quote is stitched together from different works |
| **Medium** | 33 | Wrong date, number or name, or a claim the cited source doesn't contain, stated as fact |
| **Low / verify** | 51 | Minor imprecision, folk details not hedged, typos, or likely errors to confirm |
| **Structural** | 4 groups | Year values vs. displays, era vs. period ranges |

The biggest pattern: **pull quotes labelled "Sử thần bàn · Toàn thư", "theo Đại Nam thực lục", "theo Hoàng Lê nhất thống chí" or "theo Ngô Sĩ Liên" that are really paraphrases, or were invented.** The second: **early-history events cite Toàn thư but tell the Lĩnh Nam chích quái / folk version.**

---

## A. High — misattributed or invented quotes and statements

**Wrong historian credited**
- **H1** `trung-nu-vuong-xung-vuong` (details + pullQuote "Một tiếng hô, hơn sáu mươi thành hưởng ứng" — Ngô Sĩ Liên): this comment is **Lê Văn Hưu's** ("Lê Văn Hưu nói…") in Toàn thư, not Ngô Sĩ Liên's.
- **H2** `hai-ba-tuan-tiet` details: "đàn bà mà làm nên việc anh hùng … mày râu phải thẹn" is also **Lê Văn Hưu**, credited to Ngô Sĩ Liên.
- **H3** `khoi-nghia-mau-thin` pullQuote + details ("…các bộ đều theo như bóng theo hình, dễ hơn trở bàn tay" — Ngô Sĩ Liên): Toàn thư's 248 entry is a short record plus a Giao Chỉ chí note. "Dễ như trở bàn tay" is Lê Văn Hưu's line about the Trưng sisters. **verify**
- **H4** `luc-dan-ba-trieu-tuan-tiet` pullQuote + details, `ba-trieu` bio ("Ngô Sĩ Liên khen … bậc hùng tài trong nữ giới"): I found no such Ngô Sĩ Liên comment on Triệu Ẩu. **verify** — it may come from Cương mục or a modern book.
- **H5** `hong-duc-thinh-tri` pullQuote ("Sử thần Ngô Sĩ Liên bàn: Vua sáng lập chế độ, văn vật khả quan…") and details: this is the chronicle's own closing summary of Thánh Tông's reign (Bản kỷ thực lục, compiled after Ngô Sĩ Liên). His commentary doesn't reach 1497.

**"Sử thần bàn · Đại Việt sử ký toàn thư" pull quotes that look invented** (the tục biên was compiled under the Trịnh lords; it doesn't say "vua Lê chúa Trịnh" or "Đàng Ngoài / Đàng Trong", and it wouldn't criticise the Trịnh)
- **H6** `mac-dang-dung-cuop-ngoi` — "Đăng Dung là kẻ bề tôi mà cướp ngôi vua…"
- **H7** `mac-hang-minh` — "Đường đường một nước, mà vua tự trói mình…"
- **H8** `le-trung-hung` — "Nhà Lê tuy mất mà chưa mất hẳn…"
- **H9** `trinh-kiem-nam-quyen` — "Vua Lê ngồi đó mà quyền bính về tay họ Trịnh…"
- **H10** `trinh-tung-diet-mac` — "…vua Lê chúa Trịnh bắt đầu từ đó."
- **H11** `chien-tranh-bung-no` — "Một dải sông Gianh … kẻ Đàng Ngoài, người Đàng Trong."
- **H12** `bay-lan-giao-tranh` — "Bảy lần đại chiến, sông Gianh vẫn đó…"
- **H13** `hoa-song-gianh` — "Từ sông Gianh trở ra là Đàng Ngoài…"

**Statements credited to a source that says something else**
- **H14** `an-duong-vuong-lap-au-lac` details: "**Sách Ngoại kỷ chép**: An Dương Vương … nối đời làm thủ lĩnh người Âu Việt … hợp nhất Âu Việt cùng Lạc Việt". Toàn thư says Thục Phán was **người Ba Thục**. The Âu Việt / Lạc Việt merger is modern scholarship. The same claim appears in that event's summary and body, in `thuc-phan-thay-nha-hung`, in the `an-duong-vuong` bio and era bio, and in the overviews of `hong-bang-van-lang` and `au-lac`.

**Quotes credited to the wrong work or person**
- **H15** `len-ngoi-than-toc` pullQuote "Đánh cho để dài tóc, đánh cho để đen răng…" — "theo Hoàng Lê nhất thống chí": this line is oral tradition. HLNTC's Nghệ An address is a different text.
- **H16** `dien-bien-phu` pullQuote "Chín năm làm một Điện Biên…" credited to Tố Hữu's "Hoan hô chiến sĩ Điện Biên": the couplet is from **"Việt Bắc"**.
- **H17** `dong-du-phan-boi-chau` pullQuote "— thơ Phan Bội Châu": the first half is Phan Bội Châu (Lưu biệt khi xuất dương). The second half, "Chở bao nhiêu đạo thuyền không khẳm, đâm mấy thằng gian bút chẳng tà", is **Nguyễn Đình Chiểu**.
- **H18** `dang-trong-tach-coi` pullQuote "Trèo lên cây bưởi hái hoa… ba đồng một mớ trầu cay": two unrelated folk songs joined together, and neither is about Đào Duy Từ.
- **H19** `hai-ba-trung-khoi-nghia` pullQuote "Một xin rửa sạch quốc thù…" — Trưng Trắc: from **Thiên Nam ngữ lục** (verse), not Toàn thư.

**Wrong subject**
- **H20** `le-anh-xuan` bio: "Dáng đứng Việt Nam viết về Nguyễn Văn Trỗi" — the poem is about an **unnamed Liberation soldier killed at Tân Sơn Nhất in Tết 1968**.

**Wrong source for a whole event**
- **H21** `banh-chung-banh-giay` (and `lang-lieu` bio): the story is **not in Toàn thư**. It comes from Lĩnh Nam chích quái ("Truyện bánh chưng"), but the event cites Toàn thư, Ngoại kỷ Q1.

**Leaked text**
- **H22** `ba-da-loc` bio ends with "Ông là người Pháp, mắt sâu mũi cao, mặc áo giám mục." — a portrait-description prompt that leaked into a public bio.

---

## B. Medium — wrong dates, numbers or names; claims missing from the cited source

**Dates and numbers**
- **M1** `rach-gam-xoai-mut` "Rạng sáng 20 tháng Giêng Ất Tỵ (1785)": the battle was 19–20 **January** 1785 in the Western calendar, which is month 12 of **Giáp Thìn**. The `gia-long` era states it correctly ("đêm 19 rạng 20-1-1785").
- **M2** `xung-de-hoa-han` "≈180 TCN": Toàn thư puts the iron embargo and Triệu Đà's self-proclamation as emperor in **183 TCN** (Mậu Ngọ).
- **M3** Mai Hắc Đế (era range 713–722; `ach-do-ho-nha-duong` ≈713; `mai-thuc-loan-day-binh` 713): Toàn thư records the whole revolt under **Nhâm Tuất 722**. The 713 date comes from Cựu Đường thư. In addition, `lien-ket-ha-tong-binh` and the `quang-so-khach` bio (capturing Tống Bình; the protector fleeing) are not in Toàn thư.
- **M4** `phung-hung-day-binh` ≈782: the text (and Toàn thư) says the rising came "trong niên hiệu Đại Lịch" = **766–779**.
- **M5** `khang-chien-mong-co-lan-mot` "đêm cuối năm … Đông Bộ Đầu": Toàn thư dates it to the **12th day of month 1, Mậu Ngọ (1258)**.
- **M6** `khai-hoan-khoan-thu`: Trần Quang Khải's "Đoạt sáo Chương Dương độ…" belongs to the **1285** return to the capital, not a feast after the third war (1288–93).
- **M7** `vua-bang-truyen-ngoi` "Thiệu Trị … thọ 37 tuổi": born 1807, died 1847 → **40** (41 by Vietnamese reckoning).
- **M8** `dai-hoi-dang-lan-hai` year display (vi) "**2 tháng 2**, 1951": the congress ran **11–19/2/1951**. The en display says only "February 1951".
- **M9** `hoi-nhap-1995` summary (vi) "khép lại **20 năm đầu Đổi Mới**": 1995 is about 10 years into Đổi Mới. The era overview says "mười năm".
- **M10** `le-thi-rieng` bio "Đêm **mùng 2** Tết Mậu Thân (4 tháng 2 năm 1968)": Tết began 30/1/1968, so 4/2 is **mùng 6**. The bio contradicts itself.
- **M11** `tham-sat-ba-chuc` "chỉ **ba** người sống sót" (summary, body, details, quote): most accounts say **two**. **verify**
- **M12** `tong-phan-cong-tay-nam`: the Mặt trận Đoàn kết dân tộc cứu nước Campuchia was founded on **2/12/1978**, not 3/12. It is also written as if it came after the 23/12 offensive.

**Names and titles**
- **M13** `hiep-dinh-thuong-mai-viet-my` (vi summary + body): "Vũ **Khoản**" → **Vũ Khoan**.
- **M14** `van-de-noi-nghiep`, `trieu-van-de` person: Toàn thư styles him **Triệu Văn Vương**, not "Văn Đế".
- **M15** `van-tien-dung` bio "Tư lệnh Chiến dịch Tây Nguyên": the commander was **Hoàng Minh Thảo**. Văn Tiến Dũng directed it as the Politburo / Central Military Commission representative.
- **M16** `ha-huy-tap`, `nguyen-van-cu`, `phan-dang-luu` bios "Bị bắt **sau** khởi nghĩa Nam Kỳ": all three were arrested **before** 23/11/1940.

**Claims the cited source doesn't make (stated as fact)**
- **M17** `thanh-giong-pha-giac-an` details, `thanh-giong` bio: in Toàn thư the boy asks for a **sword and a horse** and wins at Mount **Vũ Ninh**. The iron horse, iron whip, iron armour, uprooted bamboo and Sóc Sơn come from folk tradition.
- **M18** `hai-ba-tuan-tiet`, `trung-nhi` bio, era overview: Toàn thư says only "thế cô, đều thua chết". **Hát Giang** is temple tradition.
- **M19** Bà Triệu events: the names Triệu Thị Trinh and Triệu Quốc Đạt, death on Mount Tùng "ngoài hai mươi", "Nhụy Kiều tướng quân", 8,000 troops and "hơn nửa năm" are all stated as fact under a Toàn thư citation. Toàn thư has only "Triệu Ẩu".
- **M20** `vua-hung-dung-van-lang` year ≈2524 TCN: no such year in Toàn thư.
- **M21** `khuc-hao-cai-cach`, `khuc-hao` bio: the reforms come from Đại Việt sử lược / An Nam chí lược (quoted in Cương mục), not Toàn thư. **verify**
- **M22** `le-trung-hung`, `nguyen-kim` bio, era overview: Lê Trang Tông was enthroned in **Ai Lao (Sầm Châu)** in 1533. The Lê were only back in Thanh Hóa in **1543**.
- **M23** `pha-tong-bach-dang`, `hau-nhan-bao` bio, era overview: Toàn thư puts Hầu Nhân Bảo on the **Lạng Sơn** route (Lưu Trừng was at the Bạch Đằng) and doesn't place his death on the Bạch Đằng.
- **M24** `loan-le-van-khoi`, `le-van-khoi` bio: the chronology is reversed. Duyệt's posthumous trial and the levelling of his tomb came **in 1835, after** the revolt. The `le-van-duyet` bio in the Gia Long era has the right order.
- **M25** `nhu-nguyet-nam-quoc-son-ha`, `ly-thuong-kiet` bio, era overview: Toàn thư has soldiers hearing the poem from the **Trương generals' shrine**. Lý Thường Kiệt having it recited or writing it is a modern attribution.
- **M26** `hoang-sa`: the event is dated 1974 and leads with the 1974 battle, but its only citation is ĐNTL 1816.

**Quotes credited "theo [chronicle]" that are invented paraphrases**
- **M27** `len-ngoi-minh-mang`, `cai-cach-hanh-chinh` ("theo Đại Nam thực lục").
- **M28** `len-ngoi-thieu-tri` ("theo Đại Nam thực lục").
- **M29** `nam-tien-hoi-an` ("theo Đại Nam thực lục (Tiền biên)").
- **M30** `phu-le-diet-trinh` ("theo Hoàng Lê nhất thống chí").
- **M31** `xung-de-hoa-han` (Triệu Vũ Đế) and `cu-hau-va-lu-gia` (Lữ Gia): named-speaker quotes that aren't in Toàn thư.

**Wrong poem**
- **M32** `khai-hoan-van-tri` "Đã mang tiếng ở trong trời đất…" credited to "Bài ca ngất ngưởng": it is from **"Đi thi tự vịnh"**.

**Wrong label**
- **M33** period `phap-thuoc` kicker "**ĐÊM TRƯỚC ĐỔI MỚI**" on 1897–1945. Đổi Mới is 1986.

---

## C. Low / verify

**Early history (folk details under a Toàn thư citation)**
- `son-tinh-thuy-tinh`: "voi chín ngà, gà chín cựa, ngựa chín hồng mao" is the folk list. Toàn thư has "châu báu vàng bạc, chim núi thú rừng".
- `lac-long-quan-au-co`, `lac-long-quan` bio: "Đế Lai đưa Âu Cơ xuống phương Nam", "ở dưới Thủy phủ" — Lĩnh Nam chích quái.
- `kinh-duong-vuong-lap-nuoc` pullQuote is Lạc Long Quân's line to Âu Cơ; it belongs on `lac-long-quan-au-co`.
- `xay-thanh-co-loa`: Toàn thư dates the citadel to Đinh Mùi (**254** TCN) — verify. The white-rooster demon, Thất Diệu and "ba năm" are Lĩnh Nam chích quái. The `au-lac` era subtitle "chín vòng" is folk (Toàn thư: "xoáy như trôn ốc").
- `no-than-kim-quy` pullQuote is a paraphrase, not Toàn thư wording.
- `trieu-kien-duc`: Toàn thư styles him Thuật Dương Vương, a name the app never gives.
- `luc-dan` bio "cháu Lục Tốn": a clansman, not a nephew.

**Reign lengths and ages (verify against each reign's closing line in Toàn thư; Toàn thư counts inclusively)**
- `vua-bang-tien-le-suy` "ở ngôi 25 năm" (Toàn thư: 24?); `ly-thai-tong` bio 26 (27?); `ly-thanh-tong` bio 18 (17?); Nhân Tông "55 năm" (56?).

**Medieval and early modern**
- `dung-nen-chinh`: the Thái Bình hưng bảo coin is not in Toàn thư; the court ranks are dated 971.
- `chieu-doi-do`: the edict is in **spring**, month 2, of 1010 (the move was in autumn).
- `sung-phat-an-dan`: "đốt bỏ hình cụ" — couldn't place it under Lý Thái Tổ.
- `tien-phat-che-nhan`, `nhan-tong-len-ngoi`: pullQuotes credited "theo Toàn thư" — not verbatim.
- `tran-thu-do-dung-nen` pullQuote "theo Ngô Sĩ Liên" — paraphrase of the 1264 obituary.
- `dien-hong-hich-tuong-si`, `tran-nhan-tong` bio: Toàn thư says **Thượng hoàng** convened Diên Hồng. Also check the year.
- `tran-quoc-toan` bio "hy sinh khi còn rất trẻ" — not in Toàn thư.
- `chi-lang-xuong-giang` "tháng mười năm Đinh Mùi": lunar month 9.
- `dung-co-lam-son`: the Bình Ngô sách isn't dated 1418.
- `van-hien-tao-dan` pullQuote "khoa Nhâm Tuất (1484)": Nhâm Tuất is 1442; the stele went up in 1484.
- `luat-hong-duc`: Toàn thư doesn't record the code's promulgation.
- `nguyen-hoang-nam-tien`, `nguyen-hoang` bio: Nguyễn Uông's killing comes from Nguyễn sources, not Toàn thư.
- `trinh-tung-diet-mac`: Bình An Vương was conferred in 1599, and the king returned to Thăng Long in 1593.
- `luy-thay` ca dao: the usual form is "Khôn ngoan qua cửa sông La".
- `ngoc-hoi-dong-da`: đô đốc Long = Đặng Tiến Đông is contested; "áo bào xạm đen" is later embellishment.
- `rach-gam-xoai-mut` pullQuote: "không còn một mống" is added to the ĐNTL remark.
- `canh-tan-bang-ha` cites Ngụy Tây liệt truyện for reforms that come from other sources.
- `len-ngoi-minh-mang`: "châu phê" already existed under Gia Long.
- `ton-that-thuyet` bio: died at Long Châu (**Quảng Tây**) — verify.
- `hoa-uoc-bao-ho`: three kings within four months — Kiến Phúc reigned about 8 months.
- `nghia-quan-nam-ky`: "ngọn cờ 'phan lỗ'" — couldn't verify.
- `mat-gia-dinh-hoa-uoc`: the French didn't leave Đà Nẵng until 3/1860.
- `vua-duy-tan-khoi-nghia` pullQuote: the invented tail sits inside the quote marks.
- Recurring: a Western day/month paired with a lunar year name — `phap-danh-da-nang`, `mat-gia-dinh-hoa-uoc`, `mat-luc-tinh-nam-ky`, `ha-noi-that-thu`.

**Modern**
- `mat-tran-viet-minh` pullQuote: the "cao hơn hết thảy" line is from the 8th Plenum resolution, not "Kính cáo đồng bào".
- `dien-bien-phu-tren-khong` pullQuote: from the 17/7/1966 appeal, not a "1967–1968 prediction".
- `giai-phong-phnom-penh`: the PRK was proclaimed 10/1/1979 (8/1 was the Revolutionary Council) — verify.
- `chien-dau-lang-son-cao-bang-lao-cai`: where Hoàng Thị Hồng Chiêm died ("Bình Độ, Quảng Ninh") — verify.
- `nuoc-chxhcn-viet-nam` display "24/6 – 2/7/1976" vs. the overview "…3/7/1976".
- `dai-hoi-vi` summary slogan "nói đúng sự thật" → "đánh giá đúng sự thật".
- `khoan-10`, `xuat-khau-gao-1989`: 21.5 Mt is total food grain, not rice (~19 Mt).
- `phan-dinh-bien-gioi`: 1,971 markers, from the 2008 demarcation (not 1,970 in the 1999 treaty).
- `to-lam` bio leaves out his 2024 presidency. Also verify the 2026 statements (Congress XIV, President in 4/2026; Phạm Minh Chính and Lương Cường "đến 4/2026").
- `a80` (Cam Ranh naval review) and `tang-truong-2025` (8.02%, >514 bn USD, "second highest 2011–2025") — verify against the cited releases.

**Standalone events and people**
- `dao-kenh-vinh-te` "Trần Công Lại": ĐNTL names Nguyễn Văn Tồn (and Lê Văn Duyệt) — verify.
- `hau-tran-khang-chien`, `dang-dung` bio "trận Sái Già (1413)" — verify the battle name.
- `dap-luy-ban-bich`, `nguyen-cuu-dam` bio "người quy hoạch đô thị đầu tiên" — a modern evaluation.
- `le-van-thinh`: the Dâm Đàm affair was in **1096** (not 1095), and 1096 is his exile year, not his death.
- `pham-phu-thu` tiến sĩ year 1848 → 1843? `vu-huu` lifespan "? – 1511" → 1437–1530? `tang-bat-ho` died in Huế, not abroad? `le-anh-xuan` died 24/5/1968, not 21/5? `vo-truong-toan` birth year 1709 is not attested — verify each.
- `nguyen-binh-khiem` bio: his advice to Nguyễn Hoàng is stated as fact; it's tradition.

**Typos (vi)**
- `dat-nuoc-chia-doi` "máy chép" → máy chém; `dai-hoi-viii` "tịng kết", "phấn đẫu", "Hội nghệ"; `phan-dinh-bien-gioi` "cột mớc".

**Periods**
- `nguyen` subtitle "Thống nhất sơn hà" / kicker "Giang sơn thu về một mối" contradicts the rewritten Gia Long era, which credits the Tây Sơn with reunification.
- `hau-le` "Nhà Hậu Lê 1418 – 1497": the dynasty lasted to 1789.

---

## D. Structural

- **Year display ≠ value**: `mai-thuc-loan-day-binh` 713 / 714, `duong-tu-huc-dan-ap` 722 / 723, `xung-hac-de-dung-van-an` ≈722 / 721, `nha-duong-suy-vong` ≈905 / 904, `nguoi-con-gai-cuu-chan` "Trước 248" / 247. (Ranges that use a midpoint value look intentional.)
- **Event year outside its era range**: `ach-do-ho-nha-ngo` 240 and `nguoi-con-gai-cuu-chan` 247 (ba-trieu, 248–248); `ach-do-ho-nha-luong` 540 (van-xuan, 541–571); `duong-tu-huc-dan-ap` 723 (mai-hac-de, ≤722); `nha-duong-suy-vong` 904 (khuc-thua-du, ≥905); `thuoc-minh` 1407 (le-loi, ≥1418).
- **Era range outside its period**: ngo-quyen 931–944 vs. period 939–1009; gia-long 1777–1820 vs. nguyen 1802–1945; thong-nhat-dat-nuoc 1975–1986 vs. thong-nhat 1975–1977.
- `mai-thuc-loan-day-binh` has kind=legend but carries a year value.

## E. No mismatches found

Vạn Xuân, Ngô Quyền, Lý Thái Tông (apart from reign-length checks), Gia Long (apart from H22), Cách mạng Tháng Tám, Thống nhất đất nước, Vị thế mới, and nearly all of the 155 standalone people.
