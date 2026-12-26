# Evde Ne Var – uygulama

Evdeki eşyaları mekan ve oda bazında takip eden Flutter uygulaması.

## Telefonda

Uygulama verisini telefonda tutar, sunucu gerekmez. İnternet yalnızca linkten
tarif okurken kullanılır.

```bash
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
```

Uygulamayı kaldırmak verileri de siler: önce ⋮ menüsünden **Yedek al**.
Güncellemeler aynı imzayla (`~/.android/debug.keystore`) derlenmelidir, yoksa
Android eski sürümün üzerine kurmaz.

## Bilgisayarda

Chrome'da ve Linux'ta çalışması için
[backend](https://github.com/sukrozt/evdenevar_backend) açık olmalıdır.

```bash
flutter pub get
flutter run -d chrome
flutter test
```

Telefonun da ortak bir backend kullanması istenirse adresi derlerken verilir:

```bash
flutter build apk --release --dart-define=API_URL=http://192.168.1.10:8000
```
