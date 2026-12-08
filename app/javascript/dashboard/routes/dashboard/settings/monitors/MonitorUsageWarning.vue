<script setup>
import { computed } from 'vue';
import { useI18n } from 'dashboard/composables/useI18n';

const props = defineProps({
  usage: {
    type: Object,
    default: null,
  },
});

const { t } = useI18n();

const show = computed(
  () => props.usage && props.usage.limit_reached && props.usage.max_monitors
);
</script>

<template>
  <p
    v-if="show"
    role="status"
    class="mb-4 rounded-lg border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900 dark:border-amber-900/50 dark:bg-amber-900/20 dark:text-amber-100"
  >
    {{
      $t('CONVERSATION_MONITORS.USAGE_LIMIT', {
        count: usage.active_count,
        max: usage.max_monitors,
      })
    }}
  </p>
</template>