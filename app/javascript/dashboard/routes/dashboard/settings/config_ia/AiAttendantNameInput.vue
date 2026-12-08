<script setup>
import AiAttendantAvatarPicker from './AiAttendantAvatarPicker.vue';

defineProps({
  name: { type: String, default: '' },
  avatarId: { type: String, default: '' },
  placeholder: { type: String, default: '' },
  maxlength: { type: [String, Number], default: undefined },
});

const emit = defineEmits(['update:name', 'update:avatarId']);
</script>

<template>
  <div
    class="ia-attendant-name-input mt-1 flex h-11 w-full items-stretch overflow-visible rounded-xl border border-solid border-slate-200 bg-white focus-within:border-woot-500 dark:border-slate-600 dark:bg-slate-900 dark:focus-within:border-woot-600"
  >
    <AiAttendantAvatarPicker
      embedded
      :value="avatarId"
      @input="emit('update:avatarId', $event)"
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