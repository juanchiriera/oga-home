import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

/// How a `users/{uid}` [StreamBuilder] snapshot should drive account UI.
enum UserAccountDocPhase { loading, error, ready }

/// Normalized view of the signed-in user's Firestore account document.
@immutable
class UserAccountDocView {
  const UserAccountDocView._({
    required this.phase,
    this.data = const <String, dynamic>{},
    this.error,
  });

  const UserAccountDocView.loading()
    : this._(phase: UserAccountDocPhase.loading);

  const UserAccountDocView.error([Object? error])
    : this._(phase: UserAccountDocPhase.error, error: error);

  const UserAccountDocView.ready(Map<String, dynamic> data)
    : this._(phase: UserAccountDocPhase.ready, data: data);

  final UserAccountDocPhase phase;
  final Map<String, dynamic> data;
  final Object? error;

  String? get activeFamilyId {
    final raw = (data['activeFamilyId'] as String?)?.trim();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return raw;
  }

  bool get hasActiveFamily => activeFamilyId != null;
}

/// Resolves account UI state from a user-doc snapshot.
///
/// Prefers cached/ready data even when [AsyncSnapshot.hasError] is true.
/// Only reports an empty account map when Firestore returned a ready document
/// (missing fields), never while still loading or after a hard error with no
/// data — otherwise profile/home incorrectly show "create household".
UserAccountDocView userAccountDocViewFromSnapshot(
  AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>> snapshot,
) {
  if (snapshot.hasData) {
    return UserAccountDocView.ready(
      snapshot.data!.data() ?? const <String, dynamic>{},
    );
  }
  if (snapshot.hasError) {
    return UserAccountDocView.error(snapshot.error);
  }
  return const UserAccountDocView.loading();
}
