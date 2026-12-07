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

  test('searchPlaces parses geocoding results and encodes the query', () async {
    Uri? requestedUri;
    final service = WeatherService(
      client: MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          jsonEncode([
            {'name': 'New York', 'country': 'US', 'lat': 40.7, 'lon': -74.0},
            {'name': 'Bandung', 'lat': -6.9, 'lon': 107.6},
            {'name': 'Broken', 'lat': 'x', 'lon': 1},
          ]),
          200,
        );
      }),
      apiKey: 'test-key',
    );

    final places = await service.searchPlaces('  New York  ');
    expect(requestedUri?.path, '/geo/1.0/direct');
    expect(requestedUri?.queryParameters['q'], 'New York');
    expect(requestedUri?.queryParameters['limit'], '5');
    expect(places.length, 2);
    expect(places.first.name, 'New York');
    expect(places.first.country, 'US');
    expect(places.first.longitude, -74.0);
    expect(places.last.country, '');
    service.dispose();
  });

  test('searchPlaces rejects an empty query without a request', () async {
    var requested = false;
    final service = WeatherService(
      client: MockClient((_) async {
        requested = true;
        return http.Response('[]', 200);
      }),
      apiKey: 'test-key',
    );

    await expectLater(
      service.searchPlaces('   '),
      throwsA(isA<WeatherException>()),
    );
    expect(requested, isFalse);
    service.dispose();
  });
}
