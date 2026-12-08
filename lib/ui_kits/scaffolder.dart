/// Multi-kit Scaffolding Generator & Artisan CLI commands for all Laravel UI Kits
/// (`laravel/ui`, `laravel/breeze`, `laravel/jetstream`, and Laravel 12/13 Starter Kits).
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../illuminate/console/console.dart';
import '../illuminate/foundation/foundation.dart';
import 'auth_controllers.dart';

/// Publishes views, CSS/Tailwind v4 assets, Inertia React/Vue/Svelte pages, Livewire/Flux
/// components, and `package.json` dependencies into a Laravel Dart project.
class UiKitScaffolder {
  final Application app;

  UiKitScaffolder(this.app);

  List<String> install(
    UiKitKind kit, {
    bool teams = false,
    bool api = false,
    bool workos = false,
    bool force = false,
  }) {
    final files = <String, String>{};
    final includeTeams = teams || kit.isJetstream;
    final includeApi = api || kit.isJetstream;

    // 1. Stylesheets & root app views
    if (kit == UiKitKind.laravelUiBootstrap ||
        kit == UiKitKind.laravelUiVue ||
        kit == UiKitKind.laravelUiReact) {
      files['resources/sass/app.scss'] = _bootstrapScss;
      files['resources/views/layouts/app.blade.html'] = _bladeLayoutTemplate('Laravel');
      files['resources/views/auth/login.blade.html'] = _bladeLoginTemplate('/login');
      files['resources/views/auth/register.blade.html'] = _bladeRegisterTemplate();
      files['resources/views/home.blade.html'] = _bladeDashboardTemplate('Home');
      if (kit == UiKitKind.laravelUiVue) {
        files['resources/js/components/ExampleComponent.vue'] = _vueExampleComponent;
      } else if (kit == UiKitKind.laravelUiReact) {
        files['resources/js/components/Example.jsx'] = _reactExampleComponent;
      }
      files['package.json'] = _packageJsonForKit(kit);
    } else if (kit.isApiOnly) {
      files['package.json'] = _packageJsonForKit(kit);
    } else if (kit.isFlutter) {
      files['flutter_app/pubspec.yaml'] = _flutterAppPubspec;
      files['flutter_app/lib/config/backend.dart'] = _flutterBackendConfig(
        baseUrl: app.config.get<String>('app.url') ?? 'http://127.0.0.1:8000',
        reverbHost: app.config.get<String>('reverb.host') ?? '127.0.0.1',
        reverbPort: app.config.get<int>('reverb.port') ?? 8080,
        reverbAppKey: app.config.get<String>('reverb.app_key') ?? 'laravel-key',
      );
      files['flutter_app/lib/main.dart'] = _flutterMainDart;
    } else if (kit.isInertia) {
      files['resources/css/app.css'] = _tailwindV4Css;
      files['resources/views/app.blade.html'] = _inertiaRootBladeTemplate;
      final ext = (kit == UiKitKind.starterReact || kit == UiKitKind.breezeReact)
          ? 'tsx'
          : (kit == UiKitKind.starterSvelte ? 'svelte' : 'vue');

      files['resources/js/app.${ext == 'tsx' ? 'tsx' : 'ts'}'] = _inertiaEntrypoint(ext);
      files['resources/js/pages/Dashboard.$ext'] = _inertiaPageStub(ext, 'Dashboard');
      files['resources/js/pages/auth/Login.$ext'] = _inertiaPageStub(ext, 'Login');
      files['resources/js/pages/auth/Register.$ext'] = _inertiaPageStub(ext, 'Register');
      files['resources/js/pages/auth/ForgotPassword.$ext'] =
          _inertiaPageStub(ext, 'ForgotPassword');
      files['resources/js/pages/auth/TwoFactorChallenge.$ext'] =
          _inertiaPageStub(ext, 'TwoFactorChallenge');
      files['resources/js/pages/settings/Profile.$ext'] =
          _inertiaPageStub(ext, 'Profile');
      files['resources/js/pages/settings/Password.$ext'] =
          _inertiaPageStub(ext, 'Password');
      files['resources/js/pages/settings/Appearance.$ext'] =
          _inertiaPageStub(ext, 'Appearance');
      if (kit.isStarterKit) {
        files['resources/js/pages/settings/TwoFactor.$ext'] =
            _inertiaPageStub(ext, 'TwoFactor');
      }
      if (includeTeams) {
        files['resources/js/pages/Teams/Show.$ext'] = _inertiaPageStub(ext, 'TeamSettings');
      }
      if (includeApi) {
        files['resources/js/pages/API/Index.$ext'] = _inertiaPageStub(ext, 'ApiTokens');
      }
      if (ext == 'tsx') {
        files['resources/js/components/ui/button.tsx'] = _shadcnButtonTsx;
        files['resources/js/layouts/app-layout.tsx'] = _reactAppLayoutTsx;
      } else if (ext == 'vue') {
        files['resources/js/components/ui/Button.vue'] = _shadcnVueButton;
        files['resources/js/layouts/AppLayout.vue'] = _vueAppLayout;
      } else {
        files['resources/js/layouts/AppLayout.svelte'] = _svelteAppLayout;
      }
      files['package.json'] = _packageJsonForKit(kit);
    } else {
      // Blade / Livewire / Flux Starter Kit / Jetstream Livewire
      files['resources/css/app.css'] = _tailwindV4Css;
      files['resources/views/layouts/app.blade.html'] = _bladeLayoutTemplate('Dashboard');
      files['resources/views/layouts/guest.blade.html'] = _bladeLayoutTemplate('Auth');
      files['resources/views/dashboard.blade.html'] = _bladeDashboardTemplate('Dashboard');
      files['resources/views/auth/login.blade.html'] = _bladeLoginTemplate('/login');
      files['resources/views/auth/register.blade.html'] = _bladeRegisterTemplate();
      files['resources/views/auth/forgot-password.blade.html'] = _bladeSimplePage('Forgot Password');
      files['resources/views/auth/two-factor-challenge.blade.html'] =
          _bladeSimplePage('Two-Factor Challenge');
      files['resources/views/auth/verify-email.blade.html'] =
          _bladeSimplePage('Verify Email');
      files['resources/views/settings/profile.blade.html'] =
          _bladeSimplePage('Profile Settings');
      files['resources/views/settings/password.blade.html'] =
          _bladeSimplePage('Password Settings');
      files['resources/views/settings/appearance.blade.html'] =
          _bladeSimplePage('Appearance Settings');
      if (kit.isStarterKit || kit.isJetstream) {
        files['resources/views/settings/two-factor.blade.html'] =
            _bladeSimplePage('Two-Factor Authentication');
      }
      if (kit.isStarterKit) {
        files['resources/views/flux/button.blade.html'] =
            '<button class="inline-flex items-center px-4 py-2 rounded-lg bg-zinc-900 text-white text-sm font-medium">{{ label }}</button>';
      }
      files['package.json'] = _packageJsonForKit(kit);
    }

    files['config/ui_kit.json'] = const JsonEncoder.withIndent('  ').convert({
      'kit': kit.id,
      'package': kit.package,
      'label': kit.label,
      'teams': includeTeams,
      'api': includeApi,
      'workos': workos,
    });

    final written = <String>[];
    final canonicalBase = p.canonicalize(app.basePath);

    for (final entry in files.entries) {
      final rel = entry.key;
      final dest = p.canonicalize(p.join(canonicalBase, rel));
      if (!p.isWithin(canonicalBase, dest)) {
        throw ArgumentError('Path traversal rejected during UI kit scaffolding: [$rel]');
      }
      final file = File(dest);
      if (file.existsSync() && !force && rel != 'config/ui_kit.json') {
        continue;
      }
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(entry.value);
      written.add(rel);
    }

    return written;
  }

  static String _packageJsonForKit(UiKitKind kit) {
    final deps = <String, String>{};
    final devDeps = <String, String>{
      'laravel-vite-plugin': '^3.1',
      'vite': '^8.0.0',
    };

    switch (kit) {
      case UiKitKind.laravelUiBootstrap:
        devDeps['bootstrap'] = '^5.3.0';
        devDeps['@popperjs/core'] = '^2.11.8';
        devDeps['sass'] = '^1.77.0';
      case UiKitKind.laravelUiVue:
        deps['vue'] = '^3.5.0';
        devDeps['bootstrap'] = '^5.3.0';
        devDeps['@vitejs/plugin-vue'] = '^5.2.0';
      case UiKitKind.laravelUiReact:
        deps['react'] = '^19.0.0';
        deps['react-dom'] = '^19.0.0';
        devDeps['bootstrap'] = '^5.3.0';
        devDeps['@vitejs/plugin-react'] = '^4.3.0';
      case UiKitKind.breezeBlade:
      case UiKitKind.breezeLivewire:
      case UiKitKind.jetstreamLivewire:
      case UiKitKind.starterLivewire:
        devDeps['tailwindcss'] = '^4.0.0';
        devDeps['@tailwindcss/vite'] = '^4.0.0';
      case UiKitKind.breezeReact:
      case UiKitKind.starterReact:
        deps['react'] = '^19.0.0';
        deps['react-dom'] = '^19.0.0';
        deps['@inertiajs/react'] = '^2.0.0';
        deps['lucide-react'] = '^0.475.0';
        devDeps['tailwindcss'] = '^4.0.0';
        devDeps['@tailwindcss/vite'] = '^4.0.0';
        devDeps['@vitejs/plugin-react'] = '^4.3.0';
        devDeps['typescript'] = '^5.7.0';
      case UiKitKind.breezeVue:
      case UiKitKind.jetstreamInertia:
      case UiKitKind.starterVue:
        deps['vue'] = '^3.5.0';
        deps['@inertiajs/vue3'] = '^2.0.0';
        deps['reka-ui'] = '^2.0.0';
        deps['lucide-vue-next'] = '^0.475.0';
        devDeps['tailwindcss'] = '^4.0.0';
        devDeps['@tailwindcss/vite'] = '^4.0.0';
        devDeps['@vitejs/plugin-vue'] = '^5.2.0';
        devDeps['typescript'] = '^5.7.0';
      case UiKitKind.starterSvelte:
        deps['svelte'] = '^5.0.0';
        deps['@inertiajs/svelte'] = '^2.0.0';
        devDeps['tailwindcss'] = '^4.0.0';
        devDeps['@tailwindcss/vite'] = '^4.0.0';
        devDeps['@sveltejs/vite-plugin-svelte'] = '^5.0.0';
        devDeps['typescript'] = '^5.7.0';
      case UiKitKind.breezeApi:
      case UiKitKind.flutter:
        break;
    }

    return const JsonEncoder.withIndent('  ').convert({
      'private': true,
      'type': 'module',
      'scripts': {
        'dev': 'vite',
        'build': 'vite build',
      },
      if (deps.isNotEmpty) 'dependencies': deps,
      'devDependencies': devDeps,
    });
  }

  static const String _tailwindV4Css = '''@import "tailwindcss";

@theme {
  --font-sans: "Instrument Sans", ui-sans-serif, system-ui, sans-serif;
}
''';

  static const String _bootstrapScss = '''@import 'bootstrap/scss/bootstrap';
''';

  static const String _inertiaRootBladeTemplate = '''<!DOCTYPE html>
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

  static String _bladeLayoutTemplate(String title) => '''<!DOCTYPE html>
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

  static String _bladeDashboardTemplate(String heading) => '''@extends('layouts.app')
@section('content')
  <h1 class="text-2xl font-semibold mb-4">$heading</h1>
  <p>You are logged in!</p>
@endsection
''';

  static String _bladeLoginTemplate(String action) => '''@extends('layouts.guest')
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

  static String _bladeRegisterTemplate() => '''@extends('layouts.guest')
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

  static String _bladeSimplePage(String heading) => '''@extends('layouts.app')
@section('content')
  <h1 class="text-2xl font-semibold mb-4">$heading</h1>
@endsection
''';

  static String _inertiaEntrypoint(String ext) {
    if (ext == 'tsx') {
      return '''import '../css/app.css';
import { createInertiaApp } from '@inertiajs/react';
import { createRoot } from 'react-dom/client';

createInertiaApp({
  resolve: (name) => import(`./pages/\${name}.tsx`),
  setup({ el, App, props }) {
    createRoot(el).render(<App {...props} />);
  },
});
''';
    }
    if (ext == 'svelte') {
      return '''import '../css/app.css';
import { createInertiaApp } from '@inertiajs/svelte';
import { mount } from 'svelte';

createInertiaApp({
  resolve: (name) => import(`./pages/\${name}.svelte`),
  setup({ el, App, props }) {
    mount(App, { target: el, props });
  },
});
''';
    }
    return '''import '../css/app.css';
import { createInertiaApp } from '@inertiajs/vue3';
import { createApp, h } from 'vue';

createInertiaApp({
  resolve: (name) => import(`./pages/\${name}.vue`),
  setup({ el, App, props, plugin }) {
    createApp({ render: () => h(App, props) }).use(plugin).mount(el);
  },
});
''';
  }

  static String _inertiaPageStub(String ext, String name) {
    if (ext == 'tsx') {
      return '''import { Head } from '@inertiajs/react';

export default function $name(props: Record<string, unknown>) {
  return (
    <div className="p-6">
      <Head title="$name" />
      <h1 className="text-2xl font-semibold">$name</h1>
    </div>
  );
}
''';
    }
    if (ext == 'svelte') {
      return '''<script lang="ts">
  let props = \$props();
</script>

<div class="p-6">
  <h1 class="text-2xl font-semibold">$name</h1>
</div>
''';
    }
    return '''<script setup lang="ts">
import { Head } from '@inertiajs/vue3';
</script>

<template>
  <Head title="$name" />
  <div class="p-6">
    <h1 class="text-2xl font-semibold">$name</h1>
  </div>
</template>
''';
  }

  static const String _shadcnButtonTsx = '''import * as React from 'react';

export function Button({ children, ...props }: React.ButtonHTMLAttributes<HTMLButtonElement>) {
  return (
    <button
      className="inline-flex items-center justify-center rounded-md bg-zinc-900 px-4 py-2 text-sm font-medium text-white"
      {...props}
    >
      {children}
    </button>
  );
}
''';

  static const String _reactAppLayoutTsx = '''import * as React from 'react';

export default function AppLayout({ children }: { children: React.ReactNode }) {
  return <div className="min-h-screen bg-background">{children}</div>;
}
''';

  static const String _shadcnVueButton = '''<template>
  <button class="inline-flex items-center justify-center rounded-md bg-zinc-900 px-4 py-2 text-sm font-medium text-white">
    <slot />
  </button>
</template>
''';

  static const String _vueAppLayout = '''<template>
  <div class="min-h-screen bg-background"><slot /></div>
</template>
''';

  static const String _svelteAppLayout = '''<script lang="ts">
  let { children } = \$props();
</script>

<div class="min-h-screen bg-background">{@render children?.()}</div>
''';

  static const String _vueExampleComponent = '''<template>
  <div class="card"><div class="card-body">Example Vue Component</div></div>
</template>
''';

  static const String _reactExampleComponent = '''import React from 'react';

export default function Example() {
  return <div className="card"><div className="card-body">Example React Component</div></div>;
}
''';

  static const String _flutterAppPubspec = '''name: laravel_flutter_app
description: End-to-end Flutter application powered by Laravel Dart.
version: 0.1.0
publish_to: none

environment:
  sdk: ^3.10.0

dependencies:
  flutter:
    sdk: flutter
  laravel_dart_flutter:
    path: ../lib/ui_kits/flutter
''';

  static String _flutterBackendConfig({
    required String baseUrl,
    required String reverbHost,
    required int reverbPort,
    required String reverbAppKey,
  }) =>
      '''class BackendConfig {
  BackendConfig._();

  static const String baseUrl = '$baseUrl';
  static const String reverbHost = '$reverbHost';
  static const int reverbPort = $reverbPort;
  static const String reverbAppKey = '$reverbAppKey';
}
''';

  static const String _flutterMainDart = '''import 'package:flutter/material.dart';
import 'package:laravel_dart_flutter/laravel_dart_flutter.dart';

import 'config/backend.dart';

void main() {
  runApp(
    const LaravelApp(
      title: 'Laravel Dart',
      baseUrl: BackendConfig.baseUrl,
      reverbHost: BackendConfig.reverbHost,
      reverbPort: BackendConfig.reverbPort,
      reverbAppKey: BackendConfig.reverbAppKey,
    ),
  );
}
''';
}

/// Register UI Kit Artisan CLI commands (`ui:install`, `breeze:install`, `jetstream:install`, `flutter:install`, `ui`).
void registerUiKitCommands(Application app) {
  app.artisan.register(_UiInstallCommand(app));
  app.artisan.register(_BreezeInstallCommand(app));
  app.artisan.register(_JetstreamInstallCommand(app));
  app.artisan.register(_FlutterInstallCommand(app));
  app.artisan.register(_LegacyUiCommand(app));
}

class _UiInstallCommand extends Command {
  final Application application;
  _UiInstallCommand(this.application);

  @override
  String get signature =>
      'ui:install {kit?} {--teams} {--api} {--workos} {--force}';
  @override
  String get description =>
      'Install any Laravel Starter Kit, Breeze, Jetstream, or laravel/ui preset';

  @override
  int handle() {
    final raw = argument('kit') ?? 'starter:react';
    final kind = UiKitKind.parse(raw);
    final written = UiKitScaffolder(application).install(
      kind,
      teams: option('teams') == true,
      api: option('api') == true,
      workos: option('workos') == true,
      force: option('force') == true,
    );
    info('Installed [${kind.id}] (${kind.label}) — ${written.length} file(s) written.');
    return 0;
  }
}

class _BreezeInstallCommand extends Command {
  final Application application;
  _BreezeInstallCommand(this.application);

  @override
  String get signature => 'breeze:install {stack?} {--force}';
  @override
  String get description => 'Install Laravel Breeze scaffolding (blade, livewire, react, vue, api)';

  @override
  int handle() {
    final stack = (argument('stack') ?? 'blade').toLowerCase();
    final kind = UiKitKind.parse('breeze:$stack');
    final written = UiKitScaffolder(application).install(
      kind,
      force: option('force') == true,
    );
    info('Breeze [${kind.id}] installed (${written.length} file(s) written).');
    return 0;
  }
}

class _JetstreamInstallCommand extends Command {
  final Application application;
  _JetstreamInstallCommand(this.application);

  @override
  String get signature => 'jetstream:install {stack?} {--teams} {--api} {--force}';
  @override
  String get description => 'Install Laravel Jetstream scaffolding (livewire, inertia)';

  @override
  int handle() {
    final stack = (argument('stack') ?? 'livewire').toLowerCase();
    final kind = UiKitKind.parse('jetstream:$stack');
    final written = UiKitScaffolder(application).install(
      kind,
      teams: option('teams') == true,
      api: option('api') == true,
      force: option('force') == true,
    );
    info('Jetstream [${kind.id}] installed (${written.length} file(s) written).');
    return 0;
  }
}

class _FlutterInstallCommand extends Command {
  final Application application;
  _FlutterInstallCommand(this.application);

  @override
  String get signature => 'flutter:install {--teams} {--force}';
  @override
  String get description =>
      'Install Flutter end-to-end UI Kit app scaffolding connected to Laravel Dart';

  @override
  int handle() {
    final written = UiKitScaffolder(application).install(
      UiKitKind.flutter,
      teams: option('teams') == true,
      force: option('force') == true,
    );
    info('Flutter UI Kit installed (${written.length} file(s) written).');
    return 0;
  }
}

class _LegacyUiCommand extends Command {
  final Application application;
  _LegacyUiCommand(this.application);

  @override
  String get signature => 'ui {type?} {--auth} {--force}';
  @override
  String get description => 'Swap the front-end scaffolding (laravel/ui: bootstrap, vue, react)';

  @override
  int handle() {
    final type = (argument('type') ?? 'bootstrap').toLowerCase();
    final kind = UiKitKind.parse('ui:$type');
    final written = UiKitScaffolder(application).install(
      kind,
      force: option('force') == true,
    );
    info('Laravel UI [${kind.id}] installed (${written.length} file(s) written).');
    return 0;
  }
}
