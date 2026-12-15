import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/confession_frequency.dart';
import '../../core/utils/date_utils.dart';
import '../database/database_helper.dart';
import '../models/confession.dart';

enum ConfessionWriteStatus { completed, pending }

String confessionSignature(Confession confession) => jsonEncode([
  RenovoDateUtils.normalizeDate(confession.date).toIso8601String(),
  confession.parish.trim(),
  confession.notes?.trim().isNotEmpty == true ? confession.notes!.trim() : null,
]);

void _validateConfessionDate(Confession confession) {
  final date = RenovoDateUtils.normalizeDate(confession.date);
  final today = RenovoDateUtils.normalizeDate(DateTime.now());
  if (date.isAfter(today)) {
    throw ArgumentError(
      'Une confession effectuée ne peut pas être enregistrée dans le futur.',
    );
  }
}

abstract interface class ConfessionRepository {
  Future<bool> hasLocalConfessions();
  Future<List<Confession>> getAllConfessions({bool cacheOnly = false});
  Future<List<String>> getDistinctParishes();
  Future<ConfessionWriteStatus> insertConfession(Confession confession);
  Future<ConfessionWriteStatus> updateConfession(Confession confession);
  Future<ConfessionWriteStatus> deleteConfession(Confession confession);
}

class LocalConfessionRepository implements ConfessionRepository {
  LocalConfessionRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  @override
  Future<bool> hasLocalConfessions() => _databaseHelper.hasLocalConfessions();

  @override
  Future<List<Confession>> getAllConfessions({bool cacheOnly = false}) =>
      _databaseHelper.getAllConfessions();

  @override
  Future<List<String>> getDistinctParishes() =>
      _databaseHelper.getDistinctParishes();

  Future<void> addConfessionsIfAbsent(Iterable<Confession> confessions) async {
    final incomingConfessions = confessions.toList();
    for (final confession in incomingConfessions) {
      _validateConfessionDate(confession);
    }

    final knownSignatures = {
      for (final confession in await getAllConfessions())
        confessionSignature(confession),
    };

    for (final confession in incomingConfessions) {
      if (!knownSignatures.add(confessionSignature(confession))) continue;
      await _databaseHelper.insertConfession(
        Confession(
          date: confession.date,
          parish: confession.parish,
          notes: confession.notes,
          createdAt: confession.createdAt,
        ),
      );
    }
  }

  @override
  Future<ConfessionWriteStatus> insertConfession(Confession confession) async {
    _validateConfessionDate(confession);
    await _databaseHelper.insertConfession(confession);
    return ConfessionWriteStatus.completed;
  }

  @override
  Future<ConfessionWriteStatus> updateConfession(Confession confession) async {
    _validateConfessionDate(confession);
    final id = confession.id;
    if (id == null) {
      throw StateError('A local confession must have an ID before updating.');
    }
    await _databaseHelper.updateConfession(confession);
    return ConfessionWriteStatus.completed;
  }

  @override
  Future<ConfessionWriteStatus> deleteConfession(Confession confession) async {
    final id = confession.id;
    if (id == null) {
      throw StateError('A local confession must have an ID before deleting.');
    }
    await _databaseHelper.deleteConfession(id);
    return ConfessionWriteStatus.completed;
  }
}

class FirestoreConfessionRepository implements ConfessionRepository {
  FirestoreConfessionRepository({
    required this.uid,
    FirebaseFirestore? firestore,
    DatabaseHelper? databaseHelper,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final String uid;
  final FirebaseFirestore _firestore;
  final DatabaseHelper _databaseHelper;

  CollectionReference<Map<String, dynamic>> get _confessions =>
      _confessionsFor(uid);

  CollectionReference<Map<String, dynamic>> _confessionsFor(String userId) =>
      _firestore.collection('users').doc(userId).collection('confessions');

  @override
  Future<List<Confession>> getAllConfessions({bool cacheOnly = false}) async {
    final snapshot = await _confessions.get(
      cacheOnly ? const GetOptions(source: Source.cache) : null,
    );
    final confessions = snapshot.docs.map(_fromDocument).toList();
    confessions.sort((a, b) {
      final dateOrder = b.normalizedDate.compareTo(a.normalizedDate);
      if (dateOrder != 0) return dateOrder;
      return b.createdAt.compareTo(a.createdAt);
    });
    return confessions;
  }

  @override
  Future<List<String>> getDistinctParishes() async {
    final confessions = await getAllConfessions();
    return confessions
        .map((confession) => confession.parish.trim())
        .where((parish) => parish.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  @override
  Future<ConfessionWriteStatus> insertConfession(Confession confession) async {
    _validateConfessionDate(confession);
    await LocalConfessionRepository(databaseHelper: _databaseHelper)
        .addConfessionsIfAbsent([confession]);
    return _awaitCloudWrite(
      _confessions.doc(_documentId(confession)).set(_toDocument(confession)),
    );
  }

  @override
  Future<ConfessionWriteStatus> updateConfession(Confession confession) async {
    _validateConfessionDate(confession);
    final oldId = confession.remoteId;
    if (oldId == null) {
      throw StateError('A cloud confession must have a document ID to update.');
    }

    final newId = _documentId(confession);
    final batch = _firestore.batch()
      ..set(_confessions.doc(newId), _toDocument(confession));
    if (newId != oldId) {
      batch.delete(_confessions.doc(oldId));
    }
    return _awaitCloudWrite(batch.commit());
  }

  @override
  Future<ConfessionWriteStatus> deleteConfession(Confession confession) async {
    final remoteId = confession.remoteId;
    if (remoteId == null) {
      throw StateError('A cloud confession must have a document ID to delete.');
    }
    return _awaitCloudWrite(_confessions.doc(remoteId).delete());
  }

  @override
  Future<bool> hasLocalConfessions() => _databaseHelper.hasLocalConfessions();

  Future<void> migrateLocalToCloud(String uid) async {
    if (uid != this.uid) {
      throw ArgumentError.value(uid, 'uid', 'Does not match this repository.');
    }

    final localConfessions = await _databaseHelper.getAllConfessions();
    if (localConfessions.isEmpty) return;
    for (final confession in localConfessions) {
      _validateConfessionDate(confession);
    }

    final collection = _confessionsFor(uid);
    final existingSnapshot = await collection.get();
    final signatures = <String>{
      for (final document in existingSnapshot.docs)
        confessionSignature(_fromDocument(document)),
    };

    var batch = _firestore.batch();
    var batchSize = 0;
    for (final confession in localConfessions) {
      final signature = confessionSignature(confession);
      if (!signatures.add(signature)) continue;

      batch.set(
        collection.doc(_documentId(confession)),
        _toDocument(confession),
      );
      batchSize++;
      if (batchSize == 450) {
        await batch.commit();
        batch = _firestore.batch();
        batchSize = 0;
      }
    }

    if (batchSize > 0) {
      await batch.commit();
    }
    await _databaseHelper.clearAllConfessions();
    await _databaseHelper.saveSetting(
      _lastSyncSettingKey,
      DateTime.now().toIso8601String(),
    );
  }

  Future<void> syncNow() async {
    if (await hasLocalConfessions()) {
      await migrateLocalToCloud(uid);
    }
    await _firestore.waitForPendingWrites();
    await _confessions.get(const GetOptions(source: Source.server));
    await restoreFromCloud();
    await _databaseHelper.saveSetting(
      _lastSyncSettingKey,
      DateTime.now().toIso8601String(),
    );
  }

  Future<void> restoreFromCloud() async {
    final userDocument = await _firestore.collection('users').doc(uid).get();
    final settings = userDocument.data();
    if (settings != null) {
      for (final key in ['frequencyWeeks', 'preferredWeekday']) {
        final value = settings[key];
        if (value is int) {
          await _databaseHelper.saveSetting(
            key == 'frequencyWeeks'
                ? ConfessionFrequency.preferenceKey
                : 'preferred_weekday',
            value.toString(),
          );
        }
      }
      if (settings.containsKey('activeConfessionDate')) {
        final activeDate = settings['activeConfessionDate'];
        await _databaseHelper.saveSetting(
          'active_confession_date',
          activeDate is String ? activeDate : '',
        );
      }
      final isManual = settings['activeConfessionIsManual'];
      if (isManual is bool) {
        await _databaseHelper.saveSetting(
          'active_confession_is_manual',
          isManual.toString(),
        );
      }
      final dismissed = settings['welcomeCardDismissed'];
      if (dismissed is bool) {
        await _databaseHelper.saveSetting(
          'welcome_card_dismissed',
          dismissed.toString(),
        );
      }
    }

    final remoteConfessions = await getAllConfessions();
    await LocalConfessionRepository(databaseHelper: _databaseHelper)
        .addConfessionsIfAbsent(remoteConfessions);

    final storedWeeks = await _databaseHelper.getSetting(
      ConfessionFrequency.preferenceKey,
    );
    final storedWeekday = await _databaseHelper.getSetting('preferred_weekday');
    final storedDate = await _databaseHelper.getSetting(
      'active_confession_date',
    );
    final storedManual = await _databaseHelper.getSetting(
      'active_confession_is_manual',
    );
    final storedWelcomeDismissed = await _databaseHelper.getSetting(
      'welcome_card_dismissed',
    );
    await _firestore.collection('users').doc(uid).set({
      'frequencyWeeks':
          int.tryParse(storedWeeks ?? '') ?? ConfessionFrequency.defaultWeeks,
      'preferredWeekday':
          int.tryParse(storedWeekday ?? '') ?? DateTime.saturday,
      'activeConfessionDate': storedDate == null || storedDate.isEmpty
          ? null
          : storedDate,
      'activeConfessionIsManual': storedManual == 'true',
      'welcomeCardDismissed': storedWelcomeDismissed == 'true',
    }, SetOptions(merge: true));
  }

  Future<DateTime?> getLastSyncedAt() async {
    final value = await _databaseHelper.getSetting(_lastSyncSettingKey);
    return value == null ? null : DateTime.parse(value);
  }

  Confession _fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final date = _readDate(data['date']);
    final createdAtValue = data['createdAt'] ?? data['created_at'];
    return Confession(
      remoteId: document.id,
      date: date,
      parish: data['parish'] as String,
      notes: data['notes'] as String?,
      createdAt: createdAtValue == null ? date : _readDate(createdAtValue),
    );
  }

  Map<String, dynamic> _toDocument(Confession confession) {
    _validateConfessionDate(confession);
    return {
      'date': RenovoDateUtils.normalizeDate(confession.date).toIso8601String(),
      'parish': confession.parish.trim(),
      'notes': confession.notes?.trim(),
      'createdAt': Timestamp.fromDate(confession.createdAt),
    };
  }

  DateTime _readDate(Object value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.parse(value);
    throw FormatException('Unsupported confession date value: $value');
  }

  String _documentId(Confession confession) =>
      sha256.convert(utf8.encode(confessionSignature(confession))).toString();

  String get _lastSyncSettingKey => 'last_sync_$uid';

  Future<ConfessionWriteStatus> _awaitCloudWrite(Future<void> write) async {
    var timedOut = false;
    final observedWrite = write.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        if (timedOut) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              context: ErrorDescription(
                'Firestore confession write failed after the UI timeout',
              ),
            ),
          );
        }
        Error.throwWithStackTrace(error, stackTrace);
      },
    );

    await observedWrite.timeout(
      const Duration(milliseconds: 500),
      onTimeout: () {
        timedOut = true;
      },
    );
    return timedOut
        ? ConfessionWriteStatus.pending
        : ConfessionWriteStatus.completed;
  }
}
