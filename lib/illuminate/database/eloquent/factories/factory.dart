part of '../../database.dart';

/// Base Model Factory (`Illuminate\Database\Eloquent\Factories\Factory`).
abstract class ModelFactory<T extends Model> {
  final DatabaseConnection? connection;
  int _count = 1;

  ModelFactory([this.connection]);

  Map<String, dynamic> definition();

  T makeInstance(Map<String, dynamic> attributes);

  ModelFactory<T> count(int count) {
    _count = count;
    return this;
  }

  List<T> makeMany([Map<String, dynamic> overrides = const {}]) {
    return List.generate(_count, (_) {
      final attrs = {...definition(), ...overrides};
      return makeInstance(attrs);
    });
  }

  T make([Map<String, dynamic> overrides = const {}]) =>
      makeMany(overrides).first;

  T create([Map<String, dynamic> overrides = const {}]) {
    final model = make(overrides);
    model.save();
    return model;
  }

  List<T> createMany([Map<String, dynamic> overrides = const {}]) {
    final models = makeMany(overrides);
    for (final m in models) {
      m.save();
    }
    return models;
  }
}
