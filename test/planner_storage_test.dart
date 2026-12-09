import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftwise/models/assignment.dart';
import 'package:shiftwise/models/planner_activity.dart';
import 'package:shiftwise/models/planner_data.dart';
import 'package:shiftwise/models/planner_settings.dart';
import 'package:shiftwise/services/planner_storage.dart';

import 'test_planner_storage.dart';

void main() {
  test('Signing back in waits for the latest queued planner save', () async {
    final disk = TestPlannerStorage();
    final releaseWrite = Completer<void>();
    final storage = PlannerStorage(
      read: () async => disk.contents,
      write: (contents) async {
        await releaseWrite.future;
        disk.contents = contents;
      },
    );
    final save = storage.save(samplePlanner);
    final reload = storage.load();
    releaseWrite.complete();
    await save;
    expect((await reload)?.encode(), samplePlanner.encode());
  });

  test(
    'Activities, assignments and settings round-trip through a local file',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'shiftwise_test_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/planner.json');
      PlannerStorage open() => PlannerStorage(
        read: () async => await file.exists() ? file.readAsString() : null,
        write: (contents) async => file.writeAsString(contents, flush: true),
      );

      final monday = DateTime(2026, 12, 7);
      final data = PlannerData(
        activities: [
          for (final type in ActivityType.values)
            PlannerActivity(
              type: type,
              title: type.label,
              start: DateTime(2026, 12, 7, 9 + type.index),
              end: DateTime(2026, 12, 7, 10 + type.index),
              location: 'Sydney',
            ),
        ],
        assignments: [
          Assignment(
            title: 'UX Report',
            subject: 'ICT725',
            notes: 'Review references',
            dueDate: monday,
            priority: AssignmentPriority.high,
            completed: true,
          ),
        ],
        settings: const PlannerSettings(
          hourlyRate: 31.50,
          assignmentReminders: false,
          shiftReminders: false,
          darkMode: true,
        ),
        unpaidBreakMinutes: 35,
        unpaidBreakWeek: monday,
      );

      expect(await open().load(), isNull);
      await open().save(data);
      final reopened = (await open().load())!;
      expect(reopened.encode(), data.encode());
      expect(reopened.assignments.single.completed, isTrue);
      expect(
        reopened.activities.map((activity) => activity.type),
        ActivityType.values,
      );
    },
  );

  test(
    'Malformed records are skipped and invalid preferences use defaults',
    () async {
      final disk = TestPlannerStorage();
      expect(await disk.open().load(), isNull);
      disk.contents = '{bad json';
      expect(await disk.open().load(), isNull);
      disk.contents = '[]';
      expect(await disk.open().load(), isNull);
      disk.contents = jsonEncode({
        'activities': [
          false,
          {
            'type': 'work',
            'title': 'Invalid shift',
            'start': '2026-12-07T12:00:00.000',
            'end': '2026-12-07T11:00:00.000',
          },
          {
            'type': 'university',
            'title': 'Lecture',
            'start': '2026-12-07T10:00:00.000',
            'end': '2026-12-07T11:00:00.000',
          },
        ],
        'assignments': [
          {'title': 'Invalid date', 'dueDate': '2026-12-99T00:00:00.000'},
          {
            'title': 'Report',
            'dueDate': '2026-12-08T00:00:00.000',
            'completed': 'yes',
          },
        ],
        'settings': {
          'hourlyRate': -4,
          'shiftReminders': false,
          'darkMode': 'yes',
        },
        'unpaidBreakMinutes': -30,
      });
      final data = (await disk.open().load())!;
      expect(data.activities.single.title, 'Lecture');
      expect(data.assignments.single.priority, AssignmentPriority.medium);
      expect(data.assignments.single.completed, isFalse);
      expect(data.settings.hourlyRate, 25);
      expect(data.settings.shiftReminders, isFalse);
      expect(data.settings.darkMode, isFalse);
      expect(data.unpaidBreakMinutes, 0);
    },
  );

  test(
    'A later save waits for a failed write and then saves the newest data',
    () async {
      final firstWrite = Completer<void>();
      final disk = TestPlannerStorage();
      var writes = 0;
      final storage = PlannerStorage(
        read: () async => disk.contents,
        write: (contents) async {
          if (++writes == 1) await firstWrite.future;
          disk.contents = contents;
        },
      );
      const initial = PlannerData(
        activities: [],
        assignments: [],
        settings: PlannerSettings(),
      );
      const updated = PlannerData(
        activities: [],
        assignments: [],
        settings: PlannerSettings(hourlyRate: 40),
      );
      final failed = expectLater(storage.save(initial), throwsStateError);
      final saved = storage.save(updated);
      await Future<void>.delayed(Duration.zero);
      expect(writes, 1);
      firstWrite.completeError(StateError('Write failed'));
      await failed;
      await saved;
      final restarted = (await disk.open().load())!;
      expect(restarted.activities, isEmpty);
      expect(restarted.assignments, isEmpty);
      expect(restarted.settings.hourlyRate, 40);
    },
  );

  test(
    'Rapid edits and deletions persist each queued snapshot in order',
    () async {
      final disk = TestPlannerStorage();
      final releaseWrite = Completer<void>();
      final snapshots = <PlannerData>[];
      final storage = PlannerStorage(
        read: () async => disk.contents,
        write: (contents) async {
          if (snapshots.isEmpty) await releaseWrite.future;
          snapshots.add(PlannerData.decode(contents)!);
          disk.contents = contents;
        },
      );
      final assignments = [
        Assignment(
          title: 'Draft',
          dueDate: plannerTestNow(),
          priority: AssignmentPriority.medium,
        ),
      ];
      final data = PlannerData(
        activities: [],
        assignments: assignments,
        settings: const PlannerSettings(),
      );

      final created = storage.save(data);
      assignments[0] = assignments[0].markCompleted();
      final completed = storage.save(data);
      assignments.clear();
      final deleted = storage.save(data);
      releaseWrite.complete();
      await Future.wait([created, completed, deleted]);

      expect(snapshots[0].assignments.single.completed, isFalse);
      expect(snapshots[1].assignments.single.completed, isTrue);
      expect(snapshots[2].assignments, isEmpty);
      expect((await disk.open().load())!.assignments, isEmpty);
    },
  );
}
