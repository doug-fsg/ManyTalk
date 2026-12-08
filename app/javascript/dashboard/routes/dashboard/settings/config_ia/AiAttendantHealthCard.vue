<script setup>
import { computed } from 'vue';
import { useI18n } from 'dashboard/composables/useI18n';
import { frontendURL } from 'dashboard/helper/URLHelper';
import { useRoute } from 'dashboard/composables/route';

const props = defineProps({
  health: {
    type: Object,
    required: true,
  },
});

const { t } = useI18n();
const route = useRoute();

const totals = computed(() => props.health.totals || {});
const recent = computed(() => props.health.recent || []);

const countFor = status => Number(totals.value[status] || 0);

const conversationPath = run => {
  if (!run.display_id) return null;
  return frontendURL(
    `accounts/${route.params.accountId}/conversations/${run.display_id}`
  );
};

const statusLabel = status =>
  t(`AI_ATTENDANT.HEALTH.STATUS.${status || 'skipped'}`);
</script>

<template>
  <div
    class="w-full p-4 mb-4 rounded-xl border border-slate-100 dark:border-slate-700/50 bg-white dark:bg-slate-900"
  >
    <h2 class="mb-1 text-base font-semibold text-slate-900 dark:text-slate-25">
      {{ $t('AI_ATTENDANT.HEALTH.TITLE') }}
    </h2>
    <p class="text-xs text-slate-500 dark:text-slate-400 m-0 mb-4">
      {{ $t('AI_ATTENDANT.HEALTH.SUBTITLE') }}
    </p>

    <div class="grid grid-cols-2 sm:grid-cols-4 gap-3 mb-4">
      <div
        v-for="status in ['success', 'handoff', 'error', 'skipped']"
        :key="status"
        class="rounded-lg border border-slate-100 dark:border-slate-700/50 px-3 py-2.5"
      >
        <p class="text-[0.65rem] uppercase tracking-wide text-slate-500 m-0 mb-1">
          {{ statusLabel(status) }}
        </p>
        <p class="text-lg font-semibold text-slate-900 dark:text-slate-100 m-0">
          {{ countFor(status) }}
        </p>
      </div>
    </div>

    <p
      v-if="!recent.length"
      class="text-sm text-slate-500 dark:text-slate-400 m-0"
    >
      {{ $t('AI_ATTENDANT.HEALTH.EMPTY') }}
    </p>
    <div
      v-else
      class="overflow-hidden rounded-xl border border-slate-75 dark:border-slate-700/50"
    >
      <table class="min-w-full divide-y divide-slate-75 dark:divide-slate-700">
        <thead class="bg-slate-25 dark:bg-slate-800/50">
          <tr>
            <th class="py-2.5 ltr:pl-4 rtl:pr-4 text-left text-xs font-semibold uppercase text-slate-600 dark:text-slate-400">
              {{ $t('AI_ATTENDANT.HEALTH.WHEN') }}
            </th>
            <th class="py-2.5 text-left text-xs font-semibold uppercase text-slate-600 dark:text-slate-400">
              {{ $t('AI_ATTENDANT.HEALTH.RESULT') }}
            </th>
            <th class="py-2.5 ltr:pr-4 rtl:pl-4 text-right text-xs font-semibold uppercase text-slate-600 dark:text-slate-400">
              {{ $t('AI_ATTENDANT.HEALTH.CONVERSATION') }}
            </th>
          </tr>
        </thead>
        <tbody class="divide-y divide-slate-50 dark:divide-slate-800 bg-white dark:bg-slate-900">
          <tr v-for="run in recent" :key="run.id">
            <td class="py-2.5 ltr:pl-4 rtl:pr-4 text-sm text-slate-700 dark:text-slate-300">
              {{ new Date(run.created_at).toLocaleString() }}
            </td>
            <td class="py-2.5 text-sm text-slate-800 dark:text-slate-100">
              {{ statusLabel(run.status) }}
              <span
                v-if="run.skip_reason"
                class="text-slate-500 dark:text-slate-400"
              >
                · {{ run.skip_reason }}
              </span>
            </td>
            <td class="py-2.5 ltr:pr-4 rtl:pl-4 text-right text-sm">
              <router-link
                v-if="conversationPath(run)"
                :to="conversationPath(run)"
                class="text-woot-600 dark:text-woot-300"
              >
                #{{ run.display_id }}
              </router-link>
              <span v-else class="text-slate-400">—</span>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
</template>
