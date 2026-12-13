class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    required this.currentWeightKg,
    required this.daysLogged,
    required this.dayStreak,
    required this.goalWeightKg,
    required this.goalTitle,
    required this.goalNote,
  });

  final String name;
  final String email;
  final double currentWeightKg;
  final int daysLogged;
  final int dayStreak;
  final double goalWeightKg;

  /// "A healthier, balanced me"
  final String goalTitle;

  /// "Steady & sustainable"
  final String goalNote;
}
