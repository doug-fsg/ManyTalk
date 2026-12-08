<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import {
  AI_ATTENDANT_AVATARS,
  avatarPreviewUrl,
} from './aiAttendantAvatars';

const emit = defineEmits(['input', 'update:modelValue', 'update:model-value']);

const props = defineProps({
  value: {
    type: String,
    default: undefined,
  },
  modelValue: {
    type: String,
    default: undefined,
  },
  embedded: { type: Boolean, default: false },
  compact: { type: Boolean, default: true },
});

const isOpen = ref(false);
const root = ref(null);

const selectedId = computed(() => {
  if (props.value !== undefined && props.value !== null) return props.value;
  if (props.modelValue !== undefined && props.modelValue !== null) {
    return props.modelValue;
  }
  return '';
});

const selectedSrc = computed(() => avatarPreviewUrl(selectedId.value));

const preloadPreviewImages = () => {
  AI_ATTENDANT_AVATARS.forEach(({ id }) => {
    const img = new Image();
    img.decoding = 'async';
    img.src = avatarPreviewUrl(id);
  });
};

const toggle = () => {
  if (!isOpen.value) preloadPreviewImages();
  isOpen.value = !isOpen.value;
};

const close = () => {
  isOpen.value = false;
};

const emitValue = id => {
  emit('input', id);
  emit('update:modelValue', id);
  emit('update:model-value', id);
};

const pick = id => {
  emitValue(id);
  close();
};

const onDocumentClick = event => {
  if (!isOpen.value || !root.value) return;
  if (root.value.contains(event.target)) return;
  isOpen.value = false;
};

onMounted(() => {
  preloadPreviewImages();
  document.addEventListener('click', onDocumentClick);
});

onBeforeUnmount(() => {
  document.removeEventListener('click', onDocumentClick);
});
</script>

<template>
  <div
    ref="root"
    class="relative flex h-full shrink-0 self-stretch"
    @keyup.esc="close"
  >
    <button
      type="button"
      class="!m-0 !flex !h-full !shrink-0 !items-center !justify-center !overflow-hidden !p-0 transition-colors hover:bg-slate-50 dark:hover:bg-slate-800/80"
      :class="
        embedded
          ? '!w-11 !rounded-none !rounded-l-xl !border-0 !border-r !border-solid !border-slate-200 dark:!border-slate-600'
          : compact
            ? '!h-11 !w-11 !rounded-full !border !border-solid !border-slate-200 dark:!border-slate-600'
            : '!h-11 !w-11 !rounded-lg !border !border-solid !border-slate-100'
      "
      :aria-expanded="isOpen ? 'true' : 'false'"
      :aria-haspopup="true"
      :title="$t('AI_ATTENDANT.FORM.AVATAR.OPEN')"
      :aria-label="$t('AI_ATTENDANT.FORM.AVATAR.OPEN')"
      @click.stop="toggle"
    >
      <img
        :src="selectedSrc"
        alt=""
        class="h-full w-full object-cover"
        :class="embedded ? 'max-h-11 max-w-11' : 'rounded-full'"
      />
    </button>

    <div
      v-if="isOpen"
      class="absolute start-0 top-full z-50 mt-2 w-72 rounded-xl border border-slate-100 bg-white p-3 shadow-lg dark:border-slate-700 dark:bg-slate-900"
      role="listbox"
      :aria-label="$t('AI_ATTENDANT.FORM.AVATAR.OPEN')"
      @click.stop
    >
      <p class="mb-2 text-xs font-medium text-slate-500 dark:text-slate-400">
        {{ $t('AI_ATTENDANT.FORM.AVATAR.OPEN') }}
      </p>
      <div class="grid grid-cols-4 gap-2">
        <button
          v-for="item in AI_ATTENDANT_AVATARS"
          :key="item.id"
          type="button"
          role="option"
          class="!m-0 !flex !h-11 !w-11 !items-center !justify-center !overflow-hidden !rounded-full !border !border-solid !p-0 hover:!bg-slate-50 dark:hover:!bg-slate-800"
          :class="
            item.id === selectedId
              ? '!border-woot-500 !bg-woot-25 dark:!bg-woot-900/30'
              : '!border-transparent'
          "
          :aria-selected="item.id === selectedId ? 'true' : 'false'"
          :aria-label="$t(`AI_ATTENDANT.FORM.AVATAR.OPTIONS.${item.id}`)"
          @click="pick(item.id)"
        >
          <img
            :src="avatarPreviewUrl(item.id)"
            alt=""
            class="h-full w-full object-cover"
            width="44"
            height="44"
            loading="lazy"
            decoding="async"
          />
        </button>
      </div>
    </div>
  </div>
</template>