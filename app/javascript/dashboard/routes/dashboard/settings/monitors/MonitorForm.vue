<script setup>
import { computed, ref, watch } from 'vue';
import MonitorTemplateCard from './MonitorTemplateCard.vue';

const props = defineProps({
  prefill: {
    type: Object,
    default: () => ({}),
  },
  templates: {
    type: Array,
    default: () => [],
  },
  isSaving: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['submit', 'close', 'step-change']);

const name = ref('');
const condition = ref('');
const step = ref('choose');
const formSource = ref('blank');
const MAX_CONDITION_LENGTH = 500;

const inputStyles = {
  borderRadius: '12px',
  padding: '6px 12px',
  fontSize: '14px',
};

const hasPrefill = value =>
  !!(
    (value && value.name && String(value.name).trim()) ||
    (value && value.condition && String(value.condition).trim())
  );

watch(
  () => props.prefill,
  value => {
    name.value = (value && value.name) || '';
    condition.value = (value && value.condition) || '';
    if (hasPrefill(value)) {
      step.value = 'form';
      formSource.value = 'duplicate';
    }
  },
  { immediate: true, deep: true }
);

watch(
  step,
  value => {
    emit('step-change', value);
  },
  { immediate: true }
);

const isValid = computed(
  () =>
    !!name.value.trim() &&
    !!condition.value.trim() &&
    condition.value.length <= MAX_CONDITION_LENGTH
);

const headerTitleKey = computed(() => {
  if (step.value === 'templates') {
    return 'CONVERSATION_MONITORS.TEMPLATES.TITLE';
  }
  return 'CONVERSATION_MONITORS.CREATE';
});

const headerContentKey = computed(() => {
  if (step.value === 'templates') {
    return 'CONVERSATION_MONITORS.CREATE_MODAL.TEMPLATES_DESC';
  }
  if (step.value === 'choose') {
    return 'CONVERSATION_MONITORS.CREATE_MODAL.CHOOSE_DESC';
  }
  return 'CONVERSATION_MONITORS.CREATE_FORM_HELP';
});

const showBack = computed(() => step.value !== 'choose');

const openFormStep = () => {
  name.value = '';
  condition.value = '';
  formSource.value = 'blank';
  step.value = 'form';
};

const openTemplatesStep = () => {
  step.value = 'templates';
};

const goBack = () => {
  if (step.value === 'form') {
    if (formSource.value === 'duplicate') {
      emit('close');
      return;
    }
    if (formSource.value === 'template') {
      step.value = 'templates';
      return;
    }
    step.value = 'choose';
    return;
  }
  if (step.value === 'templates') {
    step.value = 'choose';
  }
};

const applyTemplate = template => {
  name.value = template.name;
  condition.value = template.condition;
  formSource.value = 'template';
  step.value = 'form';
};

watch(condition, value => {
  if (value.length > MAX_CONDITION_LENGTH) {
    condition.value = value.slice(0, MAX_CONDITION_LENGTH);
  }
});

const submit = () => {
  if (!isValid.value || props.isSaving) return;
  emit('submit', {
    name: name.value.trim(),
    condition: condition.value.trim(),
  });
};
</script>

<template>
  <div class="flex flex-col h-auto overflow-auto">
    <div v-if="showBack" class="px-8 pt-6">
      <woot-button
        type="button"
        variant="clear"
        size="small"
        icon="chevron-left"
        @click.prevent="goBack"
      >
        {{ $t('CONVERSATION_MONITORS.CREATE_MODAL.BACK') }}
      </woot-button>
    </div>

    <woot-modal-header
      :header-title="$t(headerTitleKey)"
      :header-content="$t(headerContentKey)"
    />

    <div v-if="step === 'choose'" class="flex flex-col gap-3 px-8 pb-8">
      <button
        type="button"
        class="w-full flex items-start gap-4 p-4 text-left rounded-lg border border-solid border-slate-100 dark:border-slate-700 bg-slate-25 dark:bg-slate-800 hover:bg-slate-50 dark:hover:bg-slate-700 transition-colors duration-150 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-woot-500"
        @click="openFormStep"
      >
        <div
          class="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-white dark:bg-slate-700 border border-slate-75 dark:border-slate-600"
          aria-hidden="true"
        >
          <svg
            class="h-5 w-5 text-slate-600 dark:text-slate-300"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="1.5"
              d="M12 4v16m8-8H4"
            />
          </svg>
        </div>
        <div class="min-w-0">
          <p class="text-sm font-normal text-slate-800 dark:text-slate-100">
            {{ $t('CONVERSATION_MONITORS.CREATE_MODAL.BLANK_TITLE') }}
          </p>
          <p class="text-sm font-normal text-slate-500 dark:text-slate-400 mt-0.5">
            {{ $t('CONVERSATION_MONITORS.CREATE_MODAL.BLANK_DESC') }}
          </p>
        </div>
      </button>

      <button
        type="button"
        class="w-full flex items-start gap-4 p-4 text-left rounded-lg border border-solid border-slate-100 dark:border-slate-700 bg-slate-25 dark:bg-slate-800 hover:bg-slate-50 dark:hover:bg-slate-700 transition-colors duration-150 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-woot-500"
        @click="openTemplatesStep"
      >
        <div
          class="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-white dark:bg-slate-700 border border-slate-75 dark:border-slate-600"
          aria-hidden="true"
        >
          <svg
            class="h-5 w-5 text-slate-600 dark:text-slate-300"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="1.5"
              d="M4 5a1 1 0 011-1h14a1 1 0 011 1v2a1 1 0 01-1 1H5a1 1 0 01-1-1V5zM4 13a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H5a1 1 0 01-1-1v-6zM16 13a1 1 0 011-1h2a1 1 0 011 1v6a1 1 0 01-1 1h-2a1 1 0 01-1-1v-6z"
            />
          </svg>
        </div>
        <div class="min-w-0">
          <p class="text-sm font-normal text-slate-800 dark:text-slate-100">
            {{ $t('CONVERSATION_MONITORS.CREATE_MODAL.TEMPLATES_TITLE') }}
          </p>
          <p class="text-sm font-normal text-slate-500 dark:text-slate-400 mt-0.5">
            {{ $t('CONVERSATION_MONITORS.CREATE_MODAL.TEMPLATES_DESC') }}
          </p>
        </div>
      </button>
    </div>

    <div
      v-else-if="step === 'templates'"
      class="px-8 pb-8"
    >
      <div
        class="grid max-h-[65vh] grid-cols-1 items-stretch gap-3 overflow-y-auto md:grid-cols-2"
      >
        <MonitorTemplateCard
          v-for="template in templates"
          :key="template.id"
          :template="template"
          @use="applyTemplate"
        />
      </div>
    </div>

    <form v-else class="flex flex-col w-full" @submit.prevent="submit">
      <woot-input
        v-model="name"
        class="w-full"
        :styles="inputStyles"
        :label="$t('CONVERSATION_MONITORS.NAME')"
        :placeholder="$t('CONVERSATION_MONITORS.NAME_PLACEHOLDER')"
      />

      <label class="w-full">
        {{ $t('CONVERSATION_MONITORS.CONDITION') }}
        <p class="help-text">
          {{ $t('CONVERSATION_MONITORS.CONDITION_HINT') }}
        </p>
        <textarea
          v-model="condition"
          maxlength="500"
          rows="6"
          class="!mb-0 !h-auto min-h-[9.5rem] resize-y"
          :placeholder="$t('CONVERSATION_MONITORS.CONDITION_PLACEHOLDER')"
        />
        <span class="help-text block text-right">
          {{ condition.length }}/{{ MAX_CONDITION_LENGTH }}
        </span>
      </label>

      <div class="flex items-center justify-end w-full gap-2 px-0 py-2">
        <woot-button
          type="button"
          variant="clear"
          @click.prevent="emit('close')"
        >
          {{ $t('CONVERSATION_MONITORS.CANCEL') }}
        </woot-button>
        <woot-button
          type="submit"
          :is-loading="isSaving"
          :is-disabled="!isValid"
        >
          {{ $t('CONVERSATION_MONITORS.CREATE') }}
        </woot-button>
      </div>
    </form>
  </div>
</template>
