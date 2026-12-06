class WeatherConfig {
  WeatherConfig._();

  static const openWeatherApiKey = String.fromEnvironment(
    'OPENWEATHER_API_KEY',
  );
}
