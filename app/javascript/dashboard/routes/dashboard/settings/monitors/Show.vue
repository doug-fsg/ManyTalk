<script setup>
import { computed, getCurrentInstance, onActivated, ref, watch } from 'vue';
import { useAlert } from 'dashboard/composables';
import { useI18n } from 'dashboard/composables/useI18n';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import ConversationMonitorsAPI from 'dashboard/api/conversationMonitors';
import MonitorActionDialog from './MonitorActionDialog.vue';
import MonitorBarChart from './MonitorBarChart.vue';
import MonitorChartFilters from './MonitorChartFilters.vue';
import MonitorDrilldown from './MonitorDrilldown.vue';
import MonitorScanModal from './MonitorScanModal.vue';
import MonitorUsageWarning from './MonitorUsageWarning.vue';
import { DAY_IN_SECONDS } from './constants';
import { useMonitorRefresh } from './useMonitorRefresh';

const { proxy } = getCurrentInstance();
const { t } = useI18n();
const { run, abort, isPending } = useAbortableRequest();

const filters = ref({ range: 7, interval: 'day' });
const collectionEndsAt = ref(null);
const result = ref(null);
const displayedParams = ref(null);
const drilldown = ref(null);
const actionDialog = ref(null);
const error = ref('');
const notice = ref('');
const showScanModal = ref(false);

const monitorId = computed(() => proxy.$route.params.monitorId);

const monitor = computed(() => result.value?.monitor);
const usage = computed(() => result.value?.usage);

const headerTitle = computed(
  () => (monitor.value && monitor.value.name) || t('CONVERSATION_MONITORS.HEADER')
);

const headerDescription = computed(
  () =>
    (monitor.value && monitor.value.condition) ||
    t('CONVERSATION_MONITORS.DESCRIPTION')
);

const isPaused = computed(() => Boolean(monitor.value?.paused_at));

const statusBanner = computed(() => {
  if (!monitor.value) return '';
  if (monitor.value.paused_at) {
    return t('CONVERSATION_MONITORS.PAUSED_HELP');
  }
  const state = monitor.value.processing?.state;
  if (!state || state === 'live') return '';
  return t(`CONVERSATION_MONITORS.STATES.${state.toUpperCase()}`);
});

const timezone = computed(
  () => Intl.DateTimeFormat().resolvedOptions().timeZone
);

const requestParams = ({ range, interval }) => {
  const until = collectionEndsAt.value || Math.floor(Date.now() / 1000);
  return {
    since: until - range * DAY_IN_SECONDS,
    until,
    interval,
    timezone: timezone.value,
  };
};

const chartLabels = computed(
  () =>
    result.value?.buckets?.map(bucket =>
      new Date(bucket.start * 1000).toLocaleDateString(undefined, {
        month: 'short',
        day: 'numeric',
        ...(result.value.interval !== 'day' ? { hour: 'numeric' } : {}),
      })
    ) || []
);

const chartCounts = computed(
  () => result.value?.buckets?.map(bucket => bucket.count) || []
);

const totalCount = computed(() => result.value?.total_count ?? 0);

const lastScan = computed(() => monitor.value?.last_scan || null);

const fetchReport = async () => {
  const params = requestParams(filters.value);
  const requestedMonitor = monitorId.value;
  try {
    const response = await run(signal =>
      ConversationMonitorsAPI.timeseries(requestedMonitor, params, signal)
    );
    if (!response || requestedMonitor !== monitorId.value) return;
    const { data } = response;
    if (drilldown.value) return;
    const pausedAt = data.monitor?.paused_at || null;
    if (pausedAt !== collectionEndsAt.value) {
      collectionEndsAt.value = pausedAt;
      await fetchReport();
      return;
    }
    result.value = data;
    displayedParams.value = params;
    error.value = '';
  } catch {
    error.value = t('CONVERSATION_MONITORS.LOAD_ERROR');
  }
};

const openBucket = index => {
  const bucket = result.value?.buckets?.[index];
  if (!bucket?.count) return;
  drilldown.value = {
    bucket,
    request: {
      ...displayedParams.value,
      monitorId: monitorId.value,
      bucket_start: bucket.start,
      data_revision: result.value.data_revision,
    },
    title: headerTitle.value,
    count: bucket.count,
  };
};

const closeDrilldown = () => {
  drilldown.value = null;
  fetchReport();
};

const onResultsChanged = () => {
  drilldown.value = null;
  notice.value = t('CONVERSATION_MONITORS.RESULTS_UPDATED');
  fetchReport();
};

const openAction = action => {
  if (!monitor.value) return;
  actionDialog.value?.open(action, monitor.value);
};

const onActionSaved = action => {
  if (action === 'delete') {
    proxy.$router.push({ name: 'settings_monitors_index' });
    return;
  }
  notice.value = '';
  fetchReport();
};

const onScanCompleted = () => fetchReport();

watch(filters, fetchReport);

watch(monitorId, () => {
  abort();
  result.value = null;
  displayedParams.value = null;
  collectionEndsAt.value = null;
  drilldown.value = null;
  notice.value = '';
  error.value = '';
  fetchReport();
});

onActivated(fetchReport);
useMonitorRefresh(() => {
  if (!drilldown.value) fetchReport();
});
</script>

<template>
  <SettingsLayout
    :is-loading="isPending && !result"
    :loading-message="$t('CONVERSATION_MONITORS.LOADING')"
  >
    <template #header>
      <BaseSettingsHeader
        :title="headerTitle"
        :description="headerDescription"
        :back-button-label="$t('CONVERSATION_MONITORS.BACK')"
        :back-button-url="{ name: 'settings_monitors_index' }"
        feature-name="monitores_conversa"
      >
        <template #actions>
          <woot-button
            v-if="monitor"
            size="small"
            variant="smooth"
            color-scheme="primary"
            icon="clock"
            @click="showScanModal = true"
          >
            {{ $t('CONVERSATION_MONITORS.SCAN.OPEN') }}
          </woot-button>
          <woot-button
            v-if="monitor"
            v-tooltip.top="$t('CONVERSATION_MONITORS.EDIT')"
            size="small"
            variant="smooth"
            color-scheme="secondary"
            icon="edit"
            @click="openAction('edit')"
          />
          <woot-button
            v-if="monitor"
            v-tooltip.top="isPaused ? $t('CONVERSATION_MONITORS.RESUME') : $t('CONVERSATION_MONITORS.PAUSE')"
            size="small"
            variant="smooth"
            color-scheme="secondary"
            :icon="isPaused ? 'play-circle' : 'microphone-pause'"
            @click="openAction(isPaused ? 'resume' : 'pause')"
          />
          <woot-button
            v-if="monitor"
            v-tooltip.top="$t('CONVERSATION_MONITORS.DELETE')"
            size="small"
            variant="smooth"
            color-scheme="alert"
            icon="delete"
            @click="openAction('delete')"
          />
        </template>
      </BaseSettingsHeader>
    </template>

    <template #body>
      <div class="flex w-full flex-col gap-6">
        <MonitorUsageWarning :usage="usage" />
        <p
          v-if="statusBanner"
          class="rounded-lg border border-slate-100 bg-slate-25 px-4 py-3 text-sm text-slate-600 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-300"
        >
          {{ statusBanner }}
        </p>
        <p v-if="notice" class="text-sm text-slate-600">{{ notice }}</p>
        <p v-if="error" class="text-sm text-red-600">{{ error }}</p>

        <div
          class="rounded-xl border border-slate-75 bg-white p-5 dark:border-slate-700 dark:bg-slate-900"
        >
          <div class="flex flex-col gap-4">
            <div class="flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
              <div class="shrink-0">
                <p class="m-0 flex items-center gap-1 whitespace-nowrap text-sm font-medium text-slate-800 dark:text-slate-100">
                  <span>{{ $t('CONVERSATION_MONITORS.MATCHING_CONVERSATIONS') }}</span>
                  <fluent-icon
                    v-tooltip="$t('CONVERSATION_MONITORS.SHOW.CHART_HELP')"
                    icon="info"
                    size="14"
                    class="shrink-0 text-slate-500 dark:text-slate-400"
                  />
                </p>
                <p class="mb-0 mt-1 text-3xl font-thin text-slate-700 dark:text-slate-100">
                  {{ totalCount }}
                </p>
              </div>
              <MonitorChartFilters :filters="filters" @update:filters="filters = $event" />
            </div>
          </div>
          <MonitorBarChart
            v-if="chartLabels.length"
            class="mt-4"
            css-classes="h-56 w-full"
            :labels="chartLabels"
            :data="chartCounts"
            @bar-click="openBucket"
          />
          <p v-else class="help-text mb-0 mt-4">
            {{ $t('CONVERSATION_MONITORS.NO_MATCHES') }}
          </p>
        </div>
      </div>
    </template>

    <MonitorDrilldown
      v-if="drilldown"
      :title="drilldown.title"
      :count="drilldown.count"
      :request="drilldown.request"
      @close="closeDrilldown"
      @changed="onResultsChanged"
    />

    <MonitorScanModal
      v-if="monitor"
      :show.sync="showScanModal"
      :monitor-id="monitor.id"
      :last-scan="lastScan"
      @completed="onScanCompleted"
    />

    <MonitorActionDialog ref="actionDialog" @saved="onActionSaved" @changed="onResultsChanged" />
  </SettingsLayout>
</template>