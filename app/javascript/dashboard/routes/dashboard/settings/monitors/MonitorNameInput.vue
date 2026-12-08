<script setup>
import MonitorIconPicker from './MonitorIconPicker.vue';

defineProps({
  name: { type: String, default: '' },
  icon: { type: String, default: 'book-pulse' },
  iconColor: { type: String, default: '#3B82F6' },
  placeholder: { type: String, default: '' },
  maxlength: { type: [String, Number], default: 100 },
});

const emit = defineEmits(['update:name', 'update:icon', 'update:iconColor']);
</script>

<template>
  <div
    class="monitor-name-input mt-1 flex h-11 w-full items-stretch overflow-visible rounded-xl border border-solid border-slate-200 bg-white focus-within:border-woot-500 dark:border-slate-600 dark:bg-slate-900 dark:focus-within:border-woot-600"
  >
    <MonitorIconPicker
      embedded
      :icon="icon"
      :color="iconColor"
      @update:icon="emit('update:icon', $event)"
      @update:color="emit('update:iconColor', $event)"
    />
    <input
      :value="name"
      type="text"
      class="reset-base m-0 h-full min-w-0 flex-1 rounded-none border-0 bg-transparent px-3 py-0 text-sm text-slate-900 outline-none ring-0 placeholder:text-slate-400 focus:outline-none focus:ring-0 dark:text-slate-100"
      :placeholder="placeholder"
      :maxlength="maxlength"
      @input="emit('update:name', $event.target.value)"
    />
  </div>
</template>