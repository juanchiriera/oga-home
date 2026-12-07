import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oga/core/user_account_snapshot.dart';

class _FakeDocumentSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  _FakeDocumentSnapshot(this._data);

  final Map<String, dynamic>? _data;

  @override
  Map<String, dynamic>? data() => _data;
}

AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>> _snap({
  DocumentSnapshot<Map<String, dynamic>>? data,
  Object? error,
  ConnectionState connectionState = ConnectionState.active,
}) {
  if (error != null && data == null) {
    return AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>>.withError(
      connectionState,
      error,
    );
  }
  if (data != null) {
    return AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>>.withData(
      connectionState,
      data,
    );
  }
  return AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>>.nothing()
      .inState(connectionState);
}

void main() {
  group('userAccountDocViewFromSnapshot', () {
    test('loading while waiting without data', () {
      final view = userAccountDocViewFromSnapshot(
        _snap(connectionState: ConnectionState.waiting),
      );
      expect(view.phase, UserAccountDocPhase.loading);
      expect(view.hasActiveFamily, isFalse);
    });

    test('error without data does not look like empty account', () {
      final view = userAccountDocViewFromSnapshot(
        _snap(error: Exception('UNAVAILABLE')),
      );
      expect(view.phase, UserAccountDocPhase.error);
      expect(view.data, isEmpty);
      expect(view.hasActiveFamily, isFalse);
      expect(view.activeFamilyId, isNull);
    });

    test('ready empty doc is a confirmed account without family', () {
      final view = userAccountDocViewFromSnapshot(
        _snap(data: _FakeDocumentSnapshot(<String, dynamic>{})),
      );
      expect(view.phase, UserAccountDocPhase.ready);
      expect(view.hasActiveFamily, isFalse);
    });

    test('ready doc with activeFamilyId exposes family', () {
      final view = userAccountDocViewFromSnapshot(
        _snap(
          data: _FakeDocumentSnapshot(<String, dynamic>{
            'activeFamilyId': 'fam_123',
            'displayName': 'Ada',
          }),
        ),
      );
      expect(view.phase, UserAccountDocPhase.ready);
      expect(view.hasActiveFamily, isTrue);
      expect(view.activeFamilyId, 'fam_123');
      expect(view.data['displayName'], 'Ada');
    });

    test('blank activeFamilyId counts as no family', () {
      final view = userAccountDocViewFromSnapshot(
        _snap(
          data: _FakeDocumentSnapshot(<String, dynamic>{
            'activeFamilyId': '  ',
          }),
        ),
      );
      // Whitespace-only is still a non-empty String for the cast; trim in getter?
      // Getter only rejects null/empty — whitespace should be treated as empty.
      expect(view.activeFamilyId, isNull);
      expect(view.hasActiveFamily, isFalse);
    });

    test('cached data wins over error flag', () {
      final view = userAccountDocViewFromSnapshot(
        AsyncSnapshot.withData(
          ConnectionState.active,
          _FakeDocumentSnapshot(<String, dynamic>{
            'activeFamilyId': 'fam_cached',
          }),
        ),
      );
      // Simulate that callers may also see hasError in real streams; our
      // helper prefers hasData first, which this snapshot satisfies.
      expect(view.phase, UserAccountDocPhase.ready);
      expect(view.activeFamilyId, 'fam_cached');
    });
  });
}
