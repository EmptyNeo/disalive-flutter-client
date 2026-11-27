class PollOption {
  const PollOption(this.id, this.text, this.emoji);
  final String id;
  final String text;
  final String? emoji;
  factory PollOption.fromMap(Map data) => PollOption(
    '${data['id']}',
    data['text'] as String? ?? '',
    data['emoji'] as String?,
  );
}

class Poll {
  const Poll({required this.raw});
  final Map<String, dynamic> raw;
  String get question => raw['question'] as String? ?? '';
  bool get multiple => raw['multiple'] == true || raw['multiple'] == 1;
  int get version => int.tryParse('${raw['version']}') ?? 0;
  int get totalVoters => int.tryParse('${raw['totalVoters']}') ?? 0;
  List<PollOption> get options => (raw['options'] as List? ?? [])
      .whereType<Map>()
      .map(PollOption.fromMap)
      .toList();
  List<String>? get myVotes => raw['myVotes'] is List
      ? (raw['myVotes'] as List).map((e) => '$e').toList()
      : null;
  DateTime? get expiresAt => DateTime.tryParse('${raw['expiresAt']}');
  bool get ended =>
      (raw['endedAt'] != null && '${raw['endedAt']}'.isNotEmpty) ||
      (expiresAt != null && !expiresAt!.isAfter(DateTime.now()));
  int count(String id) {
    final counts = raw['counts'];
    if (counts is Map) return int.tryParse('${counts[id]}') ?? 0;
    if (counts is List) {
      final index = int.tryParse(id);
      if (index != null && index >= 0 && index < counts.length) {
        return int.tryParse('${counts[index]}') ?? 0;
      }
    }
    return 0;
  }

  Poll withVotes(List<String>? votes) => Poll(raw: {...raw, 'myVotes': ?votes});
}
