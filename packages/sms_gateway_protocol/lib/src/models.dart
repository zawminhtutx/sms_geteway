class HealthResponse {
  final String status;
  final String device;
  final String version;

  const HealthResponse({
    required this.status,
    required this.device,
    required this.version,
  });

  factory HealthResponse.fromJson(Map<String, dynamic> j) => HealthResponse(
        status: j['status'] as String,
        device: j['device'] as String,
        version: j['version'] as String,
      );

  Map<String, dynamic> toJson() => {
        'status': status,
        'device': device,
        'version': version,
      };
}

class SimInfoDto {
  final int subscriptionId;
  final int slotIndex;
  final String? carrierName;
  final String? displayName;
  final String? phoneNumber;

  const SimInfoDto({
    required this.subscriptionId,
    required this.slotIndex,
    this.carrierName,
    this.displayName,
    this.phoneNumber,
  });

  factory SimInfoDto.fromJson(Map<String, dynamic> j) => SimInfoDto(
        subscriptionId: j['subscriptionId'] as int,
        slotIndex: j['slotIndex'] as int,
        carrierName: j['carrierName'] as String?,
        displayName: j['displayName'] as String?,
        phoneNumber: j['phoneNumber'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'subscriptionId': subscriptionId,
        'slotIndex': slotIndex,
        if (carrierName != null) 'carrierName': carrierName,
        if (displayName != null) 'displayName': displayName,
        if (phoneNumber != null) 'phoneNumber': phoneNumber,
      };
}

class SimsResponse {
  final List<SimInfoDto> sims;

  const SimsResponse({required this.sims});

  factory SimsResponse.fromJson(Map<String, dynamic> j) => SimsResponse(
        sims: (j['sims'] as List)
            .map((e) => SimInfoDto.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'sims': sims.map((e) => e.toJson()).toList(),
      };
}

class SendSmsRequest {
  final String to;
  final String body;
  final int? subscriptionId;

  const SendSmsRequest({
    required this.to,
    required this.body,
    this.subscriptionId,
  });

  factory SendSmsRequest.fromJson(Map<String, dynamic> j) {
    final to = j['to'] as String?;
    final body = j['body'] as String?;
    if (to == null || to.trim().isEmpty) {
      throw ArgumentError('Missing required field: to');
    }
    if (body == null || body.isEmpty) {
      throw ArgumentError('Missing required field: body');
    }
    return SendSmsRequest(
      to: to.trim(),
      body: body,
      subscriptionId: j['subscriptionId'] as int?,
    );
  }

  Map<String, dynamic> toJson() => {
        'to': to,
        'body': body,
        if (subscriptionId != null) 'subscriptionId': subscriptionId,
      };
}

class SendSmsResponse {
  final String messageId;
  final int partCount;

  const SendSmsResponse({required this.messageId, required this.partCount});

  factory SendSmsResponse.fromJson(Map<String, dynamic> j) => SendSmsResponse(
        messageId: j['messageId'] as String,
        partCount: j['partCount'] as int,
      );

  Map<String, dynamic> toJson() => {
        'messageId': messageId,
        'partCount': partCount,
      };
}

class InboundSmsDto {
  final String from;
  final String body;
  final int timestampMs;
  final int subscriptionId;

  const InboundSmsDto({
    required this.from,
    required this.body,
    required this.timestampMs,
    required this.subscriptionId,
  });

  factory InboundSmsDto.fromJson(Map<String, dynamic> j) => InboundSmsDto(
        from: j['from'] as String,
        body: j['body'] as String,
        timestampMs: j['timestampMs'] as int,
        subscriptionId: j['subscriptionId'] as int,
      );

  Map<String, dynamic> toJson() => {
        'from': from,
        'body': body,
        'timestampMs': timestampMs,
        'subscriptionId': subscriptionId,
      };
}

class InboundSmsResponse {
  final List<InboundSmsDto> messages;

  const InboundSmsResponse({required this.messages});

  factory InboundSmsResponse.fromJson(Map<String, dynamic> j) =>
      InboundSmsResponse(
        messages: (j['messages'] as List)
            .map((e) => InboundSmsDto.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'messages': messages.map((e) => e.toJson()).toList(),
      };
}
