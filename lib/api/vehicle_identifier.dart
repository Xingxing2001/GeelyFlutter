import 'package:encrypt/encrypt.dart' as aes;

/// Official vehicle gateway header: AES-CBC, PKCS7 padding, Base64 output.
String encryptVehicleIdentifier(String vin, String key, String iv) =>
    aes.Encrypter(
      aes.AES(aes.Key.fromUtf8(key), mode: aes.AESMode.cbc, padding: 'PKCS7'),
    ).encrypt(vin, iv: aes.IV.fromUtf8(iv)).base64;
