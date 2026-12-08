<script setup>
import { useI18n } from 'dashboard/composables/useI18n';

const props = defineProps({
  filters: { type: Object, required: true },
});

const emit = defineEmits(['update:filters']);

const { t } = useI18n();

const ranges = [
  { value: 7, label: t('CONVERSATION_MONITORS.CHART.RANGE_7') },
  { value: 15, label: t('CONVERSATION_MONITORS.CHART.RANGE_15') },
  { value: 30, label: t('CONVERSATION_MONITORS.CHART.RANGE_30') },
];

const intervals = [
  { value: 'hour', label: t('CONVERSATION_MONITORS.CHART.INTERVAL_HOUR') },
  { value: 'six_hours', label: t('CONVERSATION_MONITORS.CHART.INTERVAL_6H') },
  { value: 'day', label: t('CONVERSATION_MONITORS.CHART.INTERVAL_DAY') },
];

const update = patch => emit('update:filters', { ...props.filters, ...patch });

const optionClass = selected =>
  selected
    ? 'bg-woot-500 text-white shadow-sm'
    : 'text-slate-600 hover:text-slate-800 dark:text-slate-300 dark:hover:text-slate-100';
</script>

<template>
  <div class="flex flex-wrap items-end gap-3">
    <div>
      <p class="mb-1 text-xs font-medium text-slate-500">
        {{ $t('CONVERSATION_MONITORS.CHART.RANGE') }}
      </p>
      <div
        class="inline-flex flex-wrap items-center gap-0.5 rounded-lg border border-slate-200 bg-slate-50 p-0.5 dark:border-slate-700 dark:bg-slate-800"
        role="group"
        :aria-label="$t('CONVERSATION_MONITORS.CHART.RANGE')"
      >
        <button
          v-for="item in ranges"
          :key="item.value"
          type="button"
          class="whitespace-nowrap rounded-md px-2.5 py-1.5 text-xs font-medium transition-colors"
          :class="optionClass(filters.range === item.value)"
          :aria-pressed="filters.range === item.value"
          @click="update({ range: item.value })"
        >
          {{ item.label }}
        </button>
      </div>
    </div>
    <div>
      <p class="mb-1 text-xs font-medium text-slate-500">
        {{ $t('CONVERSATION_MONITORS.CHART.GROUP') }}
      </p>
      <div
        class="inline-flex flex-wrap items-center gap-0.5 rounded-lg border border-slate-200 bg-slate-50 p-0.5 dark:border-slate-700 dark:bg-slate-800"
        role="group"
        :aria-label="$t('CONVERSATION_MONITORS.CHART.GROUP')"
      >
        <button
          v-for="item in intervals"
          :key="item.value"
          type="button"
          class="whitespace-nowrap rounded-md px-2.5 py-1.5 text-xs font-medium transition-colors"
          :class="optionClass(filters.interval === item.value)"
          :aria-pressed="filters.interval === item.value"
          @click="update({ interval: item.value })"
        >
          {{ item.label }}
        </button>
      </div>
    </div>
  </div>
</template>
