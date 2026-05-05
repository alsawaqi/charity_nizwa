import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/donation.dart';
import '../config/app_config.dart';

class ApiDonation {
  static String get baseUrl => AppConfig.apiBaseUrl;

  Future<List<Donation>> getDonations() async {
    var urlDonations = 'donations';

    final response = await http.get(
      Uri.parse('$baseUrl/$urlDonations'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      List<dynamic> data = json.decode(response.body);
      return data.map((json) => Donation.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load donations');
    }
  }

  Future<Donation> createDonation(Donation donation) async {
    var urlDonations = 'api/donations-bank-nizwa';

    final response = await http.post(
      Uri.parse('$baseUrl/$urlDonations'),
      body: json.encode(donation.toJson()),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 201) {
      final responseBody = json.decode(response.body);
      final data = responseBody['data'];
      final charity = data is Map<String, dynamic> ? data['charity'] : null;

      if (charity is Map<String, dynamic>) {
        return Donation.fromJson(charity);
      }

      return donation;
    } else {
      final errorBody = json.decode(response.body);
      throw Exception('Failed to create donation: ${errorBody['message']}');
    }
  }
}
