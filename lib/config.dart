/// Alamat default API. Bisa diubah di layar masuk (ikon server) tanpa build ulang.
///
/// - Emulator Android  : http://10.0.2.2:8090/api   (default)
/// - HP asli           : http://IP-LAPTOP:8090/api  (satu WiFi dengan laptop)
/// - iOS simulator     : http://localhost:8090/api
const String kDefaultApiBase =
    String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:8090/api');
