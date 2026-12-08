import '../laravel_dart.dart';

/// Port of `routes/console.php`.
void registerConsoleRoutes(ConsoleApplication artisan) {
  artisan.command('inspire', (cmd) {
    cmd.comment(Inspiring.quote());
  }).purpose('Display an inspiring quote');
}
