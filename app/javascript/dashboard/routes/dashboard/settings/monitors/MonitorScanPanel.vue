<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useAlert } from 'dashboard/composables';
import { useI18n } from 'dashboard/composables/useI18n';
import ConversationMonitorsAPI from 'dashboard/api/conversationMonitors';

const props = defineProps({
  monitorId: {
    type: [String, Number],
    required: true,
  },
  lastScan: {
    type: Object,
    default: null,
  },
  embedded: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['completed']);
const { t } = useI18n();

const since = ref('');
const until = ref('');
const conversationStatus = ref('resolved');
const maxConversations = ref(100);
const estimating = ref(false);
const starting = ref(false);
const estimate = ref(null);
const scan = ref(null);
let pollTimer = null;

const statusOptions = computed(() => [
  { id: 'resolved', name: t('CONVERSATION_MONITORS.SCAN.STATUS_RESOLVED') },
  { id: 'open', name: t('CONVERSATION_MONITORS.SCAN.STATUS_OPEN') },
  { id: 'pending', name: t('CONVERSATION_MONITORS.SCAN.STATUS_PENDING') },
  { id: 'snoozed', name: t('CONVERSATION_MONITORS.SCAN.STATUS_SNOOZED') },
]);

const scanParams = () => ({
  since: since.value || undefined,
  until: until.value || undefined,
  conversation_status: conversationStatus.value,
  max_conversations: Number(maxConversations.value) || 100,
});

const isBusy = computed(() => {
  const current = scan.value;
  return current && (current.status === 'queued' || current.status === 'running');
});

const clearPoll = () => {
  if (pollTimer) {
    clearInterval(pollTimer);
    pollTimer = null;
  }
};

const pollScan = async () => {
  if (!scan.value || !scan.value.id) return;
  try {
    const { data } = await ConversationMonitorsAPI.showScan(
      props.monitorId,
      scan.value.id
    );
    scan.value = data;
    if (data.status === 'completed' || data.status === 'failed') {
      clearPoll();
      if (data.status === 'completed') emit('completed');
    }
  } catch (_error) {
    clearPoll();
  }
};

const startPoll = () => {
  clearPoll();
  pollTimer = setInterval(pollScan, 2000);
};

watch(
  () => props.lastScan,
  value => {
    if (value && !scan.value) scan.value = value;
  },
  { immediate: true }
);

onBeforeUnmount(clearPoll);

const runEstimate = async () => {
  estimating.value = true;
  try {
    const { data } = await ConversationMonitorsAPI.scanEstimate(
      props.monitorId,
      scanParams()
    );
    estimate.value = data;
  } catch (_error) {
    useAlert(t('CONVERSATION_MONITORS.SCAN.ESTIMATE_ERROR'));
  } finally {
    estimating.value = false;
  }
};

const startScan = async () => {
  starting.value = true;
  try {
    const { data } = await ConversationMonitorsAPI.createScan(
      props.monitorId,
      scanParams()
    );
    scan.value = data;
    startPoll();
    useAlert(t('CONVERSATION_MONITORS.SCAN.STARTED'));
  } catch (_error) {
    useAlert(t('CONVERSATION_MONITORS.SCAN.START_ERROR'));
  } finally {
    starting.value = false;
  }
};
</script>

<template>
  <component
    :is="embedded ? 'div' : 'section'"
    :class="
      embedded
        ? 'flex w-full flex-col gap-4'
        : 'rounded-xl border border-slate-75 bg-white p-5 dark:border-slate-700 dark:bg-slate-900'
    "
  >
    <template v-if="!embedded">
      <h2 class="m-0 text-base font-semibold text-slate-900 dark:text-slate-25">
        {{ $t('CONVERSATION_MONITORS.SCAN.TITLE') }}
      </h2>
      <p class="mb-0 text-sm text-slate-600 dark:text-slate-300">
        {{ $t('CONVERSATION_MONITORS.SCAN.HELP') }}
      </p>
    </template>
    <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
      <woot-input
        v-model="since"
        type="date"
        class="w-full"
        :label="$t('CONVERSATION_MONITORS.SCAN.SINCE')"
      />
      <woot-input
        v-model="until"
        type="date"
        class="w-full"
        :label="$t('CONVERSATION_MONITORS.SCAN.UNTIL')"
      />
      <label class="w-full">
        {{ $t('CONVERSATION_MONITORS.SCAN.STATUS') }}
        <select v-model="conversationStatus">
          <option v-for="option in statusOptions" :key="option.id" :value="option.id">
            {{ option.name }}
          </option>
        </select>
      </label>
      <woot-input
        v-model="maxConversations"
        type="number"
        class="w-full"
        :label="$t('CONVERSATION_MONITORS.SCAN.LIMIT')"
      />
    </div>
    <div class="flex flex-wrap gap-2">
      <woot-button
        type="button"
        variant="smooth"
        color-scheme="secondary"
        :is-loading="estimating"
        @click="runEstimate"
      >
        {{ $t('CONVERSATION_MONITORS.SCAN.ESTIMATE') }}
      </woot-button>
      <woot-button
        type="button"
        :is-loading="starting"
        :is-disabled="isBusy"
        @click="startScan"
      >
        {{ $t('CONVERSATION_MONITORS.SCAN.RUN') }}
      </woot-button>
    </div>
    <p v-if="estimate" class="mb-0 mt-3 text-sm text-slate-700 dark:text-slate-200">
      {{
        $t('CONVERSATION_MONITORS.SCAN.ESTIMATE_RESULT', {
          count: estimate.eligible_count,
          credits: estimate.estimated_credits,
          remaining:
            estimate.remaining_credits === null ||
            estimate.remaining_credits === undefined
              ? t('CONVERSATION_MONITORS.SCAN.UNLIMITED')
              : estimate.remaining_credits,
        })
      }}
    </p>
    <p v-if="scan" class="mb-0 mt-2 text-sm text-slate-600 dark:text-slate-300">
      {{
        $t('CONVERSATION_MONITORS.SCAN.PROGRESS', {
          status: $t(
            `CONVERSATION_MONITORS.SCAN.STATES.${(scan.status || 'queued').toUpperCase()}`
          ),
          processed: scan.processed_count || 0,
          matched: scan.matched_count || 0,
          credits: scan.credits_charged || 0,
        })
      }}
    </p>
    <p
      v-if="scan && scan.status === 'failed' && scan.error_message"
      class="mb-0 mt-2 text-sm text-red-600 dark:text-red-300"
    >
      {{ scan.error_message }}
    </p>
  </component>
</template>
