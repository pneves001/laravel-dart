String inertiaEntrypoint(String ext) {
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

String inertiaPageStub(String ext, String name) {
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

const String shadcnButtonTsx = '''import * as React from 'react';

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

const String reactAppLayoutTsx = '''import * as React from 'react';

export default function AppLayout({ children }: { children: React.ReactNode }) {
  return <div className="min-h-screen bg-background">{children}</div>;
}
''';

const String shadcnVueButton = '''<template>
  <button class="inline-flex items-center justify-center rounded-md bg-zinc-900 px-4 py-2 text-sm font-medium text-white">
    <slot />
  </button>
</template>
''';

const String vueAppLayout = '''<template>
  <div class="min-h-screen bg-background"><slot /></div>
</template>
''';

const String svelteAppLayout = '''<script lang="ts">
  let { children } = \$props();
</script>

<div class="min-h-screen bg-background">{@render children?.()}</div>
''';

const String vueExampleComponent = '''<template>
  <div class="card"><div class="card-body">Example Vue Component</div></div>
</template>
''';

const String reactExampleComponent = '''import React from 'react';

export default function Example() {
  return <div className="card"><div className="card-body">Example React Component</div></div>;
}
''';
