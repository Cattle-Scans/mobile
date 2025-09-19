import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class LocationService {
  static Future<Map<String, dynamic>> getBestLocation() async {
    try {
      // 🔹 First try GPS
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      return {
        "latitude": pos.latitude,
        "longitude": pos.longitude,
        "accuracy": pos.accuracy,
        "source": "gps",
      };
    } catch (_) {
      // 🔹 If GPS fails, fallback to IPInfo API
      try {
        final token = dotenv.env["IPINFO_TOKEN"];
        if (token == null || token.isEmpty) {
          throw Exception("Missing IPINFO_TOKEN in .env");
        }

        final res =
            await http.get(Uri.parse("https://ipinfo.io/json?token=$token"));
        if (res.statusCode != 200) {
          throw Exception("IPInfo API failed");
        }

        final data = jsonDecode(res.body);
        final parts = (data["loc"] as String).split(",");
        return {
          "latitude": double.parse(parts[0]),
          "longitude": double.parse(parts[1]),
          "accuracy": 50000, // ~50km accuracy
          "source": "ip",
        };
      } catch (e) {
        // 🔹 Final fallback → return default India center
        return {
          "latitude": 20.5937,
          "longitude": 78.9629,
          "accuracy": 999999,
          "source": "default",
        };
      }
    }
  }
}
