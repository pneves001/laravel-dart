import 'dart:convert';

import '../kits/ui_kit_kind.dart';

String packageJsonForKit(UiKitKind kit) {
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
