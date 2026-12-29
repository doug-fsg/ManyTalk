<script setup>
import { computed, onMounted, ref } from 'vue';
import { useStore, useStoreGetters } from 'dashboard/composables/store';
import { useI18n } from 'dashboard/composables/useI18n';
import { useAlert } from 'dashboard/composables';
import { searchContacts } from 'dashboard/components/conversation/compose/helpers/composeConversationHelper';

const emit = defineEmits(['close', 'created']);
const store = useStore();
const getters = useStoreGetters();
const { t } = useI18n();

const calendarId = ref('');
const contactId = ref('');
const contactQuery = ref('');
const contactResults = ref([]);
const startsAt = ref('');
const saving = ref(false);

const calendars = computed(() => getters['appointmentCalendars/getCalendars'].value);

onMounted(() => {
  store.dispatch('appointmentCalendars/get');
});

const onContactSearch = async () => {
  contactResults.value = await searchContacts(contactQuery.value);
};

const selectContact = contact => {
  contactId.value = contact.id;
  contactQuery.value = contact.name;
  contactResults.value = [];
};

const save = async () => {
  saving.value = true;
  try {
    await store.dispatch('appointmentCalendars/createBooking', {
      appointment_calendar_id: calendarId.value,
      contact_id: contactId.value,
      starts_at: new Date(startsAt.value).toISOString(),
    });
    emit('created');
    emit('close');
  } catch (error) {
    useAlert(error?.response?.data?.message || t('APPOINTMENT.SAVE_ERROR'));
  } finally {
    saving.value = false;
  }
};
</script>

<template>
  <div class="p-6 space-y-4">
    <h2 class="text-lg font-semibold text-slate-900 dark:text-white">
      {{ t('APPOINTMENT.REGISTER_BOOKING') }}
    </h2>
    <label class="block text-sm">
      {{ t('APPOINTMENT.CALENDAR_TYPE') }}
      <select
        v-model="calendarId"
        class="mt-1 w-full rounded-lg border px-3 py-2 dark:bg-slate-700"
      >
        <option value="" disabled>
          {{ t('APPOINTMENT.CALENDAR_TYPE') }}
        </option>
        <option v-for="calendar in calendars" :key="calendar.id" :value="calendar.id">
          {{ calendar.name }}
        </option>
      </select>
    </label>
    <label class="block text-sm">
      {{ t('APPOINTMENT.CONTACT') }}
      <input
        v-model="contactQuery"
        type="search"
        class="mt-1 w-full rounded-lg border px-3 py-2 dark:bg-slate-700"
        :placeholder="t('APPOINTMENT.CONTACT')"
        @input="onContactSearch"
      />
    </label>
    <ul
      v-if="contactResults.length"
      class="max-h-32 overflow-y-auto rounded-lg border border-slate-200 dark:border-slate-700"
    >
      <li v-for="contact in contactResults" :key="contact.id">
        <button
          type="button"
          class="w-full text-left px-3 py-2 text-sm hover:bg-slate-50 dark:hover:bg-slate-700"
          @click="selectContact(contact)"
        >
          {{ contact.name }}
        </button>
      </li>
    </ul>
    <label class="block text-sm">
      {{ t('APPOINTMENT.DATETIME') }}
      <input
        v-model="startsAt"
        type="datetime-local"
        class="mt-1 w-full rounded-lg border px-3 py-2 dark:bg-slate-700"
      />
    </label>
    <div class="flex justify-end gap-2">
      <woot-button variant="smooth" @click="emit('close')">
        {{ t('APPOINTMENT.CANCEL') }}
      </woot-button>
      <woot-button :is-loading="saving" :disabled="!calendarId || !contactId || !startsAt" @click="save">
        {{ t('APPOINTMENT.SAVE') }}
      </woot-button>
    </div>
  </div>
</template>
