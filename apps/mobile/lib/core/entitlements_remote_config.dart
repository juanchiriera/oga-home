import 'dart:async';

import 'package:oga/core/family_billing_entitlements.dart';
import 'package:oga/core/monetization.dart';
import 'package:oga/services/purchases_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Entitlements remotos consumidos por la app.
class EntitlementsState {
  const EntitlementsState({
    required this.allOn,
    required this.iaAssistantEnabled,
    required this.noAds,
  });

  /// Fuerza capacidades premium / entitlements vía Remote Config.
  final bool allOn;

  /// Activa la pestaña de asistente (IA) sin necesidad de `allOn`.
  final bool iaAssistantEnabled;

  /// Oculta anuncios inline cuando el usuario tiene el entitlement activo.
  final bool noAds;
}

class EntitlementsRemoteConfig {
  EntitlementsRemoteConfig({
    FirebaseRemoteConfig? remoteConfig,
    PurchasesService? purchasesService,
  }) : _remoteConfig = remoteConfig ?? FirebaseRemoteConfig.instance,
       _purchasesService = purchasesService ?? PurchasesService();

  static const _allOnKey = 'entitlements_all_on';
  static const _iaAssistantKey = 'ia_assistant_enabled';
  final FirebaseRemoteConfig _remoteConfig;
  final PurchasesService _purchasesService;
  final ValueNotifier<EntitlementsState> state = ValueNotifier(
    const EntitlementsState(
      allOn: false,
      iaAssistantEnabled: false,
      noAds: false,
    ),
  );
  StreamSubscription<RemoteConfigUpdate>? _updatesSubscription;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _billingCurrentSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _billingEntitlementsSubscription;
  String? _boundFamilyId;
  bool _customerInfoListenerRegistered = false;

  Future<void> initialize() async {
    await _remoteConfig.setDefaults({_allOnKey: false, _iaAssistantKey: false});
    await _remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 15),
        minimumFetchInterval: const Duration(minutes: 15),
      ),
    );

    await _fetchAndApply();
    _registerCustomerInfoUpdatesListenerIfNeeded();
    _updatesSubscription ??= _remoteConfig.onConfigUpdated.listen((_) async {
      await _fetchAndApply();
    });
    _authSubscription ??= FirebaseAuth.instance.authStateChanges().listen(
      _bindUserBilling,
    );
    _bindUserBilling(FirebaseAuth.instance.currentUser);
  }

  /// Fuerza una resincronización inmediata de entitlements.
  Future<void> refresh() async {
    await _fetchAndApply();
  }

  Future<void> _fetchAndApply() async {
    try {
      await _remoteConfig.fetchAndActivate();
    } catch (_) {
      // Si falla la red, mantenemos el ultimo valor activo o defaults.
    }
    await _syncState();
  }

  Future<void> _syncState() async {
    if (!MonetizationConfig.billingLive) {
      const nextState = EntitlementsState(
        allOn: true,
        iaAssistantEnabled: true,
        noAds: true,
      );
      if (state.value.allOn != nextState.allOn ||
          state.value.iaAssistantEnabled != nextState.iaAssistantEnabled ||
          state.value.noAds != nextState.noAds) {
        state.value = nextState;
      }
      return;
    }
    final remoteAllOn = _remoteConfig.getBool(_allOnKey);
    final premiumActive = await _purchasesService.isPremiumActive();
    final noAds = await _purchasesService.hasNoAdsEntitlement();
    final familyBenefits = await _loadFamilyBillingBenefits();
    final householdPremium = premiumActive || familyBenefits.premiumActive;
    final nextState = EntitlementsState(
      allOn: remoteAllOn || householdPremium,
      iaAssistantEnabled: _remoteConfig.getBool(_iaAssistantKey),
      noAds: noAds || householdPremium || remoteAllOn || familyBenefits.noAds,
    );
    if (state.value.allOn != nextState.allOn ||
        state.value.iaAssistantEnabled != nextState.iaAssistantEnabled ||
        state.value.noAds != nextState.noAds) {
      state.value = nextState;
    }
  }

  void _registerCustomerInfoUpdatesListenerIfNeeded() {
    if (_customerInfoListenerRegistered || !_purchasesService.isConfigured) {
      return;
    }
    _purchasesService.addCustomerInfoUpdateListener(_onCustomerInfoUpdated);
    _customerInfoListenerRegistered = true;
  }

  void _onCustomerInfoUpdated(dynamic _) {
    unawaited(_syncState());
  }

  void _bindUserBilling(User? user) {
    unawaited(_userSubscription?.cancel());
    unawaited(_billingCurrentSubscription?.cancel());
    unawaited(_billingEntitlementsSubscription?.cancel());
    _userSubscription = null;
    _billingCurrentSubscription = null;
    _billingEntitlementsSubscription = null;
    _boundFamilyId = null;
    if (user == null) {
      unawaited(_syncState());
      return;
    }
    _userSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((snapshot) {
          final familyId = (snapshot.data()?['activeFamilyId'] as String?)
              ?.trim();
          _bindFamilyBilling(familyId);
          unawaited(_syncState());
        });
  }

  void _bindFamilyBilling(String? familyId) {
    final normalized = (familyId == null || familyId.isEmpty) ? null : familyId;
    if (normalized == _boundFamilyId &&
        (normalized == null || _billingCurrentSubscription != null)) {
      return;
    }
    unawaited(_billingCurrentSubscription?.cancel());
    unawaited(_billingEntitlementsSubscription?.cancel());
    _billingCurrentSubscription = null;
    _billingEntitlementsSubscription = null;
    _boundFamilyId = normalized;
    if (normalized == null) {
      return;
    }
    final billing = FirebaseFirestore.instance
        .collection('families')
        .doc(normalized)
        .collection('billing');
    _billingCurrentSubscription = billing.doc('current').snapshots().listen((
      _,
    ) {
      unawaited(_syncState());
    });
    _billingEntitlementsSubscription = billing
        .doc('entitlements')
        .snapshots()
        .listen((_) {
          unawaited(_syncState());
        });
  }

  Future<FamilyBillingBenefits> _loadFamilyBillingBenefits() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return FamilyBillingBenefits.none;
    }
    try {
      final userSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final familyId = (userSnap.data()?['activeFamilyId'] as String?)?.trim();
      if (familyId == null || familyId.isEmpty) {
        return FamilyBillingBenefits.none;
      }
      final billing = FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .collection('billing');
      final currentSnap = await billing.doc('current').get();
      final entitlementsSnap = await billing.doc('entitlements').get();
      return familyBillingBenefitsFromDocs(
        current: currentSnap.data(),
        entitlementsDoc: entitlementsSnap.data(),
      );
    } catch (error, stackTrace) {
      debugPrint('Family billing entitlements lookup failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      return FamilyBillingBenefits.none;
    }
  }

  Future<void> dispose() async {
    if (_customerInfoListenerRegistered) {
      _purchasesService.removeCustomerInfoUpdateListener(
        _onCustomerInfoUpdated,
      );
    }
    await _updatesSubscription?.cancel();
    await _authSubscription?.cancel();
    await _userSubscription?.cancel();
    await _billingCurrentSubscription?.cancel();
    await _billingEntitlementsSubscription?.cancel();
    state.dispose();
  }
}
