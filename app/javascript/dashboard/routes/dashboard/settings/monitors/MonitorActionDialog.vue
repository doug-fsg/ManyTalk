<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'dashboard/composables/useI18n';
import ConversationMonitorsAPI from 'dashboard/api/conversationMonitors';
import MonitorNameInput from './MonitorNameInput.vue';
import { MAX_MONITOR_CONDITION_LENGTH } from './constants';

const emit = defineEmits(['saved', 'changed']);

const { t } = useI18n();

const show = ref(false);
const monitor = ref(null);
const action = ref('');
const newName = ref('');
const newCondition = ref('');
const newIcon = ref('');
const newIconColor = ref('');
const actionError = ref('');
const isSaving = ref(false);

const actionTitle = computed(() => {
  if (action.value === 'delete') return t('CONVERSATION_MONITORS.DELETE_CONFIRM.TITLE');
  if (action.value === 'pause') return t('CONVERSATION_MONITORS.PAUSE');
  if (action.value === 'resume') return t('CONVERSATION_MONITORS.RESUME');
  return t('CONVERSATION_MONITORS.EDIT');
});

const monitorName = computed(() => (monitor.value && monitor.value.name) || '');

const isEditInvalid = computed(
  () =>
    action.value === 'edit' &&
    (!newName.value.trim() ||
      !newCondition.value.trim() ||
      newCondition.value.length > MAX_MONITOR_CONDITION_LENGTH)
);

const open = (nextAction, targetMonitor) => {
  if (isSaving.value) return;
  action.value = nextAction;
  monitor.value = { ...targetMonitor };
  newName.value = targetMonitor.name;
  newCondition.value = targetMonitor.condition;
  newIcon.value = targetMonitor.icon || 'book-pulse';
  newIconColor.value = targetMonitor.icon_color || '#3B82F6';
  actionError.value = '';
  show.value = true;
};

const close = () => {
  show.value = false;
};

const submit = async () => {
  if (isSaving.value || !monitor.value) return;
  isSaving.value = true;
  actionError.value = '';
  try {
    if (action.value === 'delete') {
      await ConversationMonitorsAPI.delete(monitor.value.id);
    } else if (action.value === 'pause') {
      await ConversationMonitorsAPI.update(monitor.value.id, { active: false });
    } else if (action.value === 'resume') {
      await ConversationMonitorsAPI.update(monitor.value.id, { active: true });
    } else if (action.value === 'edit') {
      await ConversationMonitorsAPI.update(monitor.value.id, {
        name: newName.value.trim(),
        condition: newCondition.value.trim(),
        icon: newIcon.value,
        icon_color: newIconColor.value,
      });
    }
    close();
    emit('saved', action.value);
  } catch (failure) {
    const code = failure?.response?.data?.error;
    actionError.value = t(
      code === 'monitor_limit'
        ? 'CONVERSATION_MONITORS.LIMIT_ERROR'
        : 'CONVERSATION_MONITORS.SAVE_ERROR'
    );
    if (code === 'data_changed') {
      close();
      emit('changed', actionError.value);
    }
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open, close });
</script>

<template>
  <woot-modal :show.sync="show" :on-close="close" :size="action === 'edit' ? 'medium' : 'small'">
    <woot-modal-header :header-title="actionTitle" />
    <div class="modal-content flex w-full flex-col gap-4 self-stretch">
      <p v-if="action === 'delete'" class="text-sm text-slate-600 dark:text-slate-300">
        {{ $t('CONVERSATION_MONITORS.DELETE_CONFIRM.MESSAGE') }}
        <strong>{{ monitorName }}</strong>
      </p>
      <template v-else-if="action === 'edit'">
        <label class="mb-0 w-full">
          <span class="text-sm text-slate-800 dark:text-slate-100">
            {{ $t('CONVERSATION_MONITORS.NAME') }}
          </span>
          <MonitorNameInput
            :name="newName"
            :icon="newIcon"
            :icon-color="newIconColor"
            @update:name="newName = $event"
            @update:icon="newIcon = $event"
            @update:iconColor="newIconColor = $event"
          />
        </label>
        <label class="w-full">
          {{ $t('CONVERSATION_MONITORS.CONDITION') }}
          <textarea
            v-model="newCondition"
            rows="6"
            maxlength="500"
            class="!mb-0 min-h-[8rem]"
          />
        </label>
      </template>
      <p v-if="actionError" class="text-sm text-red-600">{{ actionError }}</p>
      <div class="flex justify-end gap-2">
        <woot-button variant="clear" @click="close">{{ $t('CONVERSATION_MONITORS.CANCEL') }}</woot-button>
        <woot-button
          :color-scheme="action === 'delete' ? 'alert' : 'primary'"
          :is-disabled="action === 'edit' && isEditInvalid"
          :is-loading="isSaving"
          @click="submit"
        >
          {{ actionTitle }}
        </woot-button>
      </div>
    </div>
  </woot-modal>
</template>