<script setup>
import MonitorScanPanel from './MonitorScanPanel.vue';

defineProps({
  show: {
    type: Boolean,
    default: false,
  },
  monitorId: {
    type: [String, Number],
    required: true,
  },
  lastScan: {
    type: Object,
    default: null,
  },
});

const emit = defineEmits(['update:show', 'completed']);

const close = () => {
  emit('update:show', false);
};

const onCompleted = () => {
  emit('completed');
};
</script>

<template>
  <woot-modal :show="show" size="medium" :on-close="close">
    <woot-modal-header
      :header-title="$t('CONVERSATION_MONITORS.SCAN.TITLE')"
      :header-content="$t('CONVERSATION_MONITORS.SCAN.MODAL_HELP')"
    />
    <div class="modal-content flex flex-col w-full">
      <MonitorScanPanel
        :monitor-id="monitorId"
        :last-scan="lastScan"
        embedded
        @completed="onCompleted"
      />
    </div>
  </woot-modal>
</template>