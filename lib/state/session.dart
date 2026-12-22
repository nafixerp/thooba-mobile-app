import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/prefs.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/phone_alerts.dart';

enum AuthRole { none, customer, agent }

/// Who is signed in, plus the server-driven app config.
///
/// This is the single source of truth the root widget listens to in order to
/// decide between the landing screen, the customer shell and the agent shell.
class Session extends ChangeNotifier {
  AuthRole role = AuthRole.none;
  Customer? customer;
  Agent? agent;
  AppConfig config = AppConfig.fallback();

  bool booting = true;
  String? configError;

  bool get isLoggedIn => role != AuthRole.none;

  /// True while the user is still on the phone-number default password.
  bool get mustChangePassword =>
      customer?.mustChangePassword ?? agent?.mustChangePassword ?? false;

  String get displayName => customer?.name ?? agent?.name ?? '';

  /// Restore a previous session and load the server config.
  Future<void> boot() async {
    booting = true;
    notifyListeners();

    ApiClient.instance.onUnauthorized = () {
      // Token rejected by the server: drop it and fall back to the landing page.
      if (isLoggedIn) signOutLocally();
    };

    final token = Prefs.instance.getString(Prefs.kToken);
    final savedRole = Prefs.instance.getString(Prefs.kRole);
    final savedProfile = Prefs.instance.getString(Prefs.kProfile);

    if (token != null && savedRole != null) {
      ApiClient.instance.setToken(token);
      role = savedRole == 'agent' ? AuthRole.agent : AuthRole.customer;
      PhoneAlerts.start(customer: role == AuthRole.customer);

      // Show the cached profile immediately, then refresh in the background.
      if (savedProfile != null) {
        try {
          final json = Map<String, dynamic>.from(
            jsonDecode(savedProfile) as Map,
          );
          if (role == AuthRole.agent) {
            agent = Agent.fromJson(json);
          } else {
            customer = Customer.fromJson(json);
          }
        } catch (_) {
          // A cached profile from an older build; it will be refreshed below.
        }
      }
    }

    await loadConfig();

    if (isLoggedIn) {
      // Confirm the stored token is still good.
      final ok = await refreshProfile();
      if (!ok) signOutLocally();
    }

    booting = false;
    notifyListeners();
  }

  Future<void> loadConfig() async {
    try {
      config = await Api.public.appConfig();
      configError = null;
    } on ApiException catch (e) {
      // Not fatal — the app still works against the defaults, and the landing
      // screen shows this so the user knows to fix the server address.
      configError = e.message;
      config = AppConfig.fallback();
    } catch (e) {
      configError = e.toString();
      config = AppConfig.fallback();
    }
    notifyListeners();
  }

  Future<bool> refreshProfile() async {
    try {
      if (role == AuthRole.agent) {
        agent = await Api.agent.me();
        await _cacheProfile();
      } else if (role == AuthRole.customer) {
        customer = await Api.auth.me();
        await _cacheProfile();
      }
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      // Only a rejected token invalidates the session; a network blip must not.
      if (e.isUnauthorized) return false;
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> signInCustomer(String token, Customer c) async {
    role = AuthRole.customer;
    customer = c;
    agent = null;
    ApiClient.instance.setToken(token);

    await Prefs.instance.setString(Prefs.kToken, token);
    await Prefs.instance.setString(Prefs.kRole, 'customer');
    await _cacheProfile();
    PhoneAlerts.start(customer: true);

    notifyListeners();
  }

  Future<void> signInAgent(String token, Agent a) async {
    role = AuthRole.agent;
    agent = a;
    customer = null;
    ApiClient.instance.setToken(token);

    await Prefs.instance.setString(Prefs.kToken, token);
    await Prefs.instance.setString(Prefs.kRole, 'agent');
    await _cacheProfile();
    PhoneAlerts.start(customer: false);

    notifyListeners();
  }

  void updateCustomer(Customer c) {
    customer = c;
    _cacheProfile();
    notifyListeners();
  }

  void updateAgent(Agent a) {
    agent = a;
    _cacheProfile();
    notifyListeners();
  }

  /// Tell the server to revoke the token, then clear it locally either way.
  Future<void> signOut() async {
    try {
      if (role == AuthRole.agent) {
        await Api.agent.logout();
      } else if (role == AuthRole.customer) {
        await Api.auth.logout();
      }
    } catch (_) {
      // Offline or already-expired token: local sign-out still has to happen.
    }
    signOutLocally();
  }

  void signOutLocally() {
    role = AuthRole.none;
    customer = null;
    agent = null;
    ApiClient.instance.setToken(null);

    Prefs.instance.remove(Prefs.kToken);
    Prefs.instance.remove(Prefs.kRole);
    Prefs.instance.remove(Prefs.kProfile);
    PhoneAlerts.stop();

    notifyListeners();
  }

  Future<void> _cacheProfile() async {
    final json = role == AuthRole.agent ? _agentJson() : _customerJson();
    if (json == null) return;
    await Prefs.instance.setString(Prefs.kProfile, jsonEncode(json));
  }

  Map<String, dynamic>? _customerJson() {
    final c = customer;
    if (c == null) return null;

    return {
      'id': c.id,
      'reg_no': c.regNo,
      'name': c.name,
      'phone': c.phone,
      'email': c.email,
      'photo': c.photo,
      'address': c.address,
      'district': c.district,
      'kyc_status': c.kycStatus,
      'referral_code': c.referralCode,
      'wallet_amount': c.walletAmount,
      'total_gram': c.totalGram,
      'points': c.points,
      'active_schemes': c.activeSchemes,
      'must_change_password': c.mustChangePassword,
      'join_date': c.joinDate,
      'dob': c.dob,
      'anniversary_date': c.anniversaryDate,
      'pincode': c.pincode,
      'nominee_name': c.nomineeName,
      'nominee_relation': c.nomineeRelation,
      'nominee_phone': c.nomineePhone,
      if (c.agentName != null)
        'agent': {'name': c.agentName, 'phone': c.agentPhone},
    };
  }

  Map<String, dynamic>? _agentJson() {
    final a = agent;
    if (a == null) return null;

    return {
      'id': a.id,
      'agent_code': a.agentCode,
      'name': a.name,
      'username': a.username,
      'phone': a.phone,
      'email': a.email,
      'image': a.image,
      'commission_percent': a.commissionPercent,
      'must_change_password': a.mustChangePassword,
      'join_date': a.joinDate,
    };
  }
}
