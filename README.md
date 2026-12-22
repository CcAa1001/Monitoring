# Monitoring

### Monitoring untuk Android

[**Unduh Monitoring 0.2.5 (APK, 74,8 MB)**](https://ccaa1001.github.io/Monitoring/Monitoring-0.2.5.apk)

Cek stok barang, sambungkan pemindai QR ke PC, dan lihat riwayat peminjaman di HP.

- Android 7.0 atau lebih baru (ARM, ARM64, x86-64).
- Memerlukan internet dan akun Monitoring. Akses kamera digunakan untuk memindai QR.
- Paket Android `id.monitoring.inventaris` dapat dipasang berdampingan dengan Monitoring Uji.
- Versi aplikasi 0.2.5 (build 7) dengan antarmuka 21.3.

### Perubahan versi 0.2.5

- Pemindai membuka kamera belakang melalui Camera2 dan membaca QR di perangkat dengan ZXing.
- Jika kamera gagal dimulai, aplikasi dapat mencoba pemindai cadangan. Kode CAM-25 membantu mengidentifikasi kendala yang masih terjadi.
- Kompatibilitas dengan kamera fisik POCO X8 Pro Max masih perlu dikonfirmasi.

### Cara memasang

1. Buka tautan APK di atas dari HP Android.
2. Buka berkas dari folder Unduhan dan periksa sumbernya. Jika diminta, izinkan pemasangan dari aplikasi yang sedang digunakan, lalu nonaktifkan kembali setelah selesai.
3. Pilih **Perbarui** jika versi sebelumnya sudah terpasang atau **Instal** untuk pemasangan pertama, dan masuk dengan akun dari pengelola inventaris.
4. Untuk pemindaian, buka [Monitoring di komputer](https://monitoring-app-web.web.app/) dan pilih **Hubungkan HP**. Di HP, buka **Pemindai** lalu pindai QR di komputer.

SHA-256 APK tersedia di [berkas SHA256SUMS.txt](https://ccaa1001.github.io/Monitoring/SHA256SUMS.txt). Sidik jari SHA-256 sertifikat penandatangan adalah `2cf84cc567859d7520f69e536696dc10369d20da76283fba7bccf1da493e1725`.

### Tampilan aplikasi

<img alt="Monitoring - mobile" src="assets/mobile.png" width="22%">
<img alt="Monitoring - mitems" src="assets/mitems.png" width="22%">
<img alt="Monitoring - scan" src="assets/scan.png" width="22%">
<img alt="Monitoring - mhistory" src="assets/mhistory.png" width="22%">
