import 'package:flutter/material.dart';

import '../../../core/ui/status_chip.dart';

/// Instant, never-recorded camera and microphone status from the native
/// detector (D036). It only drives the candidate's on-screen badges; HR flags
/// come from confirmed incidents, so nothing here is uploaded or counted.
@immutable
class LiveProctorStatus {
  const LiveProctorStatus({
    this.phones = 0,
    this.extraPeople = 0,
    this.personPresent = true,
    this.obstructed = false,
    this.speaking = false,
  });

  static const clear = LiveProctorStatus();

  final int phones;

  /// Number of people when two or more are in view, otherwise 0.
  final int extraPeople;
  final bool personPresent;
  final bool obstructed;
  final bool speaking;

  bool get visualIssue =>
      phones > 0 || extraPeople >= 2 || !personPresent || obstructed;

  /// Applies a native `liveStatus` payload, keeping the speaking state.
  LiveProctorStatus withVision(Map<String, Object?> payload) =>
      LiveProctorStatus(
        phones: (payload['phones'] as num?)?.toInt() ?? 0,
        extraPeople: (payload['people'] as num?)?.toInt() ?? 0,
        personPresent: payload['personPresent'] as bool? ?? true,
        obstructed: payload['obstructed'] as bool? ?? false,
        speaking: speaking,
      );

  LiveProctorStatus withSpeaking(bool value) => LiveProctorStatus(
    phones: phones,
    extraPeople: extraPeople,
    personPresent: personPresent,
    obstructed: obstructed,
    speaking: value,
  );

  /// The most important current observation, or null when all is clear.
  String? get headline {
    if (phones >= 2) return '$phones phones in view';
    if (phones == 1) return 'Phone in view';
    if (extraPeople >= 2) return '$extraPeople people in view';
    if (obstructed) return 'Camera covered';
    if (!personPresent) return 'No one in view';
    if (speaking) return 'Speaking detected';
    return null;
  }

  IconData get headlineIcon {
    if (phones > 0) return Icons.smartphone_rounded;
    if (extraPeople >= 2) return Icons.groups_rounded;
    if (obstructed) return Icons.videocam_off_outlined;
    if (!personPresent) return Icons.person_off_outlined;
    return Icons.mic_rounded;
  }

  @override
  bool operator ==(Object other) =>
      other is LiveProctorStatus &&
      other.phones == phones &&
      other.extraPeople == extraPeople &&
      other.personPresent == personPresent &&
      other.obstructed == obstructed &&
      other.speaking == speaking;

  @override
  int get hashCode =>
      Object.hash(phones, extraPeople, personPresent, obstructed, speaking);
}

/// Status chip with the current headline; empty when nothing is observed.
class LiveProctorChip extends StatelessWidget {
  const LiveProctorChip({required this.status, super.key});

  final LiveProctorStatus status;

  @override
  Widget build(BuildContext context) {
    final headline = status.headline;
    if (headline == null) return const SizedBox.shrink();
    return StatusChip(
      key: const Key('proctor_live_status'),
      label: headline,
      tone: status.visualIssue ? StatusTone.error : StatusTone.info,
      icon: status.headlineIcon,
    );
  }
}

/// Compact icon strip for the camera picture-in-picture preview.
class LiveProctorPipStrip extends StatelessWidget {
  const LiveProctorPipStrip({required this.status, super.key});

  final LiveProctorStatus status;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      if (status.phones > 0)
        _badge(Icons.smartphone_rounded, Colors.redAccent, status.phones),
      if (status.extraPeople >= 2)
        _badge(Icons.groups_rounded, Colors.amberAccent, status.extraPeople),
      if (!status.personPresent)
        _badge(Icons.person_off_outlined, Colors.amberAccent, null),
      if (status.obstructed)
        _badge(Icons.videocam_off_outlined, Colors.amberAccent, null),
      if (status.speaking)
        _badge(Icons.mic_rounded, Colors.lightBlueAccent, null),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Container(
        color: Colors.black54,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: items,
        ),
      ),
    );
  }

  Widget _badge(IconData icon, Color color, int? count) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: color),
      if (count != null && count > 1)
        Text(
          '$count',
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
    ],
  );
}
