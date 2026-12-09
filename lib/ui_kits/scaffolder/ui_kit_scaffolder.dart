import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../illuminate/foundation/foundation.dart';
import '../kits/ui_kit_kind.dart';
import 'package_json_templates.dart';
import 'templates/blade_templates.dart';
import 'templates/flutter_templates.dart';
import 'templates/inertia_templates.dart';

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

    if (kit.usesHomeRoute) {
      _collectLaravelUiFiles(files, kit);
    } else if (kit.isApiOnly) {
      files['package.json'] = packageJsonForKit(kit);
    } else if (kit.isFlutter) {
      _collectFlutterFiles(files);
    } else if (kit.isInertia) {
      _collectInertiaFiles(files, kit, includeTeams: includeTeams, includeApi: includeApi);
    } else {
      _collectBladeLivewireFiles(files, kit);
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

  void _collectLaravelUiFiles(Map<String, String> files, UiKitKind kit) {
    files['resources/sass/app.scss'] = bootstrapScss;
    files['resources/views/layouts/app.blade.html'] = bladeLayoutTemplate('Laravel');
    files['resources/views/auth/login.blade.html'] = bladeLoginTemplate('/login');
    files['resources/views/auth/register.blade.html'] = bladeRegisterTemplate();
    files['resources/views/home.blade.html'] = bladeDashboardTemplate('Home');
    if (kit == UiKitKind.laravelUiVue) {
      files['resources/js/components/ExampleComponent.vue'] = vueExampleComponent;
    } else if (kit == UiKitKind.laravelUiReact) {
      files['resources/js/components/Example.jsx'] = reactExampleComponent;
    }
    files['package.json'] = packageJsonForKit(kit);
  }

  void _collectFlutterFiles(Map<String, String> files) {
    files['flutter_app/pubspec.yaml'] = flutterAppPubspec;
    files['flutter_app/lib/config/backend.dart'] = flutterBackendConfig(
      baseUrl: app.config.get<String>('app.url') ?? 'http://127.0.0.1:8000',
      reverbHost: app.config.get<String>('reverb.host') ?? '127.0.0.1',
      reverbPort: app.config.get<int>('reverb.port') ?? 8080,
      reverbAppKey: app.config.get<String>('reverb.app_key') ?? 'laravel-key',
    );
    files['flutter_app/lib/main.dart'] = flutterMainDart;
  }

  void _collectInertiaFiles(
    Map<String, String> files,
    UiKitKind kit, {
    required bool includeTeams,
    required bool includeApi,
  }) {
    files['resources/css/app.css'] = tailwindV4Css;
    files['resources/views/app.blade.html'] = inertiaRootBladeTemplate;
    final ext = (kit == UiKitKind.starterReact || kit == UiKitKind.breezeReact)
        ? 'tsx'
        : (kit == UiKitKind.starterSvelte ? 'svelte' : 'vue');

    files['resources/js/app.${ext == 'tsx' ? 'tsx' : 'ts'}'] = inertiaEntrypoint(ext);
    files['resources/js/pages/Dashboard.$ext'] = inertiaPageStub(ext, 'Dashboard');
    files['resources/js/pages/auth/Login.$ext'] = inertiaPageStub(ext, 'Login');
    files['resources/js/pages/auth/Register.$ext'] = inertiaPageStub(ext, 'Register');
    files['resources/js/pages/auth/ForgotPassword.$ext'] = inertiaPageStub(ext, 'ForgotPassword');
    files['resources/js/pages/auth/TwoFactorChallenge.$ext'] = inertiaPageStub(ext, 'TwoFactorChallenge');
    files['resources/js/pages/settings/Profile.$ext'] = inertiaPageStub(ext, 'Profile');
    files['resources/js/pages/settings/Password.$ext'] = inertiaPageStub(ext, 'Password');
    files['resources/js/pages/settings/Appearance.$ext'] = inertiaPageStub(ext, 'Appearance');
    if (kit.isStarterKit) {
      files['resources/js/pages/settings/TwoFactor.$ext'] = inertiaPageStub(ext, 'TwoFactor');
    }
    if (includeTeams) {
      files['resources/js/pages/Teams/Show.$ext'] = inertiaPageStub(ext, 'TeamSettings');
    }
    if (includeApi) {
      files['resources/js/pages/API/Index.$ext'] = inertiaPageStub(ext, 'ApiTokens');
    }
    if (ext == 'tsx') {
      files['resources/js/components/ui/button.tsx'] = shadcnButtonTsx;
      files['resources/js/layouts/app-layout.tsx'] = reactAppLayoutTsx;
    } else if (ext == 'vue') {
      files['resources/js/components/ui/Button.vue'] = shadcnVueButton;
      files['resources/js/layouts/AppLayout.vue'] = vueAppLayout;
    } else {
      files['resources/js/layouts/AppLayout.svelte'] = svelteAppLayout;
    }
    files['package.json'] = packageJsonForKit(kit);
  }

  void _collectBladeLivewireFiles(Map<String, String> files, UiKitKind kit) {
    files['resources/css/app.css'] = tailwindV4Css;
    files['resources/views/layouts/app.blade.html'] = bladeLayoutTemplate('Dashboard');
    files['resources/views/layouts/guest.blade.html'] = bladeLayoutTemplate('Auth');
    files['resources/views/dashboard.blade.html'] = bladeDashboardTemplate('Dashboard');
    files['resources/views/auth/login.blade.html'] = bladeLoginTemplate('/login');
    files['resources/views/auth/register.blade.html'] = bladeRegisterTemplate();
    files['resources/views/auth/forgot-password.blade.html'] = bladeSimplePage('Forgot Password');
    files['resources/views/auth/two-factor-challenge.blade.html'] =
        bladeSimplePage('Two-Factor Challenge');
    files['resources/views/auth/verify-email.blade.html'] = bladeSimplePage('Verify Email');
    files['resources/views/settings/profile.blade.html'] = bladeSimplePage('Profile Settings');
    files['resources/views/settings/password.blade.html'] = bladeSimplePage('Password Settings');
    files['resources/views/settings/appearance.blade.html'] =
        bladeSimplePage('Appearance Settings');
    if (kit.isStarterKit || kit.isJetstream) {
      files['resources/views/settings/two-factor.blade.html'] =
          bladeSimplePage('Two-Factor Authentication');
    }
    if (kit.isStarterKit) {
      files['resources/views/flux/button.blade.html'] = fluxButtonBladeTemplate;
    }
    files['package.json'] = packageJsonForKit(kit);
  }
}
