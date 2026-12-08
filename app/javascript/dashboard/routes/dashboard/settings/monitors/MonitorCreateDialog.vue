<script setup>
import { computed, ref, watch } from 'vue';
import { useTimeoutPoll, useTimestamp } from '@vueuse/core';
import { useI18n } from 'dashboard/composables/useI18n';
import ConversationMonitorsAPI from 'dashboard/api/conversationMonitors';
import MonitorNameInput from './MonitorNameInput.vue';
import MonitorConversationCard from './MonitorConversationCard.vue';
import { MAX_MONITOR_CONDITION_LENGTH } from './constants';

const ICONS = ['book-pulse', 'megaphone', 'chat', 'alert', 'wand', 'headset-add'];
const COLORS = ['#3B82F6', '#8B5CF6', '#22C55E', '#F59E0B', '#EF4444'];

const emit = defineEmits(['created']);

const { t } = useI18n();

const show = ref(false);
const name = ref('');
const condition = ref('');
const templateName = ref('');
const icon = ref('book-pulse');
const iconColor = ref('#3B82F6');
const isSaving = ref(false);
const error = ref('');
const preview = ref(null);
const previewToken = ref(null);
const isPreviewing = ref(false);
const now = useTimestamp({ interval: 1000 });
const previewAvailableAt = ref(0);
let previewGeneration = 0;

const previewCooldown = computed(() =>
  Math.max(0, Math.ceil((previewAvailableAt.value - now.value) / 1000))
);

const isValid = computed(
  () =>
    name.value.trim() &&
    condition.value.trim() &&
    condition.value.length <= MAX_MONITOR_CONDITION_LENGTH
);

const canPreview = computed(
  () =>
    !!condition.value.trim() &&
    condition.value.length <= MAX_MONITOR_CONDITION_LENGTH &&
    !isPreviewing.value &&
    !previewCooldown.value
);

const pickRandom = items => items[Math.floor(Math.random() * items.length)];

const resetPreview = () => {
  previewGeneration += 1;
  previewToken.value = null;
  preview.value = null;
  isPreviewing.value = false;
};

const setPreviewCooldown = seconds => {
  now.value = Date.now();
  previewAvailableAt.value = now.value + seconds * 1000;
};

const refreshPreview = async () => {
  const token = previewToken.value;
  if (!token) return;
  try {
    const { data } = await ConversationMonitorsAPI.previewStatus(token);
    if (token !== previewToken.value || data.status === 'pending') return;
    previewToken.value = null;
    isPreviewing.value = false;
    if (data.status === 'error') {
      error.value = t('CONVERSATION_MONITORS.PREVIEW_FAILED');
      resetPreview();
    } else {
      preview.value = data;
    }
  } catch {
    if (token === previewToken.value) {
      error.value = t('CONVERSATION_MONITORS.PREVIEW_FAILED');
      resetPreview();
    }
  }
};

const { pause, resume } = useTimeoutPoll(refreshPreview, 1500);
watch(previewToken, token => (token ? resume() : pause()));
watch(condition, resetPreview);

const previewMatches = async () => {
  if (!canPreview.value) return;
  error.value = '';
  preview.value = null;
  isPreviewing.value = true;
  const generation = previewGeneration;
  try {
    const { data } = await ConversationMonitorsAPI.preview(condition.value);
    setPreviewCooldown(data.retry_after || 30);
    if (generation !== previewGeneration) return;
    previewToken.value = data.token;
  } catch (failure) {
    const { error: code, retry_after: retryAfter } = failure?.response?.data || {};
    if (code === 'preview_rate_limit') {
      setPreviewCooldown(retryAfter || 30);
      if (generation === previewGeneration) resetPreview();
      return;
    }
    if (generation === previewGeneration) {
      error.value = t('CONVERSATION_MONITORS.PREVIEW_FAILED');
      resetPreview();
    }
  }
};

const open = (prefill = {}) => {
  name.value = prefill.name || '';
  condition.value = prefill.condition || '';
  templateName.value = prefill.templateName || '';
  icon.value = prefill.icon || pickRandom(ICONS);
  iconColor.value = prefill.icon_color || pickRandom(COLORS);
  error.value = '';
  resetPreview();
  show.value = true;
};

const close = () => {
  show.value = false;
  resetPreview();
};

const create = async () => {
  if (!isValid.value || isSaving.value) return;
  isSaving.value = true;
  error.value = '';
  try {
    const { data } = await ConversationMonitorsAPI.create({
      name: name.value.trim(),
      condition: condition.value.trim(),
      icon: icon.value,
      icon_color: iconColor.value,
    });
    close();
    emit('created', data);
  } catch (failure) {
    const code = failure?.response?.data?.error;
    error.value =
      code === 'monitor_limit'
        ? t('CONVERSATION_MONITORS.LIMIT_ERROR')
        : t('CONVERSATION_MONITORS.SAVE_ERROR');
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <woot-modal :show.sync="show" size="medium" :on-close="close">
    <woot-modal-header :header-title="$t('CONVERSATION_MONITORS.CREATE')" />
    <form class="flex w-full flex-col gap-5 self-stretch" @submit.prevent="create">
      <p v-if="templateName" class="mb-0 text-sm text-slate-500">
        {{ $t('CONVERSATION_MONITORS.TEMPLATES.EDIT_HINT', { name: templateName }) }}
      </p>

      <label class="mb-0 w-full">
        <span class="text-sm text-slate-800 dark:text-slate-100">
          {{ $t('CONVERSATION_MONITORS.NAME') }}
        </span>
        <MonitorNameInput
          :name="name"
          :icon="icon"
          :icon-color="iconColor"
          :placeholder="$t('CONVERSATION_MONITORS.NAME_PLACEHOLDER')"
          @update:name="name = $event"
          @update:icon="icon = $event"
          @update:iconColor="iconColor = $event"
        />
      </label>

      <label class="w-full">
        <span class="text-sm text-slate-800 dark:text-slate-100">
          {{ $t('CONVERSATION_MONITORS.CONDITION') }}
        </span>
        <textarea
          v-model="condition"
          rows="5"
          maxlength="500"
          class="mt-1 !mb-0 min-h-[6rem] w-full resize-y"
          :placeholder="$t('CONVERSATION_MONITORS.CONDITION_PLACEHOLDER')"
        />
        <span class="help-text block text-right">{{ condition.length }}/500</span>
      </label>

      <p class="mb-0 text-sm text-slate-500">
        {{ $t('CONVERSATION_MONITORS.CREATE_HELP') }}
      </p>

      <woot-button
        type="button"
        class="w-full"
        variant="smooth"
        color-scheme="secondary"
        :disabled="!canPreview"
        :is-loading="isPreviewing"
        @click="previewMatches"
      >
        {{ $t('CONVERSATION_MONITORS.PREVIEW') }}
      </woot-button>

      <p v-if="previewCooldown" class="mb-0 text-sm text-slate-500">
        {{ $t('CONVERSATION_MONITORS.PREVIEW_COOLDOWN', { count: previewCooldown }) }}
      </p>

      <div v-if="preview" class="flex flex-col gap-2">
        <p class="help-text mb-0">
          {{
            $t('CONVERSATION_MONITORS.PREVIEW_HELP', {
              count: (preview.payload || []).length,
              sampled: preview.sampled,
              excluded: preview.excluded,
            })
          }}
        </p>
        <MonitorConversationCard
          v-for="record in preview.payload || []"
          :key="record.conversation.id"
          :record="record"
        />
      </div>

      <p v-if="error" role="alert" class="mb-0 text-sm text-red-600">{{ error }}</p>

      <div class="flex items-center justify-end gap-2 border-t border-slate-75 pt-4 dark:border-slate-700">
        <woot-button type="button" variant="clear" @click="close">
          {{ $t('CONVERSATION_MONITORS.CANCEL') }}
        </woot-button>
        <woot-button type="submit" :is-disabled="!isValid" :is-loading="isSaving">
          {{ $t('CONVERSATION_MONITORS.CREATE') }}
        </woot-button>
      </div>
    </form>
  </woot-modal>
</template>