import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 글자 하나를 기기에 기억하는 곳(서버에는 보내지 않습니다).
abstract class DeviceValue {
  Future<String?> read();
  Future<void> write(String value);
}

/// 기기 저장소의 [key] 자리. 앱을 다시 켜도 남습니다.
class StoredValue implements DeviceValue {
  const StoredValue(this.key);

  static const _storage = FlutterSecureStorage();

  final String key;

  @override
  Future<String?> read() => _storage.read(key: key);

  @override
  Future<void> write(String value) => _storage.write(key: key, value: value);
}
