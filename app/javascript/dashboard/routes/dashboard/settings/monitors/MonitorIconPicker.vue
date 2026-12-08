<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue';

const props = defineProps({
  icon: { type: String, default: 'book-pulse' },
  color: { type: String, default: '#3B82F6' },
  compact: { type: Boolean, default: true },
  embedded: { type: Boolean, default: false },
});

const emit = defineEmits(['update:icon', 'update:color']);

const ICONS = [
  'book-pulse',
  'megaphone',
  'chat',
  'alert',
  'wand',
  'headset-add',
  'building-bank',
  'bug',
  'archive',
  'lock-closed',
  'mail-unread',
  'arrow-clockwise',
];

const COLORS = ['#3B82F6', '#8B5CF6', '#22C55E', '#F59E0B', '#EF4444', '#EC4899', '#0EA5E9'];

const isOpen = ref(false);
const root = ref(null);

const toggle = () => {
  isOpen.value = !isOpen.value;
};

const pickIcon = value => {
  emit('update:icon', value);
};

const pickColor = value => {
  emit('update:color', value);
};

const onDocumentClick = event => {
  if (!isOpen.value || !root.value) return;
  if (root.value.contains(event.target)) return;
  isOpen.value = false;
};

onMounted(() => {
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
  >
    <button
      type="button"
      class="!m-0 !flex !h-full !w-11 !shrink-0 !items-center !justify-center !p-0 text-slate-700 transition-colors hover:bg-slate-50 dark:text-slate-200 dark:hover:bg-slate-800/80"
      :class="
        embedded
          ? '!rounded-none !rounded-l-xl !border-0 !border-r !border-solid !border-slate-200 dark:!border-slate-600'
          : compact
            ? '!h-11 !rounded-l-lg !border !border-r-0 !border-solid !border-slate-200 !bg-slate-25 dark:!border-slate-600 dark:!bg-slate-800'
            : '!h-11 !rounded-lg !border !border-solid !border-slate-100'
      "
      :style="{ color: color, backgroundColor: `${color}18` }"
      :title="$t('CONVERSATION_MONITORS.CHOOSE_ICON')"
      @click.stop="toggle"
    >
      <fluent-icon :icon="icon" size="20" />
    </button>
    <div
      v-if="isOpen"
      class="absolute start-0 top-full z-50 mt-2 w-72 rounded-xl border border-slate-100 bg-white p-3 shadow-lg dark:border-slate-700 dark:bg-slate-900"
      @click.stop
    >
      <p class="mb-2 text-xs font-medium text-slate-500">
        {{ $t('CONVERSATION_MONITORS.CHOOSE_ICON') }}
      </p>
      <div class="mb-3 grid grid-cols-4 gap-2">
        <button
          v-for="item in ICONS"
          :key="item"
          type="button"
          class="!m-0 !flex !h-11 !w-11 !items-center !justify-center !rounded-lg !border !border-solid !p-0 hover:!bg-slate-50 dark:hover:!bg-slate-800"
          :class="
            item === icon
              ? '!border-woot-500 !bg-woot-25 dark:!bg-woot-900/30'
              : '!border-transparent'
          "
          @click="pickIcon(item)"
        >
          <fluent-icon :icon="item" size="22" />
        </button>
      </div>
      <div class="flex flex-wrap gap-2">
        <button
          v-for="item in COLORS"
          :key="item"
          type="button"
          class="!m-0 !h-7 !w-7 !rounded-full !border !border-solid !border-slate-200 !p-0 dark:!border-slate-600"
          :class="item === color ? '!ring-2 !ring-woot-500 !ring-offset-1' : ''"
          :style="{ backgroundColor: item }"
          @click="pickColor(item)"
        />
      </div>
    </div>
  </div>
</template>