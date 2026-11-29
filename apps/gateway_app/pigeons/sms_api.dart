// Platform contract between the Dart gateway and the Android telephony stack.
//
// Regenerate after editing:
//   cd apps/gateway_app
//   dart run pigeon --input pigeons/sms_api.dart
//
// Generated output (committed to the repo so a clean checkout builds without codegen):
//   lib/platform/sms_api.g.dart
//   android/app/src/main/kotlin/com/localsmsgateway/gateway_app/SmsApi.g.kt

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/platform/sms_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/com/localsmsgateway/gateway_app/SmsApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.localsmsgateway.gateway_app'),
    dartPackageName: 'gateway_app',
  ),
)
/// Which half of the SMS lifecycle a [SmsPartResult] reports on.
enum SmsResultKind {
  /// The carrier accepted (or rejected) the outgoing part.
  sent,

  /// The handset received a delivery report from the network.
  delivered,
}

/// One active SIM on the device.
class SimInfo {
  late int subscriptionId;
  late int slotIndex;
  String? carrierName;
  String? displayName;
  String? phoneNumber;
}

/// A single outbound send. Long bodies are split into parts by the platform.
class SendSmsRequest {
  /// Our own message id; echoed back on every [SmsPartResult].
  late String messageId;

  /// Subscription to send on. Null uses the system default SMS subscription.
  int? subscriptionId;

  late String address;
  late String body;
}

class SendSmsResult {
  /// How many parts the platform actually split the body into.
  late int partCount;
}

/// Result for one part of one message. Arrives asynchronously, possibly after
/// the app process was restarted.
class SmsPartResult {
  late String messageId;
  late int partIndex;
  late SmsResultKind kind;

  /// Activity.RESULT_OK (-1) means success; anything else is a failure code.
  late int resultCode;

  /// Human-readable mapping of [resultCode], e.g. "RESULT_ERROR_NO_SERVICE".
  String? errorName;

  late int timestampMs;
}

/// An inbound SMS, reassembled from its PDUs.
class InboundSms {
  late String fromAddress;
  late String body;
  late int timestampMs;
  late int subscriptionId;
}

@HostApi()
abstract class SmsHostApi {
  /// True when SEND_SMS, RECEIVE_SMS and READ_PHONE_STATE are all granted.
  bool hasSmsPermissions();

  /// Active SIMs. Empty when READ_PHONE_STATE is missing or no SIM is present.
  List<SimInfo> listSims();

  /// Subscription id the system would use by default, or -1 when unknown.
  int defaultSmsSubscriptionId();

  /// Hands the body to SmsManager. Returns as soon as the parts are queued with
  /// the radio; outcomes arrive via [SmsFlutterApi.onEventsAvailable].
  SendSmsResult sendSms(SendSmsRequest request);

  /// Returns and clears the persisted send/delivery results.
  List<SmsPartResult> drainPartResults();

  /// Returns and clears the persisted inbound messages.
  List<InboundSms> drainInboundSms();

  /// Whether the app is exempt from Doze/battery optimisation.
  bool isIgnoringBatteryOptimizations();

  /// Opens the system dialog asking for the battery optimisation exemption.
  void requestIgnoreBatteryOptimizations();

  /// Opens this app's OEM auto-start settings page when one can be located.
  /// Returns false when no known page exists for the device.
  bool openAutoStartSettings();

  /// Device model shown on the dashboard and in /api/v1/health.
  String deviceName();
}

@FlutterApi()
abstract class SmsFlutterApi {
  /// Broadcast receivers persist their events and then ping this so Dart can
  /// drain them. Fired on the platform thread; may arrive in bursts.
  void onEventsAvailable();
}
