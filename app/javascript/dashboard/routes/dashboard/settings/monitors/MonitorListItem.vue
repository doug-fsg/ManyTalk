<script setup>
import { computed } from 'vue';
import { useI18n } from 'dashboard/composables/useI18n';

const props = defineProps({
  monitor: { type: Object, required: true },
});

const emit = defineEmits(['open', 'action']);

const { t } = useI18n();

const isPaused = computed(() => props.monitor.active === false);
const statusLabel = computed(() =>
  isPaused.value
    ? t('CONVERSATION_MONITORS.STATES.PAUSED')
    : t('CONVERSATION_MONITORS.STATES.RUNNING')
);
const conversationsCount = computed(
  () => props.monitor.recent_count ?? props.monitor.matched_count ?? 0
);

const onAction = key => emit('action', key);
</script>

<template>
  <div
    class="group flex cursor-pointer items-center justify-between gap-4 border-b border-slate-75 py-4 dark:border-slate-700"
    @click="emit('open')"
  >
    <div class="flex min-w-0 items-center gap-4">
      <span
        class="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-slate-100 dark:border-slate-700"
        :style="{
          backgroundColor: `${monitor.icon_color || '#3B82F6'}22`,
          color: monitor.icon_color || '#3B82F6',
        }"
      >
        <fluent-icon :icon="monitor.icon || 'book-pulse'" size="20" />
      </span>
      <div class="min-w-0">
        <div class="flex min-w-0 items-center gap-2">
          <span class="truncate text-sm font-medium text-slate-900 dark:text-slate-25">
            {{ monitor.name }}
          </span>
          <span
            class="inline-flex items-center rounded-md px-1.5 py-0.5 text-[0.65rem] font-medium"
            :class="
              isPaused
                ? 'bg-slate-100 text-slate-600 dark:bg-slate-800 dark:text-slate-300'
                : 'bg-green-100 text-green-800 dark:bg-green-900/40 dark:text-green-200'
            "
          >
            {{ statusLabel }}
          </span>
        </div>
        <p class="mb-0 mt-0.5 truncate text-sm text-slate-500">
          {{ monitor.condition }}
        </p>
      </div>
    </div>
    <div class="flex shrink-0 items-center gap-2" @click.stop>
      <span class="hidden flex-col items-end sm:flex min-w-[4.5rem]">
        <span class="text-sm font-medium tabular-nums text-slate-900 dark:text-slate-25">
          {{
            $t('CONVERSATION_MONITORS.LIST.CONVERSATIONS_COUNT', {
              count: conversationsCount,
            })
          }}
        </span>
        <span class="text-[0.65rem] text-slate-500">
          {{ $t('CONVERSATION_MONITORS.LAST_DAYS', { count: 7 }) }}
        </span>
      </span>
      <woot-button
        v-tooltip.top="$t('CONVERSATION_MONITORS.EDIT')"
        size="tiny"
        variant="smooth"
        color-scheme="secondary"
        icon="edit"
        @click="onAction('edit')"
      />
      <woot-button
        v-tooltip.top="isPaused ? $t('CONVERSATION_MONITORS.RESUME') : $t('CONVERSATION_MONITORS.PAUSE')"
        size="tiny"
        variant="smooth"
        color-scheme="secondary"
        :icon="isPaused ? 'play-circle' : 'microphone-pause'"
        @click="onAction(isPaused ? 'resume' : 'pause')"
      />
      <woot-button
        v-tooltip.top="$t('CONVERSATION_MONITORS.DELETE')"
        size="tiny"
        variant="smooth"
        color-scheme="alert"
        icon="delete"
        @click="onAction('delete')"
      />
    </div>
  </div>
</template>