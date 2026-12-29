import 'dart:async';
import 'dart:math';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart';

enum PairingStatus { idle, waiting, paired, expired, error }

class DevicePairingState {
  final String? code;
  final PairingStatus status;
  final String? deviceName;
  final DateTime? expiresAt;
  final String? error;

  const DevicePairingState({
    this.code,
    this.status = PairingStatus.idle,
    this.deviceName,
    this.expiresAt,
    this.error,
  });

  DevicePairingState copyWith({
    String? code,
    PairingStatus? status,
    String? deviceName,
    DateTime? expiresAt,
    String? error,
  }) => DevicePairingState(
    code: code ?? this.code,
    status: status ?? this.status,
    deviceName: deviceName ?? this.deviceName,
    expiresAt: expiresAt ?? this.expiresAt,
    error: error ?? this.error,
  );
}

class DevicePairingNotifier extends Notifier<DevicePairingState> {
  StreamSubscription<DatabaseEvent>? _statusSub;
  Timer? _expiryTimer;

  @override
  DevicePairingState build() {
    ref.onDispose(_cleanup);
    return const DevicePairingState();
  }

  Future<void> generateCode(String deviceName) async {
    _cleanup();
    final name = deviceName.trim().isEmpty ? 'My Device' : deviceName.trim();

    try {
      final uid  = ref.read(currentUserProvider).uid;
      final code = (Random().nextInt(900000) + 100000).toString();
      final expiresAt = DateTime.now().add(const Duration(minutes: 10));

      await FirebaseDatabase.instance.ref('device_pairing/$code').set({
        'uid':        uid,
        'device_name': name,
        'expires_at': expiresAt.millisecondsSinceEpoch,
        'status':     'pending',
      });

      state = DevicePairingState(
        code: code, status: PairingStatus.waiting,
        deviceName: name, expiresAt: expiresAt,
      );

      // Watch for the ESP32 to claim this code
      _statusSub = FirebaseDatabase.instance
          .ref('device_pairing/$code/status')
          .onValue
          .listen((event) async {
        if (event.snapshot.value == 'active') {
          _cleanup();
          state = state.copyWith(status: PairingStatus.paired);
          await FirebaseDatabase.instance
              .ref('users/$uid/config')
              .update({'device_name': name, 'device_paired': true});
        }
      });

      // Auto-expire after 10 minutes
      _expiryTimer = Timer(const Duration(minutes: 10), () {
        if (state.status == PairingStatus.waiting) {
          state = state.copyWith(status: PairingStatus.expired);
          if (state.code != null) {
            FirebaseDatabase.instance.ref('device_pairing/${state.code}').remove();
          }
        }
      });
    } catch (e) {
      state = DevicePairingState(
        status: PairingStatus.error,
        error: 'Failed to generate code: $e',
      );
    }
  }

  void reset() {
    if (state.code != null && state.status != PairingStatus.paired) {
      FirebaseDatabase.instance.ref('device_pairing/${state.code}').remove();
    }
    _cleanup();
    state = const DevicePairingState();
  }

  void _cleanup() {
    _statusSub?.cancel();
    _statusSub = null;
    _expiryTimer?.cancel();
    _expiryTimer = null;
  }
}

final devicePairingProvider =
    NotifierProvider<DevicePairingNotifier, DevicePairingState>(DevicePairingNotifier.new);

// Reads the persisted device config written by the gateway on successful pairing.
// Survives app restarts — shows real pairing status even after relaunch.
final deviceConfigProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final user = ref.watch(currentUserProvider);
  return FirebaseDatabase.instance
      .ref('users/${user.uid}/config')
      .onValue
      .map((event) {
    final raw = event.snapshot.value;
    if (raw == null) return null;
    return Map<String, dynamic>.from(raw as Map);
  });
});
