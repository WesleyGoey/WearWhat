import 'package:flutter_test/flutter_test.dart';
import 'package:wearwhat/data/app_state.dart';
import 'package:wearwhat/data/models.dart';

// Supabase belum di-init di tes: _sync menangkap error-nya, jadi state lokal tetap diuji.
void main() {
  // _sync membaca appMessengerKey saat error, jadi butuh binding Flutter.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AppState.instance.logout());

  test('setActivity stores by normalized date and activityOn reads it back', () {
    final state = AppState.instance;
    state.setActivity(DateTime(2026, 12, 7, 15, 30), DayActivity.work);

    expect(state.activityOn(DateTime(2026, 12, 7)), DayActivity.work);
    expect(state.activityOn(DateTime(2026, 12, 7, 8)), DayActivity.work);
    expect(state.activities.containsKey(DateTime(2026, 12, 7)), isTrue);
    expect(state.activityOn(DateTime(2026, 12, 8)), isNull);
  });

  test('setActivity overwrites the same day and null removes it', () {
    final state = AppState.instance;
    final day = DateTime(2026, 12, 7);
    state.setActivity(day, DayActivity.work);
    state.setActivity(day, DayActivity.gym);
    expect(state.activityOn(day), DayActivity.gym);

    state.setActivity(day, null);
    expect(state.activityOn(day), isNull);
    expect(state.activities, isEmpty);
  });

  test('logout clears activities', () {
    final state = AppState.instance;
    state.setActivity(DateTime(2026, 12, 7), DayActivity.date);
    state.logout();
    expect(state.activities, isEmpty);
  });
}
