<script setup>
import { onMounted, ref } from 'vue';
import ConversationMonitorsAPI from 'dashboard/api/conversationMonitors';
import MonitorConversationCard from './MonitorConversationCard.vue';

const props = defineProps({
  title: { type: String, required: true },
  count: { type: Number, default: 0 },
  request: { type: Object, required: true },
});

const emit = defineEmits(['close', 'changed']);

const records = ref([]);
const loading = ref(true);
const loadingMore = ref(false);
const page = ref(1);
const hasMore = ref(false);
const hasError = ref(false);

const fetchPage = async ({ append } = {}) => {
  if (append) loadingMore.value = true;
  else loading.value = true;
  hasError.value = false;
  try {
    const { data } = await ConversationMonitorsAPI.conversations(
      props.request.monitorId,
      { ...props.request, page: page.value }
    );
    const payload = data.payload || [];
    records.value = append ? [...records.value, ...payload] : payload;
    const meta = data.meta || {};
    const total = meta.total_count || 0;
    hasMore.value = records.value.length < total;
  } catch (error) {
    if (error?.response?.status === 409) emit('changed');
    hasError.value = true;
  } finally {
    loading.value = false;
    loadingMore.value = false;
  }
};

const loadMore = () => {
  page.value += 1;
  fetchPage({ append: true });
};

const visible = ref(true);
const onClose = () => {
  visible.value = false;
  emit('close');
};

const recordKey = record => {
  const contactId =
    record.contact && record.contact.id != null ? record.contact.id : 'none';
  return `${record.conversation.id}-${contactId}`;
};

onMounted(() => {
  page.value = 1;
  fetchPage();
});
</script>

<template>
  <woot-modal :show.sync="visible" size="medium" :on-close="onClose">
    <woot-modal-header :header-title="title" />
    <div class="modal-content flex max-h-[70vh] flex-col gap-3 overflow-y-auto">
      <p class="help-text mb-0">
        {{
          $t('CONVERSATION_MONITORS.DRILLDOWN.COUNT', { count })
        }}
      </p>
      <div v-if="loading" class="py-8 text-center text-sm text-slate-500">
        {{ $t('CONVERSATION_MONITORS.LOADING') }}
      </div>
      <p v-else-if="hasError" class="text-sm text-red-600">
        {{ $t('CONVERSATION_MONITORS.DRILLDOWN.ERROR') }}
      </p>
      <p v-else-if="!records.length" class="text-sm text-slate-500">
        {{ $t('CONVERSATION_MONITORS.DRILLDOWN.EMPTY') }}
      </p>
      <template v-else>
        <MonitorConversationCard
          v-for="record in records"
          :key="recordKey(record)"
          :record="record"
        />
        <woot-button
          v-if="hasMore"
          variant="smooth"
          color-scheme="secondary"
          :is-loading="loadingMore"
          @click="loadMore"
        >
          {{ $t('CONVERSATION_MONITORS.DRILLDOWN.LOAD_MORE') }}
        </woot-button>
      </template>
    </div>
  </woot-modal>
</template>