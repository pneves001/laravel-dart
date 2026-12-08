import '../laravel_dart.dart';

/// Port of `routes/web.php`.
void registerWebRoutes(Router router) {
  router.get('/', (Request request) {
    return view('welcome');
  });
}
