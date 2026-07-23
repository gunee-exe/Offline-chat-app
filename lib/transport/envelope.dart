import 'dart:convert';

/// The kind of message an [Envelope] carries. `text` and `reaction` cover chat;
/// `fileOffer` announces a file the recipient can download; `groupInvite` shares
/// a group's membership so both ends hold the same conversation.
enum EnvelopeType { text, reaction, fileOffer, groupInvite, unknown }

/// The wire format for everything sent between devices. A dumb transport
/// (WebSocket) carries these JSON objects; the [type] tells the receiver how to
/// read [payload]. No signature field — identity verification is out of scope;
/// the transport is responsible for delivery only.
class Envelope {
  const Envelope({
    required this.type,
    required this.senderUsername,
    required this.timestamp,
    required this.payload,
  });

  final EnvelopeType type;
  final String senderUsername;
  final int timestamp; // epoch millis
  final Map<String, dynamic> payload;

  factory Envelope.now({
    required EnvelopeType type,
    required String senderUsername,
    required Map<String, dynamic> payload,
  }) =>
      Envelope(
        type: type,
        senderUsername: senderUsername,
        timestamp: DateTime.now().millisecondsSinceEpoch,
        payload: payload,
      );

  static EnvelopeType _typeFromWire(String? s) => switch (s) {
        'text' => EnvelopeType.text,
        'reaction' => EnvelopeType.reaction,
        'file_offer' => EnvelopeType.fileOffer,
        'group_invite' => EnvelopeType.groupInvite,
        _ => EnvelopeType.unknown,
      };

  String get _typeWire => switch (type) {
        EnvelopeType.text => 'text',
        EnvelopeType.reaction => 'reaction',
        EnvelopeType.fileOffer => 'file_offer',
        EnvelopeType.groupInvite => 'group_invite',
        EnvelopeType.unknown => 'unknown',
      };

  Map<String, dynamic> toJson() => {
        'type': _typeWire,
        'senderUsername': senderUsername,
        'timestamp': timestamp,
        'payload': payload,
      };

  String encode() => jsonEncode(toJson());

  /// Parse an incoming frame. Returns null on anything malformed so a bad peer
  /// can't crash us.
  static Envelope? tryParse(dynamic data) {
    if (data is! String) return null;
    try {
      final map = jsonDecode(data) as Map<String, dynamic>;
      final sender = map['senderUsername'];
      if (sender is! String || sender.isEmpty) return null;
      return Envelope(
        type: _typeFromWire(map['type'] as String?),
        senderUsername: sender,
        timestamp: (map['timestamp'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
        payload: map['payload'] is Map
            ? Map<String, dynamic>.from(map['payload'] as Map)
            : const {},
      );
    } catch (_) {
      return null;
    }
  }
}
