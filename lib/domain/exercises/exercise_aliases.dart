/// Other names of built-in exercises (by seed key), only used by the search:
/// English names, colloquial names and common spellings. Static app content.
const Map<String, List<String>> kExerciseAliases = {
  'bench_press': ['Bench Press', 'Flachbankdrücken', 'Bankpresse'],
  'incline_bench_press': ['Incline Bench Press', 'Schrägbank'],
  'decline_bench_press': ['Decline Bench Press'],
  'dumbbell_bench_press': ['Dumbbell Bench Press', 'KH Bankdrücken'],
  'incline_dumbbell_press': ['Incline Dumbbell Press', 'Schrägbank'],
  'dumbbell_fly': ['Fliegende', 'Dumbbell Fly'],
  'cable_crossover': ['Cable Fly', 'Fliegende am Kabel', 'Kabelziehen'],
  'pec_deck': ['Pec Deck', 'Brustfliegende', 'Chest Fly', 'Schmetterling'],
  'reverse_pec_deck': [
    'Reverse Butterfly',
    'Rear Delt Machine',
    'Butterfly rückwärts',
    'Reverse Fly Maschine',
  ],
  'chest_press_machine': ['Chest Press', 'Brustdrücken'],
  'dips': ['Barrenstütz'],
  'push_up': ['Push Up', 'Pushups'],
  'squat': ['Squat', 'Squats', 'Back Squat'],
  'front_squat': ['Front Squat'],
  'leg_press': ['Leg Press'],
  'hack_squat': ['Hack Squat'],
  'bulgarian_split_squat': ['Bulgarian Split Squat'],
  'lunges': ['Lunges'],
  'leg_extension': ['Leg Extension', 'Beinstreckung'],
  'lying_leg_curl': ['Leg Curl', 'Beincurl'],
  'seated_leg_curl': ['Leg Curl', 'Beincurl'],
  'deadlift': ['Deadlift'],
  'romanian_deadlift': ['Romanian Deadlift', 'RDL'],
  'hip_thrust': ['Hüftheben', 'Beckenheben'],
  'standing_calf_raise': ['Calf Raise'],
  'seated_calf_raise': ['Calf Raise'],
  'adductor_machine': ['Adductor', 'Beine zusammen'],
  'abductor_machine': ['Abductor', 'Beine auseinander'],
  'pull_up': ['Pull Up', 'Pullups'],
  'chin_up': ['Chin Up'],
  'lat_pulldown': ['Lat Pulldown', 'Lat Ziehen', 'Latziehen'],
  'barbell_row': ['Barbell Row', 'Vorgebeugtes Rudern'],
  'dumbbell_row': ['Dumbbell Row'],
  'seated_cable_row': ['Cable Row', 'Rudern am Kabel'],
  't_bar_row': ['T Bar Row'],
  'straight_arm_pulldown': ['Straight Arm Pulldown', 'Pullover'],
  'shrugs': ['Schulterheben', 'Nackenziehen'],
  'back_extension': ['Back Extension'],
  'overhead_press': ['Overhead Press', 'Military Press', 'OHP'],
  'dumbbell_shoulder_press': ['Dumbbell Shoulder Press'],
  'shoulder_press_machine': ['Shoulder Press', 'Schulterdrücken Maschine'],
  'lateral_raise': ['Lateral Raise'],
  'cable_lateral_raise': ['Cable Lateral Raise'],
  'front_raise': ['Front Raise'],
  'reverse_fly': ['Rear Delt Fly', 'Reverse Butterfly', 'Fliegende vorgebeugt'],
  'upright_row': ['Upright Row'],
  'barbell_curl': ['Barbell Curl'],
  'dumbbell_curl': ['Dumbbell Curl'],
  'preacher_curl': ['Preacher Curl', 'Larry Scott'],
  'cable_curl': ['Cable Curl'],
  'triceps_pushdown': ['Pushdown', 'Trizepsziehen'],
  'french_press': ['Skull Crusher'],
  'overhead_triceps_extension': ['Triceps Extension'],
  'close_grip_bench_press': ['Close Grip Bench Press'],
  'wrist_curl': ['Wrist Curl'],
  'plank': ['Unterarmstütz', 'Brett'],
  'side_plank': ['Side Plank', 'Seitlicher Unterarmstütz'],
  'crunch': ['Sit Up', 'Situps', 'Bauchpresse'],
  'hanging_leg_raise': ['Leg Raise'],
  'ab_wheel': ['Bauchroller', 'Ab Wheel'],
  'wall_sit': ['Wall Sit', 'Wandsitz'],
  'dead_hang': ['Dead Hang'],
  'running': ['Joggen', 'Laufband', 'Treadmill', 'Running'],
  'cycling': ['Fahrrad', 'Bike', 'Spinning', 'Heimtrainer'],
  'rowing_machine': ['Rowing', 'Rudern', 'Ruderergometer'],
  'elliptical': ['Ellipsentrainer', 'Elliptical'],
  'stair_climber': ['Treppensteiger', 'Stairmaster'],
  'jump_rope': ['Seilhüpfen', 'Jump Rope'],
};

/// Machines that train two directions: built-in exercises with their
/// counterpart (seed keys, each pair once).
const List<(String, String)> kOppositeExercises = [
  ('pec_deck', 'reverse_pec_deck'),
  ('adductor_machine', 'abductor_machine'),
  ('leg_extension', 'seated_leg_curl'),
];

/// Seed key of the other direction of [seedKey] (null = none).
String? oppositeSeedKey(String? seedKey) {
  for (final (a, b) in kOppositeExercises) {
    if (seedKey == a) return b;
    if (seedKey == b) return a;
  }
  return null;
}
