part of 'testing.dart';

/// Lightweight Faker utility matching Laravel's `fake()` helper.
class Faker {
  final Random _rng;
  Faker([int? seed]) : _rng = Random(seed);

  static const _firstNames = [
    'Ada',
    'Alan',
    'Grace',
    'Linus',
    'Margaret',
    'Donald',
    'Barbara',
    'Tim',
  ];
  static const _lastNames = [
    'Lovelace',
    'Turing',
    'Hopper',
    'Torvalds',
    'Hamilton',
    'Knuth',
    'Liskov',
    'Berners-Lee',
  ];

  String name() =>
      '${_firstNames[_rng.nextInt(_firstNames.length)]} ${_lastNames[_rng.nextInt(_lastNames.length)]}';

  String safeEmail() {
    final first = _firstNames[_rng.nextInt(_firstNames.length)].toLowerCase();
    final num = _rng.nextInt(100000);
    return '$first.$num@example.org';
  }

  String sentence([int words = 6]) {
    const vocab = [
      'laravel',
      'dart',
      'framework',
      'clean',
      'elegant',
      'reactive',
      'scalable',
      'builder',
      'schema',
      'router',
    ];
    return '${List.generate(words, (_) => vocab[_rng.nextInt(vocab.length)]).join(' ')}.';
  }

  int numberBetween([int min = 1, int max = 100]) =>
      min + _rng.nextInt(max - min + 1);
}
