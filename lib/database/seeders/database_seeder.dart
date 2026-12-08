import '../../laravel_dart.dart';
import '../factories/user_factory.dart';

/// Port of `Database\Seeders\DatabaseSeeder`.
class DatabaseSeeder extends Seeder {
  @override
  void run() {
    UserFactory(db).create({
      'name': 'Test User',
      'email': 'test@example.com',
    });
  }
}
