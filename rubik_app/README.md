# App Rubik

App iPhone + Android (bundle/package `click.quocan.rubikApp` / `click.quocan.rubik_app`, tên "Rubik") — vỏ WebView mở trang học/giải Rubik `/rubik?tab=giai`
trên `manage.mochilab3d.com`. Mọi tính năng nằm ở web (`src/components/Rubik/`): sửa web + deploy là app có luôn,
không cần build lại APK.

- Quyền camera: Android — app xin quyền rồi cấp cho `getUserMedia` của trang; iOS — WebKit tự hỏi (chữ ở
  `NSCameraUsageDescription` trong `ios/Runner/Info.plist`), video phát inline.
- Trang `/rubik` cần đăng nhập như các trang quản lý khác — đăng nhập một lần trong app, cookie được giữ.
- Nút Back của máy = lùi trang web; hết lịch sử thì thoát app.

## Build

```bash
flutter build apk --release            # hoặc --dart-define=RUBIK_URL=https://.../rubik?tab=giai
cp build/app/outputs/flutter-apk/app-release.apk ../rubik-$(date +%Y%m%d).apk
rm -rf build                           # VPS chật đĩa
```

## GitHub Actions

Workflow `.github/workflows/rubik.yml` build **IPA iPhone chưa ký** (artifact `rubik-ipa`, cài bằng
Sideloadly / AltStore) và APK khi push vào `main` / `app/**` có sửa `rubik_app/` (hoặc bấm
"Run workflow"). APK nằm ở mục **Artifacts** (`rubik-apk`) của lần chạy. Muốn cài đè bản mới lên bản cũ thì thêm
4 secret ký `RUBIK_KEYSTORE_BASE64`, `RUBIK_KEYSTORE_PASSWORD`, `RUBIK_KEY_ALIAS`, `RUBIK_KEY_PASSWORD`
(không có thì mỗi bản ký bằng khoá debug ngẫu nhiên → phải gỡ app cũ trước khi cài).
