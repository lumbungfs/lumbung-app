// The words of the app. The code is written in English, this file has the Indonesian for it.
// test/words_test.dart fails when a text is missing here.

/// Set by Session, which also remembers it.
bool indonesian = false;

/// [english] in the language of the app. Every `{}` is replaced by the next one of [args].
String tr(String english, [List<Object> args = const []]) {
  var i = 0;
  return (indonesian ? words[english] ?? english : english).replaceAllMapped('{}', (_) => i < args.length ? '${args[i++]}' : '{}');
}

const words = {
  // Menu and lists
  'Recent': 'Terbaru',
  'Photos': 'Foto',
  'Videos': 'Video',
  'Music': 'Musik',
  'Documents': 'Dokumen',
  'Folders': 'Folder',
  'Archives': 'Arsip',
  'Code': 'Kode',
  'All types': 'Semua jenis',
  'Storage': 'Penyimpanan',
  '{} free of {}': 'Sisa {} dari {}',
  'Light mode': 'Mode terang',
  'Dark mode': 'Mode gelap',
  'Log out': 'Keluar',
  'Open menu': 'Buka menu',
  'Back': 'Kembali',
  'Search': 'Cari',
  'Clear search': 'Hapus pencarian',
  'Add': 'Tambah',
  'Show only': 'Tampilkan hanya',
  'Sort': 'Urutkan',
  'Show as list': 'Tampilkan sebagai daftar',
  'Show as grid': 'Tampilkan sebagai kotak',
  'Newest first': 'Terbaru dulu',
  'Oldest first': 'Terlama dulu',
  'Name A to Z': 'Nama A ke Z',
  'Name Z to A': 'Nama Z ke A',
  'Largest first': 'Terbesar dulu',
  'The server has no storage yet': 'Server belum punya penyimpanan',
  'Could not load more files.': 'Gagal memuat file berikutnya.',
  'Nothing found': 'Tidak ditemukan',
  'Nothing here': 'Belum ada isinya',
  'This folder is empty': 'Folder ini kosong',

  // Actions
  'Open': 'Buka',
  'Download': 'Unduh',
  'Rename': 'Ganti nama',
  'Show in folder': 'Tampilkan di folder',
  'Delete': 'Hapus',
  'Cancel': 'Batal',
  'Try again': 'Coba lagi',
  'Close': 'Tutup',
  'Actions for {}': 'Tindakan untuk {}',
  'Upload files': 'Unggah file',
  'New folder': 'Folder baru',
  'Untitled folder': 'Folder tanpa nama',
  'Create': 'Buat',
  'Could not create "{}"': 'Gagal membuat "{}"',
  'Could not rename "{}"': 'Gagal mengganti nama "{}"',
  'Could not delete "{}"': 'Gagal menghapus "{}"',
  'Delete "{}"?': 'Hapus "{}"?',
  'This cannot be undone.': 'Tindakan ini tidak bisa dibatalkan.',
  'Everything inside the folder is deleted too. This cannot be undone.': 'Semua isi folder ikut terhapus. Tindakan ini tidak bisa dibatalkan.',
  'Use a name without slashes.': 'Pakai nama tanpa garis miring.',
  'Log out now?': 'Keluar sekarang?',
  'Files are still being uploaded or downloaded. They will stop.': 'Masih ada file yang diunggah atau diunduh. Prosesnya akan berhenti.',

  // Uploads and downloads
  'Saved to Download': 'Tersimpan di Download',
  '"{}" already exists': '"{}" sudah ada',
  'Replace files that already exist?': 'Timpa file yang sudah ada?',
  'Replace': 'Timpa',
  'Skip': 'Lewati',
  'Uploading': 'Mengunggah',
  'Downloading': 'Mengunduh',
  '{} more waiting': '{} lagi menunggu',
  'Not uploaded: {} ({})': 'Gagal diunggah: {} ({})',
  'Not downloaded: {} ({})': 'Gagal diunduh: {} ({})',
  ' and {} more': ' dan {} lainnya',
  'Dismiss': 'Tutup',
  'The name contains forbidden characters': 'Namanya berisi karakter yang dilarang',
  'Cancelled': 'Dibatalkan',
  'Could not save to the Download folder': 'Gagal menyimpan ke folder Download',
  'A file with this name already exists': 'File dengan nama ini sudah ada',
  'The disk on the server is full': 'Disk di server penuh',
  'Connection lost': 'Koneksi terputus',
  'The server refused it ({})': 'Ditolak server ({})',

  // Viewer
  'Play': 'Putar',
  'Pause': 'Jeda',
  'Page {}': 'Halaman {}',
  'Open with another app': 'Buka dengan aplikasi lain',
  'Could not play or show this file here.': 'File ini tidak bisa diputar atau ditampilkan di sini.',
  'Could not show this file here.': 'File ini tidak bisa ditampilkan di sini.',
  'No app on this phone can open this file.': 'Tidak ada aplikasi di HP ini yang bisa membuka file ini.',
  'Could not load this file.': 'Gagal memuat file ini.',

  // Login
  'Log in to your storage': 'Masuk ke penyimpananmu',
  'Server address': 'Alamat server',
  '{} or {}': '{} atau {}',
  'Password': 'Kata sandi',
  'Show password': 'Tampilkan kata sandi',
  'Hide password': 'Sembunyikan kata sandi',
  'Stay logged in for 7 days': 'Tetap masuk selama 7 hari',
  'Log in': 'Masuk',
  'Logging in…': 'Sedang masuk…',
  'Enter the address of your server.': 'Isi alamat servermu.',
  'Enter your password.': 'Isi kata sandimu.',
  'Please log in again.': 'Silakan masuk lagi.',
  'Locked while you were away.': 'Terkunci selama kamu pergi.',
  '{}. Check the address, and that your server is on.': '{}. Periksa alamatnya, dan pastikan servermu menyala.',

  // Problems
  'Something went wrong': 'Terjadi kesalahan',
  'Cannot open your files': 'File kamu tidak bisa dibuka',
  '{}. Please check your server. Make sure it is on and has internet, then try again.':
      '{}. Periksa servermu. Pastikan menyala dan terhubung ke internet, lalu coba lagi.',
  'The answer of the server makes no sense': 'Jawaban server tidak bisa dibaca',
  'The server is taking too long to answer': 'Server terlalu lama menjawab',
  'Cannot reach the server': 'Server tidak bisa dihubungi',
  'The server is not answering': 'Server tidak menjawab',
  'Server error ({})': 'Kesalahan server ({})',
  'Please log in again': 'Silakan masuk lagi',
  'Wrong password': 'Kata sandi salah',
  'This is not a valid address': 'Alamatnya tidak valid',
  'This name is already taken': 'Nama ini sudah dipakai',
  'No Lumbung server at this address. Use the address of the server, not of the website.':
      'Tidak ada server Lumbung di alamat ini. Pakai alamat server, bukan alamat situs webnya.',
  'too many attempts, try again in a minute': 'terlalu banyak percobaan, coba lagi sebentar lagi', // the server says it

  // Dates
  'Today, {}': 'Hari ini, {}',
  'Yesterday': 'Kemarin',
  'Jan': 'Jan',
  'Feb': 'Feb',
  'Mar': 'Mar',
  'Apr': 'Apr',
  'May': 'Mei',
  'Jun': 'Jun',
  'Jul': 'Jul',
  'Aug': 'Agu',
  'Sep': 'Sep',
  'Oct': 'Okt',
  'Nov': 'Nov',
  'Dec': 'Des',
};
