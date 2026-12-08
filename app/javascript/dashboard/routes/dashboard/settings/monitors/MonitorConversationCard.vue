<script setup>
import { computed } from 'vue';

const props = defineProps({
  record: { type: Object, required: true },
});

const scorePercent = score => Math.round((score || 0) * 100);

const displayName = computed(() => {
  const contact = props.record.contact;
  if (contact && contact.name) return contact.name;
  return `#${props.record.conversation.id}`;
});

const showScore = computed(() => {
  const meta = props.record.meta;
  return meta && meta.score != null;
});

const formattedScore = computed(() => {
  const meta = props.record.meta;
  return scorePercent(meta && meta.score);
});
</script>

<template>
  <router-link
    class="flex items-center justify-between rounded-lg border border-slate-100 px-3 py-2 text-sm dark:border-slate-700"
    :to="{
      name: 'inbox_conversation',
      params: { conversation_id: record.conversation.id },
    }"
  >
    <div class="min-w-0">
      <p class="m-0 font-medium text-slate-900 dark:text-slate-25">
        {{ displayName }}
      </p>
      <p class="m-0 text-xs text-slate-500">#{{ record.conversation.id }}</p>
    </div>
    <span v-if="showScore" class="text-xs text-slate-500">
      {{
        $t('CONVERSATION_MONITORS.SCORE', {
          score: formattedScore,
        })
      }}
    </span>
  </router-link>
</template>