<script setup>
import { computed, ref } from 'vue';
import { useStore } from 'dashboard/composables/store';
import { useI18n } from 'dashboard/composables/useI18n';
import { useAlert } from 'dashboard/composables';

const props = defineProps({
  booking: { type: Object, required: true },
});
const emit = defineEmits(['close', 'updated']);
const store = useStore();
const { t } = useI18n();
const confirming = ref(false);
const newStartsAt = ref('');

const datetimeLabel = computed(() => {
  const date = new Date(props.booking.starts_at);
  return date.toLocaleString();
});

const cancelBooking = async () => {
  try {
    await store.dispatch('appointmentCalendars/cancelBooking', props.booking.id);
    useAlert(t('APPOINTMENT.CANCEL_BOOKING'));
    emit('updated');
    emit('close');
  } catch (error) {
    useAlert(error?.response?.data?.message || t('APPOINTMENT.SAVE_ERROR'));
  }
};

const reschedule = async () => {
  if (!newStartsAt.value) return;
  try {
    await store.dispatch('appointmentCalendars/rescheduleBooking', {
      id: props.booking.id,
      startsAt: new Date(newStartsAt.value).toISOString(),
    });
    emit('updated');
    emit('close');
  } catch (error) {
    useAlert(error?.response?.data?.message || t('APPOINTMENT.SAVE_ERROR'));
  }
};
</script>

<template>
  <div class="p-6 space-y-4">
    <h2 class="text-lg font-semibold text-slate-900 dark:text-white">
      {{ t('APPOINTMENT.BOOKING') }}
    </h2>
    <p class="text-sm text-slate-600 dark:text-slate-300">
      {{ booking.contact && booking.contact.name }} · {{ datetimeLabel }}
    </p>
    <p class="text-sm text-slate-500">
      {{ booking.calendar_name }}
    </p>
    <label class="block text-sm">
      {{ t('APPOINTMENT.RESCHEDULE') }}
      <input
        v-model="newStartsAt"
        type="datetime-local"
        class="mt-1 w-full rounded-lg border px-3 py-2 dark:bg-slate-700"
      />
    </label>
    <div class="flex justify-end gap-2">
      <woot-button variant="smooth" @click="emit('close')">
        {{ t('APPOINTMENT.CANCEL') }}
      </woot-button>
      <woot-button variant="smooth" @click="reschedule">
        {{ t('APPOINTMENT.RESCHEDULE') }}
      </woot-button>
      <woot-button
        v-if="!confirming"
        color-scheme="alert"
        @click="confirming = true"
      >
        {{ t('APPOINTMENT.CANCEL_BOOKING') }}
      </woot-button>
      <woot-button v-else color-scheme="alert" @click="cancelBooking">
        {{
          t('APPOINTMENT.CANCEL_BOOKING_CONFIRM', {
            contact: booking.contact && booking.contact.name,
            datetime: datetimeLabel,
          })
        }}
      </woot-button>
    </div>
  </div>
</template>
