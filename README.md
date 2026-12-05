# HT400 Akıllı Oda Termostatı & ESP-01S Kombi Röle Sistemi (`esp-home-ihs-kombi`)

Bu proje, **General Life (Isıpark) HT400** kablosuz oda termostatının kapalı kaynak bulut sunucusuna (`ht400server.isipark.com.tr`) ve sorunlu 868 MHz RF alıcı eşleşmesine olan bağımlılığını tamamen ortadan kaldırarak, cihazı **%100 yerel ağ (Wi-Fi) + ESPHome + Home Assistant** tabanlı iki modüllü bir akıllı kombi kontrol sistemine dönüştürür.

> **Hızlı Başlangıç:** Doğrudan hazır `.bin` firmware dosyalarını yüklemek ve kablo/pin bağlantılarını görmek için [**KURULUM.md**](KURULUM.md) rehberine geçebilirsiniz.

---

## 1. Sistem Mimarisi

```text
┌─────────────────────────────┐         Wi-Fi (Home Assistant API)         ┌─────────────────────────────┐
│  MODÜL 1: ODA TERMOSTATI    │ ◄────────────────────────────────────────► │      HOME ASSISTANT         │
│  (HT400 + ESP-01 + ATmega)  │                                            │  (Otomasyon & Termostat)    │
└─────────────────────────────┘                                            └──────────────┬──────────────┘
       │  UART (9600 Baud)                                                                │
       ▼                                                                                  ▼
  Sıcaklık Okuma + RGB LED                                                   Wi-Fi (Home Assistant API)
                                                                                          │
                                                                           ┌──────────────▼──────────────┐
                                                                           │  MODÜL 2: KOMBİ RÖLE MODÜLÜ │
                                                                           │  (ESP-01S + 1 Kanal Röle)   │
                                                                           └──────────────┬──────────────┘
                                                                                          │ Kuru Kontak (COM/NO)
                                                                                          ▼
                                                                                       [KOMBİ]
```

1. **Modül 1 — Oda Termostatı (`ht400-oda-termostati`):**
   - HT400 oda ünitesinin içindeki soketli **ESP-01 (ESP8266EX 1MB)** modülüne yüklenir.
   - Anakart üzerindeki **ATmega328PB** mikrodenetleyicisi ile `9600 baud` UART üzerinden konuşarak ham sensör sıcaklığını okur, doğrusal kalibrasyon uygular ve HT400 üzerindeki RGB LED'i yönetir.
   - Hem kendi üzerinde yerleşik bir `climate` (termostat) kontrolcüsü barındırır hem de anlık sıcaklığı Home Assistant'a aktarır.

2. **Modül 2 — Kombi Tetikleyici Röle (`esp01s-kombi-role`):**
   - Kombi yanına bağlanan **ESP8266 ESP-01S Tek Kanallı Wi-Fi Röle Modülü**'ne yüklenir.
   - Kombinin oda termostatı kuru kontak uçlarını (`COM` / `NO`) açıp kapatır.
   - Piyasadaki farklı röle kartı donanımlarını tek yazılımda destekler: `GPIO0 Active-Low`, `GPIO0 Active-High` ve `STC15 0xA0` UART seri röle protokolü.
   - Elektrik kesintilerinden sonra kombinin kontrolsüz çalışmaması için `ALWAYS_OFF` güvenlik moduyla başlar.

---

## 2. Donanım ve İşlemci Detayları

### A. HT400 Oda Ünitesi (`ISIPARK HT400 V1.0`)
| Bileşen | Model / Özellik | Açıklama |
| :--- | :--- | :--- |
| **Kart Revizyonu** | `ISIPARK HT400 V1.0` | Çift katmanlı ana kontrol kartı |
| **Ana Mikrodenetleyici (MCU)** | Atmel `ATmega328PB-AU` (QFP-32) | Sıcaklık okuma, buton algılama, RGB LED sürme ve RF yönetimi |
| **Wi-Fi Modülü** | `ESP-01` (`ESP8266EX`, 26 MHz kristal, 1 MB SPI Flash) | 2x4 pin soketli, ATmega ile UART üzerinden haberleşir |
| **RF Alıcı/Verici (Devre Dışı)** | `Si4438` (`RF4438`, 30.000 MHz kristal, 868 MHz) | Orijinal alıcı kutusu ile haberleşen modül (bu projede bypass edilir) |
| **Güç Beslemesi** | Micro-USB 5V DC → `AMS1117-3.3` | Kart içi 3.3V LDO regülatör |
| **Göstergeler & Girişler** | Ortak Katot/Anot `RGB LED` + 2 adet fiziksel buton | LED durumu UART komutları (`LED:x#`) ile yönetilir |

### B. ESP-01 / ESP-01S Pin Dizilimi (2x4 Header)
```text
        [Anten Tarafı]
  ┌───────────────────────┐
  │  TX (GPIO1)   GND     │
  │  CH_PD (EN)   GPIO2   │
  │  RST          GPIO0   │
  │  3.3V (VCC)   RX(GPIO3)│
  └───────────────────────┘
```
- **ESP-01 (HT400 İçi):** `TX (GPIO1)` ve `RX (GPIO3)` doğrudan `ATmega328PB` UART hattına bağlıdır.
- **ESP-01S Röle Modülü:** Standart kartlarda röle **`GPIO0`** (Active-Low), dahili mavi durum LED'i **`GPIO2`** (Active-Low) pinine bağlıdır. Seri kontrollü (`STC15F104W`) kartlarda ise `TX/RX` üzerinden `9600 baud` hex komutları kullanılır.

---

## 3. Teknik İncelemeler, Tahminler ve Çözdüğümüz Aşamalar

Bu projenin ortaya çıkış sürecinde karşılaşılan donanım/yazılım sorunları ve adım adım yapılan tersine mühendislik (reverse-engineering) çalışmaları aşağıdadır:

### Aşama 1: 868 MHz RF Eşleşme (Pairing) Sorunu ve Teşhis
- **Sorun:** Orijinal cihazda veya ilk ESPHome denemelerinde "Canlı Eşleştir" (`RF_PAIRING#`) komutu gönderildiğinde sistem hemen "Eşleşti" (`RID: xxxx`) bilgisi döndürüyor gibi görünse de alıcı kutuda buton basılı tutulduğunda yeşil eşleşme ışığı yanmıyor, yalnızca mavi/kırmızı ışık görülüyordu.
- **İnceleme ve Tahminimiz:**
  - `Si4438` (868 MHz) RF modülü doğrudan ESP8266'ya değil, `ATmega328PB` mikrodenetleyicisine bağlıdır.
  - Alıcı kutu ile termostat arasındaki eşleşme kimliği (`UID` ve `RID`), ATmega EEPROM'unda ve alıcı kutunun kendi MCU'sunda kapalı kaynak bir senkronizasyonla tutulmaktadır.
  - ESP tarafından `RF_PAIRING#` gönderildiğinde ATmega bunu `SUCCESS#` ile onaylasa bile, alıcı kutunun donanım kimliği (`RID`) eşleşmediği veya frekans/protokol senkronu bozulduğu için röle tetiklenmemekteydi.
- **Karar:** 868 MHz RF katmanına ve kapalı bulut sunucusuna bağımlılığı tamamen bırakıp, kombi yanına ikinci bir Wi-Fi röle modülü (`ESP-01S`) koyarak iletişimi Home Assistant üzerinden %100 kontrol edilebilir hale getirdik.

### Aşama 2: Orijinal Firmware (`HT400_original_1MB.bin`) ve UART Protokolünün Çözülmesi
Orijinal cihazdan çekilen 1 MB flash yedeği ve açık kaynaklı `ignisf/ht400` çalışması incelenerek **ESP8266 ↔ ATmega328PB** arasındaki `9600 Baud (8N1)` UART protokolü tamamen haritalandı. Tüm paketler `#` karakteri ile biter:

| Yön | Paket / Komut | Açıklama |
| :--- | :--- | :--- |
| `MCU -> ESP` | `HelloESP#` | ATmega açılışta veya resetlendiğinde el sıkışma başlatır. |
| `ESP -> MCU` | `HelloArduino#` | ESP'nin el sıkışma yanıtı. |
| `MCU -> ESP` | `id=<SSID>&pw=<PASS>&uid=<UID>&rid=<RID>&rfp=<0/1>#` | ATmega EEPROM'unda kayıtlı kimlik ve ağ bilgilerini gönderir. |
| `ESP -> MCU` | `SUCCESS#` | Konfigürasyon ve sıcaklık raporlarını onaylar. |
| `ESP -> MCU` | `LOOPDATA#` | Her 2 saniyede bir ATmega'dan sıcaklık ve buton durumunu ister. |
| `MCU -> ESP` | `TEMP:27.53RF:0#` | Ham sensör sıcaklığı (`TEMP`) ve buton bayrağı (`RF:0` / `RF:1`). |
| `ESP -> MCU` | `ESPISALIVE#` | Her `TEMP:` cevabından sonra `SUCCESS#` ile birlikte gönderilen canlılık sinyali. |
| `ESP -> MCU` | `RF_MSG U_now:0S:1#` | Isıtma AÇIK komutu (`S:1`). |
| `ESP -> MCU` | `RF_MSG U_now:0S:2#` | Isıtma KAPALI komutu (**Önemli bulgu:** `0` değil **`2`** kullanılır!). |
| `ESP -> MCU` | `LED:8#` / `LED:1#` / `LED:4#` / `LED:0#` | RGB LED kontrolü (`8`: Yeşil, `1`: Mavi, `4`: Kırmızı/Mor, `0`: Kapalı). |

### Aşama 3: Geliştirilen C++ Bileşeni (`components/ht400/`) ve ESPHome 2026 Uyumu
- **Değişken Uzunluklu `TEMP:` Ayrıştırma:** Orijinal bazı kodlar sabit karakter uzunluğu beklerken, `ht400.cpp` içinde `TEMP:` ve `RF:` etiketlerini dinamik arayan güvenli ayrıştırıcı yazıldı.
- **Otomatik Yeniden El Sıkışma (Recovery):** ATmega herhangi bir anda yeniden başlar ve `HelloESP#` gönderirse, ESP'nin durum makinesi (`State`) hangi aşamada olursa olsun el sıkışmayı sıfırlayıp (`HelloArduino#`) bağlantıyı kesintisiz kurtarır.
- **RGB LED Kontrolü Eklendi:** `set_led_state(int)` fonksiyonu eklenerek ısıtma isteğinde Mavi (`1`), beklemede Yeşil (`8`) veya kapatma (`0`) komutlarının Home Assistant'tan kontrol edilebilmesi sağlandı.
- **ESPHome 2026 Şema Güncellemesi:** Eski ESPHome sürümlerinde kullanılan `switch.SWITCH_SCHEMA`, `sensor.SENSOR_SCHEMA` ve `@coroutine / yield` yapısı, güncel ESPHome 2026+ ile uyumlu `switch.switch_schema()`, `sensor.sensor_schema()` ve `async def to_code()` sözdizimine taşındı.

### Aşama 4: Ham Sıcaklık Sensörü Kalibrasyonu
- ATmega'nın UART üzerinden bildirdiği `TEMP:` değeri ham ADC/NTC dönüşümüdür ve gerçek oda sıcaklığından yaklaşık `10°C` yüksek okunmaktadır (ör. `27.53` ham değer → `17.92 °C` gerçek sıcaklık).
- İki referans noktasından doğrusal kalibrasyon uygulanmıştır:
  - $17.73 \longrightarrow 7.65^\circ\text{C}$
  - $31.28 \longrightarrow 21.81^\circ\text{C}$
  - **Formül:** $T_{\text{gerçek}} = 1.04502 \times T_{\text{ham}} - 10.878$
- Ek olarak anlık sensör dalgalanmalarını yumuşatmak için 6 örnekli kayan ortalama filtresi (`sliding_window_moving_average`) eklenmiştir.

### Aşama 5: Flash Bellek `sec fd error` Sorunu ve Çözümü
- **Sorun:** Bazı ESP-01 modüllerinde yazılım başarıyla yüklendiği ve hash doğrulaması geçtiği halde cihaz Wi-Fi'ye bağlanamıyor, `74880 baud` seri konsoldan sürekli `sec fd error` hatası basıyordu.
- **Teşhis:** ESP8266 SDK'sı 1 MB flash düzeninde Wi-Fi ve RF kalibrasyon verilerini flash belleğin sonundaki `0xFD000` (`0xFB000–0xFFFFF`) sektörlerinde saklar. Bazı eski/klon çiplerde (ör. `EN25Q80`) bu üst sektörlerin fiziksel olarak bozuk veya yazma korumalı olduğu (`MD5 mismatch`) tespit edildi.
- **Çözüm:**
  1. Sağlam 1 MB modüllerde (`board: esp01_1m`) yükleme sırasında `0xFB000–0xFFFFF` alanı `0xFF` ile temizlenerek temiz başlangıç sağlandı.
  2. Üst sektörleri arızalı modüller için yazılımın `512KB` (`board: esp01`) bellek haritasıyla derlenmesi gerektiği doğrulandı (bu durumda Wi-Fi sektörü sağlam olan `0x7D000` adresine taşınır).

---

## 4. Örnek Anonimleştirilmiş Çalışma Logları

Aşağıda, cihazların çalışırken ürettiği gerçek logların kişisel verilerden (IP, MAC, Wi-Fi SSID) arındırılmış örnekleri yer almaktadır:

**Modül 1 (`ht400-oda-termostati`) UART & Sıcaklık Logu:**
```text
[D][ht400:185]: MCU->ESP: TEMP:27.53RF:0
[D][ht400:097]: ESP->MCU: SUCCESS#
[D][ht400:097]: ESP->MCU: ESPISALIVE#
[D][ht400:093]: HT400 Init State changed to 2
[D][ht400:140]: Raw Temperature updated to: 27.530001
[D][ht400:150]: RF Pairing flag: 0
[D][sensor:093]: 'Oda Sicakligi': Sending state 17.92253 °C with 2 decimals of accuracy
[D][ht400:093]: HT400 Init State changed to 3
[D][ht400:097]: ESP->MCU: LOOPDATA#
```

**ESP-01 Flash Yazma Doğrulama Logu (Örnek):**
```text
Detecting chip type... ESP8266
Chip type:          ESP8266EX
Features:           Wi-Fi, 160MHz
Crystal frequency:  26MHz
MAC:                XX:XX:XX:XX:XX:XX
Detected flash size: 1MB
...
Wrote 406208 bytes (288919 compressed) at 0x00000000 in 28.3 seconds
Verifying written data...
Hash of data verified.
```

---

## 5. Depo İçeriği ve Dosya Açıklamaları

```text
esp-home-ihs-kombi/
├── README.md                                        # Bu teknik inceleme ve mimari belgesi
├── KURULUM.md                                       # Adım adım donanım, flashlama ve HA kurulum rehberi
├── ht400-oda-termostati.yaml                        # Modül 1 (HT400 Oda Termostatı) ESPHome kaynak dosyası
├── esp01s-kombi-role.yaml                           # Modül 2 (ESP-01S Kombi Rölesi) ESPHome kaynak dosyası
├── secrets.example.yaml                             # Kendi derlemeniz için örnek Wi-Fi kimlik dosyası
├── homeassistant_paket.yaml                         # Home Assistant otomasyon ve generic_thermostat paketi
├── yukle.sh                                         # macOS/Linux için otomatik esptool yükleme betiği
├── components/
│   └── ht400/                                       # Geliştirilmiş HT400 UART C++ ESPHome bileşeni
│       ├── __init__.py                              # Bileşen kaydı ve UART bağlantısı
│       ├── ht400.h                                  # C++ sınıf ve durum tanımları
│       ├── ht400.cpp                                # UART protokolü, ayrıştırma ve LED kontrolü
│       ├── sensor/__init__.py                       # ESPHome 2026 uyumlu sıcaklık sensörü şeması
│       └── switch/__init__.py                       # ESPHome 2026 uyumlu ısıtma anahtarı şeması
└── firmware/
    ├── 0_HT400_orijinal_fabrika_1MB.bin             # Orijinal HT400 fabrika yazılımı yedeği (1 MB)
    ├── 1_ht400_oda_termostati_firmware.bin          # Modül 1 hazır firmware (Captive Portal AP kurulumlu)
    └── 2_esp01s_kombi_role_firmware.bin             # Modül 2 hazır firmware (Captive Portal AP kurulumlu)
```

### Firmware Dosyalarının Açıklaması

1. **`firmware/0_HT400_orijinal_fabrika_1MB.bin` (Orijinal Fabrika Yazılımı — 1 MB)**
   - Cihazdan çıkarılan ham fabrika yedeğidir. Kişisel Wi-Fi bilgisi içermez (orijinal sistem Wi-Fi bilgilerini ATmega EEPROM'unda saklar). Cihazı eski orijinal haline döndürmek isteyenler için saklanmıştır.
2. **`firmware/1_ht400_oda_termostati_firmware.bin` (Geliştirilen Modül 1 — Oda Termostatı)**
   - HT400 içindeki ESP-01 modülüne yüklenir. Kişisel Wi-Fi bilgisi **içermez**; ilk açılışta `HT400-Termostat-Setup` adında bir Wi-Fi erişim noktası (Captive Portal) açar, böylece kendi ev ağınıza kolayca bağlayabilirsiniz.
3. **`firmware/2_esp01s_kombi_role_firmware.bin` (Geliştirilen Modül 2 — Kombi Rölesi)**
   - Kombi yanındaki ESP-01S tek kanallı röle modülüne yüklenir. Kişisel Wi-Fi bilgisi **içermez**; ilk açılışta `Kombi-Role-Setup` Wi-Fi ağı üzerinden kendi ağınıza bağlanır.

---

## 6. Lisans ve Sorumluluk Reddi

Bu proje açık kaynaklı olarak eğitim ve kişisel otomasyon amacıyla paylaşılmıştır. Kombi elektrik ve kuru kontak bağlantıları yaparken cihazın ana sigortasını kapatmanız önerilir. Tüm donanım değişiklikleri kullanıcının kendi sorumluluğundadır.
