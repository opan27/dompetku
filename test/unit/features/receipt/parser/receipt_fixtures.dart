// Fixture teks struk realistis untuk test parser struk pintar (T-45a).

/// Contoh desain 13-review-struk.
const designReceipt = '''
TOKO SERBA ADA
Jl. Melati No. 12, Bandung
Telp 022-1234567
18/12/2026 14:02  Kasir: Rina
Mi goreng 3x3.500        10.500
Roti tawar               16.900
Teh botol 2x5.000        10.000
Sabun cair 450ml         24.500
Tisu wajah               15.900
Subtotal                 77.800
Diskon                    2.000
TOTAL                    75.800
BCA                      75.800
Terima kasih
''';

/// Minimarket A (gaya Indomaret): kolom qty-harga-total, PPN di footer
/// (sudah termasuk), TUNAI/KEMBALI.
const minimarketA = '''
PT. INDOMARCO PRISMATAMA
INDOMARET MARGONDA
JL. MARGONDA RAYA NO. 12 DEPOK
NPWP 01.337.994.6-092.000
18.12.26-09:41 2.0.31 IDM-1234/KSR/01
AQUA 600ML      2   3,500    7,000
INDOMIE GRG     3   3,100    9,300
CHITATO 68G     1   9,200    9,200
HARGA JUAL :            25,500
TOTAL :                 25,500
TUNAI :                 50,000
KEMBALI :               24,500
PPN :                    2,527
TERIMA KASIH
''';

/// Minimarket B (gaya Alfamart): nama & qty beda baris, diskon item,
/// "Anda Hemat" di footer.
const minimarketB = '''
ALFAMART
ALFA TOWER LT.10-12 TANGERANG
NPWP: 01.336.238.9-054.000
Bon 1A2B3C Kasir: SITI
18-12-2026 19:05
ROTI TAWAR SARI
  1 x 15.900        15.900
SUSU UHT 1L
  2 x 19.000        38.000
Disc. Promo         -4.000
SABUN LIFEBUOY      1      8.500
Total Item 4
Total Belanja             58.400
Tunai                    100.000
Kembalian                 41.600
Anda Hemat                 4.000
''';

/// Resto + service + PB1, harga "Rp", qty "x3" & "2 @".
const restoTax = '''
RM SEDERHANA BINTARO
Jl. Bintaro Utama Sektor 3 No. 5
Telp (021) 7451234
Meja 12   Pax 3
Tgl 18/12/2026  Jam 12:35
Nasi Putih x3          Rp 21.000
Rendang Daging         Rp 32.000
Ayam Pop 2 @16.000     Rp 32.000
Es Teh Manis 3 x 6.000 Rp 18.000
Subtotal               Rp 103.000
Service 5%             Rp 5.150
PB1 10%                Rp 10.815
TOTAL                  Rp 118.965
Bayar QRIS             Rp 118.965
Terima kasih atas kunjungan Anda
''';

/// Diskon per item (baris negatif di bawah item).
const itemDiscount = '''
TOKO BUAH SEGAR
Jl. Pasar Baru 7
17/12/2026 08:15
Apel Fuji 1kg        45.000
  Diskon 10%         -4.500
Jeruk Medan          30.000
Pisang Cavendish     22.000
  Potongan           -2.000
SUBTOTAL             90.500
TOTAL                90.500
DEBIT BCA            90.500
''';

/// Berbagai format qty.
const qtyReceipt = '''
KOPI KENANGAN
Grand Indonesia Lt. 3
18/12/2026 15:20
2x Kopi Kenangan Mantan   38.000
Es Coklat 2X              44.000
Croissant 3 x 18.000      54.000
Air Mineral @ 8.000        8.000
Total                    144.000
GoPay                    144.000
''';

/// Struk jelek/blur: O terbaca 0, nama terpotong, sampah.
const blurry = '''
T0K0 MAKMUR
J1. Raya Bogor
18/12/2O26 1O:2O
Mie instan      3.5OO
.,;;'
Ro              8.000
Kpi susu        7,5
G@#\$ %%         12.000
T0TAL          19.000
''';

/// PPN tercetak tapi sudah termasuk harga.
const taxIncludedReceipt = '''
CAFE KITA
18/12/2026 20:10
Latte 2 x 25.000   50.000
Pasta              50.000
Subtotal          100.000
PPN 11%             9.910
TOTAL             100.000
OVO               100.000
''';
