# Hakkari Amatör Lig Canlı Yayın

Hakkari amatör ligindeki maçları telefon kameralarıyla YouTube üzerinden canlı yayınlayan,
fikstür, puan durumu ve maç özeti gösteren ücretsiz mobil uygulama (Flutter).

## Neler var

| Bölüm | Açıklama |
| --- | --- |
| Maçlar | Canlı, yaklaşan ve biten maçlar |
| Fikstür | Haftalara göre maç listesi |
| Puan | Sonuçlardan otomatik hesaplanan puan durumu |
| Maç ekranı | Uygulama içinde YouTube yayını, skor, gol/kart/önemli an listesi; kayıtta ilgili ana atlama |
| Yayın > Ana telefon | 3-4 kamera telefonunun görüntüsünü alır, dokunulan kamerayı YouTube'a yayınlar (Android) |
| Yayın > Kamera telefonu | Arka kameranın görüntüsünü yerel ağda ana telefona gönderir (Android) |
| Yayın > Skor paneli | Maçı başlat/bitir, gol, kart, önemli an, YouTube bağlantısı |

## Çoklu kamera nasıl çalışır

1. **Ana telefon** mobil veriyi ve Wi-Fi hotspot'u açar.
2. **Kamera telefonları** (en fazla 4) bu hotspot'a bağlanır, uygulamada *Yayın > Kamera telefonu* seçip kamera numarasını seçer.
3. Kamera telefonu görüntüsünü RTSP ile yayınlar ve 2 saniyede bir ana telefona "buradayım" der (UDP 47800).
4. Ana telefonda *Yayın > Ana telefon* açılır, YouTube yayın anahtarı girilir. Kameralar sağda küçük ekranlarda belirir.
5. Bir kameraya dokunmak onu yayına alır. Yayındaki kamera telefonunun ekran kenarı kırmızı yanar (UDP 47801).
6. *YAYINI BAŞLAT* ile seçilen görüntü + ana telefonun mikrofonu RTMP ile YouTube'a gider.

Kullanılan kütüphaneler: [RootEncoder](https://github.com/pedroSG94/RootEncoder) (RTMP kodlayıcı),
[RTSP-Server](https://github.com/pedroSG94/RTSP-Server) (kamera telefonu), AndroidX Media3 (RTSP çözme).

Kod: `android/app/src/main/kotlin/com/hakkariligi/hakkari_lig/`
- `director/DirectorActivity.kt`, `director/MultiCamVideoSource.kt`: ana telefon
- `camera/CameraActivity.kt`: kamera telefonu
- `net/Protocol.kt`: kamera bulma ve "yayında" bildirimi

## Kurulum

### 1. Supabase (fikstür ve skor verisi, ücretsiz plan)
1. supabase.com'da proje açın.
2. SQL Editor'de `supabase/migrations/0001_init.sql` dosyasını çalıştırın (isterseniz `supabase/seed.sql`).
3. Authentication > Users'tan yayın ekibine kullanıcı açın, sonra SQL ile yetki verin:
   ```sql
   insert into public.staff (user_id, role) values ('<kullanıcı id>', 'admin');
   ```
4. Takımları ve maçları şimdilik Supabase Table Editor'den girin.

Supabase ayarı yoksa uygulama **demo modunda** örnek verilerle açılır.

### 2. APK
GitHub'da her `main` gönderiminde **Actions > Android APK** iş akışı APK'yı derler; *Artifacts* altındaki
`hakkari-lig-apk` dosyasını indirip telefonlara kurun. Supabase'e bağlamak için repo ayarlarında
**Secrets and variables > Actions** altına `SUPABASE_URL` ve `SUPABASE_ANON_KEY` ekleyin.

Yerelde:
```bash
flutter pub get
flutter test
flutter build apk --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

### 3. YouTube
Ligin kanalında bir kez canlı yayın izni açılmalı (ilk seferde 24 saate kadar sürebilir).
YouTube Studio > Canlı yayın > *Yayın anahtarı*nı ana telefona girin. Yayın başlayınca video
bağlantısını *Skor paneli*nden maça ekleyin; izleyiciler uygulamada izler.

## Bilinen sınırlar
- Çoklu kamera şimdilik yalnız Android'de.
- Telefon hotspot'unun açık alanda menzili sınırlı; kameralar uzaksa taşınabilir Wi-Fi modem kullanın.
- Ana telefon 4 görüntüyü aynı anda çözer: orta-üst segment bir telefon önerilir.
