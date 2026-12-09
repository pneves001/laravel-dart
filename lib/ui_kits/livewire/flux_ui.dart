import 'dart:convert';

/// Flux UI / Blade-compatible component helpers for Laravel's Livewire Starter Kit.
class FluxUi {
  FluxUi._();
  static const HtmlEscape _html = HtmlEscape(HtmlEscapeMode.element);
  static const HtmlEscape _attr = HtmlEscape(HtmlEscapeMode.attribute);

  static String heading(String text, {int level = 1}) {
    final tag = 'h${level.clamp(1, 6)}';
    final size = level == 1 ? 'text-2xl font-semibold' : 'text-lg font-medium';
    return '<$tag class="$size text-zinc-900 dark:text-zinc-100">${_html.convert(text)}</$tag>';
  }

  static String text(String content, {String? muted}) {
    final cls = muted == 'true'
        ? 'text-sm text-zinc-500 dark:text-zinc-400'
        : 'text-sm text-zinc-700 dark:text-zinc-200';
    return '<p class="$cls">${_html.convert(content)}</p>';
  }

  static String button(
    String label, {
    String variant = 'primary',
    String type = 'button',
    String? wireClick,
  }) {
    final cls = variant == 'danger'
        ? 'inline-flex items-center px-4 py-2 rounded-lg bg-red-600 text-white text-sm font-medium hover:bg-red-700'
        : variant == 'ghost'
            ? 'inline-flex items-center px-4 py-2 rounded-lg border border-zinc-300 dark:border-zinc-700 text-sm font-medium'
            : 'inline-flex items-center px-4 py-2 rounded-lg bg-zinc-900 dark:bg-white text-white dark:text-zinc-900 text-sm font-medium';
    final wire = wireClick != null ? ' wire:click="${_attr.convert(wireClick)}"' : '';
    return '<button type="${_attr.convert(type)}" class="$cls"$wire>${_html.convert(label)}</button>';
  }

  static String input({
    required String name,
    String label = '',
    String type = 'text',
    String value = '',
    String? wireModel,
    bool required = false,
    String? error,
  }) {
    final buf = StringBuffer('<div class="space-y-1.5">');
    if (label.isNotEmpty) {
      buf.write(
        '<label for="${_attr.convert(name)}" class="block text-sm font-medium text-zinc-700 dark:text-zinc-200">${_html.convert(label)}</label>',
      );
    }
    final wire = wireModel != null ? ' wire:model="${_attr.convert(wireModel)}"' : '';
    final req = required ? ' required' : '';
    buf.write(
      '<input id="${_attr.convert(name)}" name="${_attr.convert(name)}" type="${_attr.convert(type)}" value="${_attr.convert(value)}" class="w-full rounded-lg border border-zinc-300 dark:border-zinc-700 bg-white dark:bg-zinc-900 px-3 py-2 text-sm"$wire$req>',
    );
    if (error != null && error.isNotEmpty) {
      buf.write('<p class="text-xs text-red-600">${_html.convert(error)}</p>');
    }
    buf.write('</div>');
    return buf.toString();
  }

  static String card(String innerHtml, {String? title}) {
    final head = title != null && title.isNotEmpty
        ? '<div class="mb-4">${heading(title, level: 2)}</div>'
        : '';
    return '<div class="rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 p-6 shadow-sm">$head$innerHtml</div>';
  }

  static String badge(String label, {String color = 'zinc'}) {
    final bg = color == 'green'
        ? 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300'
        : color == 'red'
            ? 'bg-red-100 text-red-800 dark:bg-red-900/40 dark:text-red-300'
            : 'bg-zinc-100 text-zinc-800 dark:bg-zinc-800 dark:text-zinc-200';
    return '<span class="inline-flex items-center rounded-md px-2 py-0.5 text-xs font-medium $bg">${_html.convert(label)}</span>';
  }
}
