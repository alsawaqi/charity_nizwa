import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/bank_device_credentials.dart';

class BankDeviceService {
  const BankDeviceService();

  Future<BankDeviceCredentials> resolveCredentials(String deviceCode) async {
    final normalizedCode = deviceCode.trim().toUpperCase();

    final response = await http.post(
      AppConfig.apiUri('/api/device-banks/resolve'),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'device_code': normalizedCode}),
    );

    final responseBody = response.body.isNotEmpty
        ? jsonDecode(response.body) as Map<String, dynamic>
        : <String, dynamic>{};

    if (response.statusCode == 200) {
      final data =
          responseBody['data'] as Map<String, dynamic>? ?? <String, dynamic>{};
      return BankDeviceCredentials.fromJson(data);
    }

    final message =
        responseBody['message']?.toString() ??
        'Failed to resolve bank device credentials.';
    throw Exception(message);
  }
}
