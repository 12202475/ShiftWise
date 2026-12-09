import 'package:shared_preferences/shared_preferences.dart';

import '../models/planner_data.dart';

class PlannerStorage {
  PlannerStorage({required this.read, required this.write});

  factory PlannerStorage.device() {
    const key = 'shiftwise.planner.v1';
    final preferences = SharedPreferencesAsync();
    return PlannerStorage(
      read: () async {
        final value = (await preferences.getAll(allowList: {key}))[key];
        return value is String ? value : null;
      },
      write: (data) => preferences.setString(key, data),
    );
  }

  final Future<String?> Function() read;
  final Future<void> Function(String) write;
  Future<void> _pendingWrite = Future<void>.value();

  Future<PlannerData?> load() async {
    await _pendingWrite;
    return PlannerData.decode(await read());
  }

  Future<void> save(PlannerData data) async {
    final encoded = data.encode();
    final saving = _pendingWrite.then((_) => write(encoded));
    // Later saves still run if an earlier write fails.
    _pendingWrite = saving.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    await saving;
  }
}
