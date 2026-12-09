const String tailwindV4Css = '''@import "tailwindcss";

@theme {
  --font-sans: "Instrument Sans", ui-sans-serif, system-ui, sans-serif;
}
''';

const String bootstrapScss = '''@import 'bootstrap/scss/bootstrap';
''';

const String inertiaRootBladeTemplate = '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="csrf-token" content="{{ _token }}">
  <title>{{ title }}</title>
</head>
<body class="font-sans antialiased">
  @yield('content')
</body>
</html>
''';

String bladeLayoutTemplate(String title) => '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="csrf-token" content="{{ _token }}">
  <title>$title</title>
</head>
<body class="min-h-screen bg-zinc-50 text-zinc-900 dark:bg-zinc-950 dark:text-zinc-100">
  <div class="container mx-auto p-6">
    @yield('content')
  </div>
</body>
</html>
''';

String bladeDashboardTemplate(String heading) => '''@extends('layouts.app')
@section('content')
  <h1 class="text-2xl font-semibold mb-4">$heading</h1>
  <p>You are logged in!</p>
@endsection
''';

String bladeLoginTemplate(String action) => '''@extends('layouts.guest')
@section('content')
  <form method="POST" action="$action" class="space-y-4 max-w-md mx-auto">
    @csrf
    <h1 class="text-xl font-semibold">Log in</h1>
    <input type="email" name="email" required placeholder="Email" class="w-full border rounded px-3 py-2">
    <input type="password" name="password" required placeholder="Password" class="w-full border rounded px-3 py-2">
    <button type="submit" class="px-4 py-2 bg-zinc-900 text-white rounded">Log in</button>
  </form>
@endsection
''';

String bladeRegisterTemplate() => '''@extends('layouts.guest')
@section('content')
  <form method="POST" action="/register" class="space-y-4 max-w-md mx-auto">
    @csrf
    <h1 class="text-xl font-semibold">Register</h1>
    <input type="text" name="name" required placeholder="Name" class="w-full border rounded px-3 py-2">
    <input type="email" name="email" required placeholder="Email" class="w-full border rounded px-3 py-2">
    <input type="password" name="password" required placeholder="Password" class="w-full border rounded px-3 py-2">
    <input type="password" name="password_confirmation" required placeholder="Confirm Password" class="w-full border rounded px-3 py-2">
    <button type="submit" class="px-4 py-2 bg-zinc-900 text-white rounded">Register</button>
  </form>
@endsection
''';

String bladeSimplePage(String heading) => '''@extends('layouts.app')
@section('content')
  <h1 class="text-2xl font-semibold mb-4">$heading</h1>
@endsection
''';

const String fluxButtonBladeTemplate =
    '<button class="inline-flex items-center px-4 py-2 rounded-lg bg-zinc-900 text-white text-sm font-medium">{{ label }}</button>';
