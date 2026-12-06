import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearwhat/data/weather_service.dart';

void main() {
  test(
    'WeatherService uses device coordinates to fetch local weather',
    () async {
      Uri? requestedUri;
      final mockClient = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          jsonEncode({
            'main': {'temp': 28.6, 'feels_like': 31.2},
            'weather': [
              {'main': 'Clouds', 'description': 'scattered clouds'},
            ],
            'name': 'Bandung',
          }),
          200,
        );
      });
      final service = WeatherService(
        client: mockClient,
        apiKey: 'test-key',
        locationProvider: () async =>
            const WeatherCoordinates(latitude: -6.9, longitude: 107.6),
      );

      final weather = await service.getCurrentWeather();
      expect(requestedUri?.queryParameters['lat'], '-6.9');
      expect(requestedUri?.queryParameters['lon'], '107.6');
      expect(requestedUri?.queryParameters['units'], 'metric');
      expect(weather.city, 'Bandung');
      expect(weather.temperature, 28.6);
      expect(weather.condition, 'Clouds');
      service.dispose();
    },
  );

  test('WeatherService explains when the API key is missing', () async {
    var locationRequested = false;
    final service = WeatherService(
      client: MockClient((_) async => http.Response('', 200)),
      apiKey: '',
      locationProvider: () async {
        locationRequested = true;
        return const WeatherCoordinates(latitude: 0, longitude: 0);
      },
    );

    await expectLater(
      service.getCurrentWeather(),
      throwsA(isA<WeatherException>()),
    );
    expect(locationRequested, isFalse);
    service.dispose();
  });
}
