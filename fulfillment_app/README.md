# App Fulfillment (PDA) — Custom Box

App Android riêng (package `click.quocan.manage3d_fulfillment`, tên "Fulfillment"), cài song song app `mobile/`.
Dùng nội bộ trên máy PDA: **không đăng nhập** — app gửi mã thiết bị tới `POST /api/hop-ten/auth/thiet-bi`, server cấp
phiên của tài khoản `HOP_TEN_APP_TAI_KHOAN` (mặc định `admin1`). Khoá tài khoản đó trên web = chặn mọi máy PDA.

- Màn Hộp tên dùng lại từ `mobile/` qua path dependency (`manage3d`): Đơn, Phân việc, Fulfillment, Đóng hàng.
- Màn riêng ở `lib/man/`: Quét (tra đơn / in xong / kiểm hàng / giao hàng / cất kho), Lưu kho, Bàn giao, Phiếu xuất kho,
  Sản phẩm & giá, Tài khoản, Cài đặt.
- Màn riêng thêm: Tạo đơn (lên đơn hộ khách), Chuẩn bị đơn FF + In label FF (dùng màn của mobile, gọi
  `/api/hop-ten/fulfillment/{chuan-bi,in-label}` bằng phiên app — `cheDoAppPda = true`).
- **Hàng chờ quét** (`mobile/lib/core/scan/hang_cho_quet.dart`): mọi lần quét xếp vào hàng rồi trả ngay, worker gửi
  dần theo thứ tự, mất mạng tự thử lại, lưu cả khi tắt app. Loại việc riêng của app này ở `lib/xu_ly_rieng.dart`.
- Chuẩn bị đơn: quét tem hộp mà kiện chưa in label (và chưa có lệnh chờ) → server tự gửi lệnh in; đã in thì bỏ qua,
  có nút "In lại".
- Quét PDA: chế độ bàn phím (`PdaScanListener` của mobile) + broadcast intent (`MainActivity.kt`, nhiều hãng).

## Build

```bash
T=$(grep '^HOP_TEN_APP_TOKEN=' ../.env | cut -d= -f2)
flutter build apk --release --dart-define=HOP_TEN_APP_TOKEN=$T
```

APK có nhúng mã thiết bị — **không** commit / gửi APK ra ngoài. Đổi mã: sửa `.env`, deploy web, build lại APK
(hoặc nhập mã mới trong Cài đặt của app).
