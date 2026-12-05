# Kurulum ve Yükleme Rehberi (`KURULUM.md`)

Bu rehber, derleme yapmadan doğrudan `firmware/` klasöründeki hazır `.bin` dosyalarını ESP modüllerinize yüklemeniz, pin bağlantılarını doğru yapmanız ve Home Assistant ile çalıştırmanız için hazırlanmıştır.

---

## 1. Gerekli Malzemeler

1. **General Life / Isıpark HT400 Oda Termostatı** (içindeki soketli `ESP-01` modülü)
2. **ESP-01S Tek Kanallı Röle Modülü** (5V beslemeli röle kartı + `ESP-01S` Wi-Fi modülü)
3. **USB-TTL Programlayıcı** (CH340 / CP2102 veya üzerinde PROG butonu olan ESP-01 USB adaptörü)
4. Jumper kablolar (Boot modu için `GPIO0` ile `GND` arasını kısa devre etmek amacıyla)

---

## 2. Yükleme (Boot Modu) Pin Bağlantı Şeması

> **KRİTİK UYARI:** ESP-01 / ESP-01S modülleri **3.3V** ile çalışır. `VCC` pinine kesinlikle **5V** bağlamayın, aksi halde çip kalıcı olarak zarar görür.

### USB-TTL ↔ ESP-01 / ESP-01S Bağlantı Tablosu

| ESP-01 / ESP-01S Pini | USB-TTL Adaptör Pini | Açıklama |
| :--- | :--- | :--- |
| `3.3V (VCC)` | `3.3V` | Güç beslemesi (Kesinlikle 5V vermeyin!) |
| `GND` | `GND` | Ortak toprak |
| `TX (GPIO1)` | `RX` | Çapraz bağlanır |
| `RX (GPIO3)` | `TX` | Çapraz bağlanır |
| `CH_PD (EN)` | `3.3V` | Çipin aktif olması için 3.3V'a bağlanmalı (bazı adaptörlerde dahili bağlıdır) |
| **`GPIO0`** | **`GND`** | **Yalnızca yazılım yüklerken** takılır. Yükleme bitince çıkarılmalıdır! |

```text
   ESP-01 (Üstten Görünüm - Soket Pinleri)
   ┌─────────────────────────────┐
   │  [TX]   (1)     (2)  [GND]  │ ◄── Yüklemede GPIO0 ile birleştirin
   │  [CH_PD](3)     (4)  [GPIO2]│
   │  [RST]  (5)     (6)  [GPIO0]│ ◄── Yüklemede GND'ye bağlayın
   │  [3.3V] (7)     (8)  [RX]   │
   └─────────────────────────────┘
```

---

## 3. Hazır Firmware Dosyalarının Doğrudan Yüklenmesi

Depodaki hazır `.bin` dosyaları **kişisel Wi-Fi bilgisi içermez**. Kurulumdan sonra ilk açılışta kendi telefonunuzdan/bilgisayarınızdan Wi-Fi ağınızı seçebilirsiniz.

### Yöntem A: `esptool` ile Komut Satırından Yükleme (Windows / macOS / Linux)

Python ve `esptool` kurulu değilse yükleyin:
```bash
pip install esptool
```

**1. Modül 1 (HT400 Oda Termostatı ESP-01) Yükleme:**
*(macOS için port örneği: `/dev/cu.usbserial-1430`, Linux için: `/dev/ttyUSB0`, Windows için: `COM3`)*
```bash
esptool --port /dev/cu.usbserial-1430 --baud 115200 write-flash -fs 1MB -fm dout 0x0 \
  firmware/1_ht400_oda_termostati_firmware.bin
```

**2. Modül 2 (ESP-01S Kombi Röle Modülü) Yükleme:**
```bash
esptool --port /dev/cu.usbserial-1430 --baud 115200 write-flash -fs 1MB -fm dout 0x0 \
  firmware/2_esp01s_kombi_role_firmware.bin
```

*(İsteğe bağlı) HT400'ü orijinal fabrika yazılımına döndürmek isterseniz:*
```bash
esptool --port /dev/cu.usbserial-1430 --baud 115200 write-flash -fs 1MB -fm dout 0x0 \
  firmware/0_HT400_orijinal_fabrika_1MB.bin
```

### Yöntem B: Otomatik Betik (`yukle.sh`) ile Yükleme (macOS / Linux)
```bash
chmod +x yukle.sh
./yukle.sh 1   # Modül 1: HT400 Oda Termostatı
./yukle.sh 2   # Modül 2: ESP-01S Kombi Röle Modülü
```

### Yöntem C: Tarayıcıdan Kurulumsuz Yükleme (ESPHome Web)
1. Google Chrome veya Edge tarayıcısından **[web.esphome.io](https://web.esphome.io/)** adresini açın.
2. ESP modülünü Boot Modunda (`GPIO0 → GND`) USB'ye takın.
3. **CONNECT** butonuna tıklayıp seri portu seçin, ardından **INSTALL** seçeneğinden ilgili `.bin` dosyasını seçip yükleyin.

---

## 4. İlk Açılış ve Ev Wi-Fi Ağına Bağlama (Captive Portal)

1. Yükleme bittikten sonra **`GPIO0 → GND` bağlantısını kesinlikle çıkarın** ve modüle yeniden enerji verin.
2. Cihaz kayıtlı bir Wi-Fi ağı bulamadığı için kendi kurulum ağını (Access Point) açacaktır:
   - **Modül 1 (HT400):** Wi-Fi Adı: `HT400-Termostat-Setup` | Şifre: `ht400setup`
   - **Modül 2 (Röle):** Wi-Fi Adı: `Kombi-Role-Setup` | Şifre: `ht400setup`
3. Telefonunuzdan veya bilgisayarınızdan bu ağa bağlanın. Açılan kurulum sayfasında kendi ev Wi-Fi ağınızı seçip şifrenizi girin ve **Save** butonuna basın.
4. Cihaz yeniden başlayacak ve ev ağınıza bağlanacaktır. Artık tarayıcıdan şu adreslerle erişebilirsiniz:
   - Oda Termostatı: `http://ht400-oda-termostati.local`
   - Kombi Rölesi: `http://esp01s-kombi-role.local`

*(Not: İleride kodu kendiniz derlemek isterseniz `secrets.example.yaml` dosyasını `secrets.yaml` olarak kopyalayıp Wi-Fi bilgilerinizi yazdıktan sonra `esphome run ht400-oda-termostati.yaml` komutunu kullanabilirsiniz.)*

---

## 5. Fiziksel Donanım ve Kombi Bağlantısı

### Modül 1 (HT400 Oda Termostatı)
1. HT400 plastik kasasını açın ve programladığınız ESP-01 modülünü anakarttaki 2x4 sokete (orijinal yönünde, anten kenara bakacak şekilde) yerleştirin.
2. Micro-USB kablosu ile 5V adaptörden enerji verin.
3. Yaklaşık 10-15 saniye sonra ATmega328PB ile UART el sıkışması tamamlanacak ve oda sıcaklığı okunmaya başlayacaktır.

### Modül 2 (Kombi Yanı ESP-01S Röle Bağlantısı)
> **ELEKTRİK GÜVENLİĞİ:** Kombi klemens bağlantısı yapmadan önce kombinin bağlı olduğu **ana elektrik sigortasını kapatın**.

1. Programladığınız ESP-01S modülünü röle kartının soketine takın ve röle kartına 5V DC güç verin.
2. Kombi üzerindeki oda termostatı giriş klemensini bulun (genellikle fabrika çıkışında kısa bir **köprü kablosu** takılıdır).
3. Köprü kablosunu çıkarın ve iki kabloyu röle kartının **kuru kontak** çıkışlarına bağlayın:
   - **`COM`** (Ortak uç) → Kombi Termostat Klemensi 1
   - **`NO`** (Normalde Açık / Normally Open) → Kombi Termostat Klemensi 2
   *(**Dikkat:** `NC` ucunu kullanmayın! Elektrik kesildiğinde veya röle kapalıyken kombinin durması için mutlaka `COM` ve `NO` kullanılmalıdır.)*

---

## 6. Home Assistant Entegrasyonu

1. Home Assistant arayüzünde **Ayarlar → Cihazlar ve Hizmetler → `+ Entegrasyon Ekle` → `ESPHome`** yolunu izleyin.
2. Eğer cihazlar otomatik keşfedilmediyse **Host** alanına IP adreslerini veya `.local` adlarını (Port: `6053`) girerek iki cihazı da ekleyin:
   - `ht400-oda-termostati.local`
   - `esp01s-kombi-role.local`
3. **Otomasyon Ekleme:**
   - **Ayarlar → Otomasyonlar ve Sahneler → `+ Otomasyon Oluştur` → Sağ üst `⋮` → YAML olarak düzenle** adımlarını izleyerek [`homeassistant_paket.yaml`](homeassistant_paket.yaml) içindeki otomasyon bloğunu yapıştırın ve kaydedin.
   - Bu otomasyon sayesinde:
     - HT400 ısıtma istediğinde kombi rölesi otomatik açılır,
     - Hedef sıcaklığa ulaşıldığında röle kapanır,
     - Oda termostatının Wi-Fi bağlantısı 10 dakika boyunca kesilirse güvenlik amacıyla kombi rölesi otomatik kapatılır.

---

## 7. Sık Karşılaşılan Sorunlar ve Çözümleri

| Sorun | Sebep | Çözüm |
| :--- | :--- | :--- |
| `Failed to connect: No serial data received` | ESP8266 Boot modunda değil veya `TX/RX` ters değil | USB'yi çıkarın, `GPIO0 → GND` bağlantısını yapıp tekrar takın. `TX ↔ RX` çapraz olduğundan emin olun. |
| Cihaz açılıyor ama Wi-Fi yok, `74880 baud` portta sürekli `sec fd error` | Flash sonundaki Wi-Fi kalibrasyon sektörü (`0xFB000–0xFFFFF`) bozuk veya önceki yazılımdan kirli | Önce `0xFB000` bölgesini silin (`esptool erase-region 0xFB000 0x5000`). Düzelmezse çipin üst sektörleri arızalıdır; YAML içinde `board: esp01` (512KB) seçip derleyin. |
| Röle kartında ESP-01S Wi-Fi'ye bağlanmıyor | Bazı röle kartları açılışta `GPIO0` pinini GND'ye çekerek boot moduna sokar | `GPIO0` ile röle sürüş transistörü arasına `10kΩ` pull-up direnci ekleyin veya kartı değiştirin. |
| Home Assistant'ta cihaz görünmüyor | mDNS paketleri ağda (Docker/VLAN) filtreleniyor olabilir | Entegrasyon eklerken cihazın IP adresini (`192.168.x.x`) ve `6053` portunu elle girin. |
