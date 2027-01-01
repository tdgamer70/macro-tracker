/// One person tracking on this phone. Everything they log lives in their own
/// database, named from [id] (see AppDatabase.forProfile).
class Profile {
  const Profile({required this.id, required this.name});

  /// The profile that owns everything logged before profiles existed.
  static const firstId = 1;

  final int id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory Profile.fromJson(Map<String, dynamic> m) =>
      Profile(id: m['id'] as int, name: m['name'] as String);
}
