import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'weather_config.dart';

typedef WeatherLocationProvider = Future<WeatherCoordinates> Function();

class WeatherCoordinates {
  const WeatherCoordinates({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// Hasil pencarian kota (OpenWeather direct geocoding).
class WeatherPlace {
  const WeatherPlace({
    required this.name,
    required this.country,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String country;
  final double latitude;
  final double longitude;
}

class CurrentWeather {
  const CurrentWeather({
    required this.temperature,
    required this.feelsLike,
    required this.condition,
    required this.description,
    required this.city,
  });

  final double temperature;
  final double feelsLike;
  final String condition;
  final String description;
  final String city;
}

class WeatherException implements Exception {
  const WeatherException(this.message);

  final String message;

  @override
  String toString() => message;
}

class WeatherService {
  WeatherService({
    http.Client? client,
    String? apiKey,
    WeatherLocationProvider? locationProvider,
  }) : _client = client,
       _ownsClient = client == null,
       _apiKey = apiKey ?? WeatherConfig.openWeatherApiKey,
       _locationProvider = locationProvider ?? _getDeviceCoordinates;

  http.Client? _client;
  final bool _ownsClient;
  final String _apiKey;
  final WeatherLocationProvider _locationProvider;

  Future<CurrentWeather> getCurrentWeather() async {
    _requireApiKey();

    final coordinates = await _locationProvider();
    final uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
      'lat': coordinates.latitude.toString(),
      'lon': coordinates.longitude.toString(),
      'appid': _apiKey,
      'units': 'metric',
      'lang': 'en',
    });

    final decoded = await _fetchJson(uri);

    if (decoded is! Map<String, dynamic>) {
      throw const WeatherException(
        'The weather service returned an invalid response.',
      );
    }

    final main = decoded['main'];
    final weather = decoded['weather'];
    final city = decoded['name'];
    if (main is! Map<String, dynamic> ||
        main['temp'] is! num ||
        main['feels_like'] is! num ||
        weather is! List ||
        weather.isEmpty ||
        weather.first is! Map<String, dynamic> ||
        city is! String) {
      throw const WeatherException(
        'The weather service returned incomplete weather data.',
      );
    }

    final conditions = weather.first as Map<String, dynamic>;
    final condition = conditions['main'];
    final description = conditions['description'];
    if (condition is! String || description is! String) {
      throw const WeatherException(
        'The weather service returned incomplete weather data.',
      );
    }

    return CurrentWeather(
      temperature: (main['temp'] as num).toDouble(),
      feelsLike: (main['feels_like'] as num).toDouble(),
      condition: condition,
      description: description,
      city: city,
    );
  }

  void dispose() {
    if (_ownsClient) _client?.close();
  }

  /// Cari kota (maks 5 hasil) lewat OpenWeather direct geocoding.
  Future<List<WeatherPlace>> searchPlaces(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      throw const WeatherException('Type a city name to search.');
    }
    _requireApiKey();

    final decoded = await _fetchJson(
      Uri.https('api.openweathermap.org', '/geo/1.0/direct', {
        'q': q,
        'limit': '5',
        'appid': _apiKey,
      }),
    );
    if (decoded is! List) {
      throw const WeatherException(
        'The weather service returned an invalid response.',
      );
    }
    return [
      for (final e in decoded)
        if (e case {'name': String name, 'lat': num lat, 'lon': num lon})
          WeatherPlace(
            name: name,
            country: (e['country'] as String?) ?? '',
            latitude: lat.toDouble(),
            longitude: lon.toDouble(),
          ),
    ];
  }

  void _requireApiKey() {
    if (_apiKey.isEmpty) {
      throw const WeatherException(
        'OpenWeather API key is missing. Add OPENWEATHER_API_KEY to env.json.',
      );
    }
  }

  /// GET dan decode JSON, dengan pesan error yang sama untuk semua endpoint.
  Future<Object?> _fetchJson(Uri uri) async {
    late final http.Response response;
    try {
      final client = _client ??= http.Client();
      response = await client.get(uri).timeout(const Duration(seconds: 15));
    } on http.ClientException {
      throw const WeatherException(
        'Could not connect to the weather service. Check your internet connection.',
      );
    } on TimeoutException {
      throw const WeatherException(
        'The weather request timed out. Please try again.',
      );
    }

    if (response.statusCode != 200) {
      final message = switch (response.statusCode) {
        401 => 'OpenWeather rejected the API key. Check OPENWEATHER_API_KEY.',
        429 => 'The weather service is busy. Please try again later.',
        _ => 'Could not load weather (HTTP ${response.statusCode}).',
      };
      throw WeatherException(message);
    }

    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const WeatherException(
        'The weather service returned an invalid response.',
      );
    }
  }

  static Future<WeatherCoordinates> _getDeviceCoordinates() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const WeatherException(
          'Location is turned off. Turn it on and tap retry.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const WeatherException(
          'Location permission was denied. Allow location access and tap retry.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        throw const WeatherException(
          'Location permission is blocked. Enable it in app settings, then tap retry.',
        );
      }

      // iOS: kalau user memilih "Approximate Location", titik GPS meleset
      // beberapa km. Minta akses presisi sementara untuk sekali baca ini.
      try {
        if (await Geolocator.getLocationAccuracy() ==
            LocationAccuracyStatus.reduced) {
          await Geolocator.requestTemporaryFullAccuracy(
            purposeKey: 'WeatherNearby',
          );
        }
      } catch (_) {
        // Platform tanpa pengaturan ini (web/Android): lanjut dengan yang ada.
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return WeatherCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } on WeatherException {
      rethrow;
    } on TimeoutException {
      throw const WeatherException(
        'Could not determine your location in time. Please try again.',
      );
    } on PlatformException {
      throw const WeatherException(
        'Could not access your location. Check location permissions and try again.',
      );
    }
  }
}
