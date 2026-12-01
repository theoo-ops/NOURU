/// The seven nutrients NOURU tracks everywhere (food logs, summaries, catalog).
/// Units: calories in kcal, sodium in mg, everything else in grams.
library;

/// Round [value] to [dp] decimal places without float artefacts
/// (0.1 + 0.2 -> 0.3).
double roundTo(double value, [int dp = 1]) {
  final m = _pow10(dp);
  return ((value + 1e-9) * m).round() / m;
}

double _pow10(int dp) {
  var m = 1.0;
  for (var i = 0; i < dp; i++) {
    m *= 10;
  }
  return m;
}

/// Any value -> finite, non-negative double (bad data becomes 0).
double safeNumber(Object? value) {
  final n = value is num ? value.toDouble() : double.tryParse('$value');
  if (n == null || n.isNaN || n.isInfinite || n <= 0) return 0;
  return n;
}

class Nutrients {
  const Nutrients({
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.fiber = 0,
    this.sugar = 0,
    this.sodium = 0,
  });

  final double calories; // kcal
  final double protein; // g
  final double carbs; // g
  final double fat; // g
  final double fiber; // g
  final double sugar; // g
  final double sodium; // mg

  static const zero = Nutrients();

  static const keys = ['calories', 'protein', 'carbs', 'fat', 'fiber', 'sugar', 'sodium'];

  /// Builds from untrusted data (Firestore map, JSON). Missing, negative,
  /// NaN or non-numeric fields become 0.
  factory Nutrients.fromMap(Object? map) {
    if (map is! Map) return zero;
    return Nutrients(
      calories: safeNumber(map['calories']),
      protein: safeNumber(map['protein']),
      carbs: safeNumber(map['carbs']),
      fat: safeNumber(map['fat']),
      fiber: safeNumber(map['fiber']),
      sugar: safeNumber(map['sugar']),
      sodium: safeNumber(map['sodium']),
    );
  }

  /// Firestore/JSON map containing all seven keys (security rules require all of them).
  Map<String, double> toMap() => {
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'fiber': fiber,
        'sugar': sugar,
        'sodium': sodium,
      };

  Nutrients operator +(Nutrients o) => Nutrients(
        calories: calories + o.calories,
        protein: protein + o.protein,
        carbs: carbs + o.carbs,
        fat: fat + o.fat,
        fiber: fiber + o.fiber,
        sugar: sugar + o.sugar,
        sodium: sodium + o.sodium,
      );

  Nutrients scale(double factor) {
    final f = safeNumber(factor);
    return Nutrients(
      calories: calories * f,
      protein: protein * f,
      carbs: carbs * f,
      fat: fat * f,
      fiber: fiber * f,
      sugar: sugar * f,
      sodium: sodium * f,
    );
  }

  /// Calories and sodium as whole numbers; grams to one decimal.
  Nutrients rounded() => Nutrients(
        calories: roundTo(calories, 0),
        protein: roundTo(protein, 1),
        carbs: roundTo(carbs, 1),
        fat: roundTo(fat, 1),
        fiber: roundTo(fiber, 1),
        sugar: roundTo(sugar, 1),
        sodium: roundTo(sodium, 0),
      );

  @override
  bool operator ==(Object other) =>
      other is Nutrients &&
      other.calories == calories &&
      other.protein == protein &&
      other.carbs == carbs &&
      other.fat == fat &&
      other.fiber == fiber &&
      other.sugar == sugar &&
      other.sodium == sodium;

  @override
  int get hashCode => Object.hash(calories, protein, carbs, fat, fiber, sugar, sodium);

  @override
  String toString() => 'Nutrients(${toMap()})';
}
