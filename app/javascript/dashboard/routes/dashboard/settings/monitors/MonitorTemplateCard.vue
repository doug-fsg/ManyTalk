<script setup>
defineProps({
  template: { type: Object, required: true },
  featured: { type: Boolean, default: false },
});

defineEmits(['use']);
</script>

<template>
  <article
    class="flex h-full flex-col gap-2.5 rounded-xl border p-4 dark:border-slate-700"
    :class="
      featured
        ? 'border-woot-300 bg-woot-25/40 dark:border-woot-700 dark:bg-woot-900/20'
        : 'border-slate-75'
    "
  >
    <div class="flex items-start gap-3">
      <span
        class="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg"
        :style="{
          backgroundColor: `${template.icon_color || '#3B82F6'}22`,
          color: template.icon_color || '#3B82F6',
        }"
      >
        <fluent-icon :icon="template.icon" size="16" />
      </span>
      <div class="min-w-0">
        <p class="m-0 text-sm font-normal text-slate-900 dark:text-slate-25">
          {{ template.name }}
        </p>
        <p class="mb-0 mt-0.5 text-xs font-normal text-slate-500">
          {{ template.audience }}
        </p>
      </div>
    </div>
    <p class="mb-0 flex-1 text-sm font-normal leading-relaxed text-slate-600 dark:text-slate-300">
      {{ template.summary }}
    </p>
    <woot-button
      size="small"
      variant="smooth"
      color-scheme="secondary"
      class="mt-auto self-start"
      @click="$emit('use', template)"
    >
      {{ $t('CONVERSATION_MONITORS.TEMPLATES.USE') }}
    </woot-button>
  </article>
</template>