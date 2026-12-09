/// All official Laravel UI Kits & Starter Kits supported by Laravel Dart.
enum UiKitKind {
  laravelUiBootstrap('ui:bootstrap', 'laravel/ui', 'Bootstrap 5 + Blade Auth'),
  laravelUiVue('ui:vue', 'laravel/ui', 'Vue 3 + Bootstrap Auth'),
  laravelUiReact('ui:react', 'laravel/ui', 'React + Bootstrap Auth'),
  breezeBlade('breeze:blade', 'laravel/breeze', 'Blade + Alpine.js + Tailwind'),
  breezeLivewire('breeze:livewire', 'laravel/breeze', 'Livewire Volt + Tailwind'),
  breezeReact('breeze:react', 'laravel/breeze', 'Inertia + React + Tailwind'),
  breezeVue('breeze:vue', 'laravel/breeze', 'Inertia + Vue + Tailwind'),
  breezeApi('breeze:api', 'laravel/breeze', 'Headless API Auth (Sanctum/Bearer)'),
  jetstreamLivewire('jetstream:livewire', 'laravel/jetstream', 'Livewire + Jetstream Teams/2FA/API'),
  jetstreamInertia('jetstream:inertia', 'laravel/jetstream', 'Inertia + Vue + Jetstream Teams/2FA/API'),
  starterLivewire('starter:livewire', 'laravel/livewire-starter-kit', 'Livewire + Flux UI + Tailwind v4'),
  starterReact('starter:react', 'laravel/react-starter-kit', 'Inertia v2 + React 19 + shadcn/ui + Tailwind v4'),
  starterVue('starter:vue', 'laravel/vue-starter-kit', 'Inertia v2 + Vue 3 + Reka UI + Tailwind v4'),
  starterSvelte('starter:svelte', 'laravel/svelte-starter-kit', 'Inertia v2 + Svelte 5 + Tailwind v4'),
  flutter('flutter', 'laravel/flutter-starter-kit', 'Flutter + Material 3 + Reverb + Bearer Auth');

  final String id;
  final String package;
  final String label;

  const UiKitKind(this.id, this.package, this.label);

  bool get isInertia =>
      this == breezeReact ||
      this == breezeVue ||
      this == jetstreamInertia ||
      this == starterReact ||
      this == starterVue ||
      this == starterSvelte;

  bool get isLivewire =>
      this == breezeLivewire ||
      this == jetstreamLivewire ||
      this == starterLivewire;

  bool get isApiOnly => this == breezeApi;

  bool get isFlutter => this == flutter;

  bool get isJetstream =>
      this == jetstreamLivewire || this == jetstreamInertia;

  bool get isStarterKit =>
      this == starterLivewire ||
      this == starterReact ||
      this == starterVue ||
      this == starterSvelte;

  bool get usesHomeRoute =>
      this == laravelUiBootstrap ||
      this == laravelUiVue ||
      this == laravelUiReact;

  String get dashboardPath => usesHomeRoute ? '/home' : '/dashboard';

  /// Parse kit identifiers like `starter:react`, `breeze:blade`, `jetstream:livewire`, `ui:bootstrap`, etc.
  static UiKitKind parse(String input) {
    final normalized = input.trim().toLowerCase().replaceAll('_', ':');
    for (final k in values) {
      if (k.id == normalized || k.name.toLowerCase() == normalized) return k;
    }
    switch (normalized) {
      case 'livewire':
      case 'flux':
        return starterLivewire;
      case 'react':
        return starterReact;
      case 'vue':
        return starterVue;
      case 'svelte':
        return starterSvelte;
      case 'blade':
      case 'breeze':
        return breezeBlade;
      case 'api':
        return breezeApi;
      case 'flutter':
      case 'starter:flutter':
        return flutter;
      case 'jetstream':
        return jetstreamLivewire;
      case 'bootstrap':
      case 'ui':
        return laravelUiBootstrap;
      default:
        throw ArgumentError(
          'Unknown UI kit [$input]. Supported: ${values.map((e) => e.id).join(', ')}',
        );
    }
  }
}
