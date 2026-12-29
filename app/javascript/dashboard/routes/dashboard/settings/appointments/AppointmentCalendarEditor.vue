<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import parse from 'date-fns/parse';
import format from 'date-fns/format';
import { useStore, useStoreGetters } from 'dashboard/composables/store';
import { useI18n } from 'dashboard/composables/useI18n';
import { useAlert } from 'dashboard/composables';
import {
  defaultTimeSlot,
  getTime,
  timeSlotParse,
  timeSlotTransform,
} from '../inbox/helpers/businessHour';
import AppointmentCalendarsAPI from 'dashboard/api/appointmentCalendars';

const TIME_ZONES = [
  'America/Sao_Paulo',
  'America/Manaus',
  'America/Rio_Branco',
  'America/Noronha',
  'UTC',
];

const SECTIONS = [
  { id: 'info', icon: 'info', label: 'APPOINTMENT.SECTION_INFO' },
  { id: 'hours', icon: 'clock', label: 'APPOINTMENT.HOURS' },
  { id: 'blocks', icon: 'calendar-clock', label: 'APPOINTMENT.BLOCKS' },
];

const props = defineProps({
  calendar: { type: Object, default: null },
});
const emit = defineEmits(['close', 'saved']);

const store = useStore();
const getters = useStoreGetters();
const { t } = useI18n();

const name = ref('');
const timezone = ref('America/Sao_Paulo');
const visibility = ref('account');
const status = ref('active');
const inboxIds = ref([]);
const memberIds = ref([]);
const interval = ref(30);
const duration = ref(30);
const capacity = ref(1);
const minAdvance = ref(60);
const maxAdvance = ref(14);
const timeSlots = ref(defaultTimeSlot.map(slot => ({ ...slot })));
const blocks = ref([]);
const pendingBlocks = ref([]);
const blockStart = ref('');
const blockEnd = ref('');
const blockReason = ref('');
const showBlockForm = ref(false);
const selectedInboxes = ref([]);
const saving = ref(false);
const activeSection = ref('info');
const infoSection = ref(null);
const hoursSection = ref(null);
const blocksSection = ref(null);

const inboxes = computed(() => getters['inboxes/getInboxes'].value || []);
const agents = computed(() => getters['agents/getAgents'].value || []);
const isEdit = computed(() => Boolean(props.calendar && props.calendar.id));
const modalTitle = computed(() =>
  isEdit.value ? t('APPOINTMENT.EDIT') : t('APPOINTMENT.CREATE')
);
const modalHint = computed(() =>
  isEdit.value ? t('APPOINTMENT.EDIT_HINT') : t('APPOINTMENT.CREATE_HINT')
);
const visibleBlocks = computed(() => [...blocks.value, ...pendingBlocks.value]);
const hasInvalidHours = computed(() =>
  timeSlots.value.some(slot => slot.from && slot.to && !slot.valid)
);
const canSave = computed(
  () => name.value.trim() && !hasInvalidHours.value && !saving.value
);

const sectionEl = {
  info: infoSection,
  hours: hoursSection,
  blocks: blocksSection,
};

const weekdayLabel = day => t(`APPOINTMENT.WEEKDAYS.${day}`);
const weekdayShort = day => t(`APPOINTMENT.WEEKDAYS_SHORT.${day}`);

const isDayEnabled = slot => Boolean(slot.from && slot.to);

const toClock = value => {
  if (!value) return '';
  return format(parse(value, 'hh:mm a', new Date()), 'HH:mm');
};

const fromClock = value => {
  if (!value) return '';
  const [hour, minute] = value.split(':').map(Number);
  return getTime(hour, minute);
};

const isRangeValid = (from, to) => {
  if (!from || !to) return false;
  if (to === '12:00 AM') return true;
  const fromDate = parse(from, 'hh:mm a', new Date());
  const toDate = parse(to, 'hh:mm a', new Date());
  return toDate > fromDate;
};

const formatBlockTime = value => {
  if (!value) return '';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return format(date, 'dd/MM/yyyy HH:mm');
};

const navItemClass = active => [
  'flex items-center w-full p-2 m-0 text-sm font-medium leading-4 rounded-xl text-left transition-all duration-200 ease-smooth',
  active
    ? 'bg-woot-25 dark:bg-slate-800 text-woot-500 dark:text-woot-500'
    : 'text-slate-700 dark:text-slate-100 hover:bg-slate-25 dark:hover:bg-slate-800',
];

const defaultWeekdaySlots = () =>
  defaultTimeSlot.map(slot => ({
    ...slot,
    from: slot.day >= 1 && slot.day <= 5 ? '09:00 AM' : '',
    to: slot.day >= 1 && slot.day <= 5 ? '06:00 PM' : '',
    valid: slot.day >= 1 && slot.day <= 5,
  }));

const syncSelectedInboxesFromIds = () => {
  const ids = inboxIds.value.map(Number);
  selectedInboxes.value = inboxes.value.filter(inbox =>
    ids.includes(Number(inbox.id))
  );
};

const onInboxesChange = value => {
  selectedInboxes.value = value || [];
  inboxIds.value = selectedInboxes.value.map(inbox => inbox.id);
};

const clearBlockFormFields = () => {
  blockStart.value = '';
  blockEnd.value = '';
  blockReason.value = '';
};

const openBlockForm = () => {
  clearBlockFormFields();
  showBlockForm.value = true;
};

const cancelBlockForm = () => {
  clearBlockFormFields();
  showBlockForm.value = false;
};

const hydrate = calendar => {
  pendingBlocks.value = [];
  clearBlockFormFields();
  showBlockForm.value = false;
  if (!calendar) {
    name.value = '';
    timezone.value = 'America/Sao_Paulo';
    visibility.value = 'account';
    status.value = 'active';
    inboxIds.value = [];
    memberIds.value = [];
    interval.value = 30;
    duration.value = 30;
    capacity.value = 1;
    minAdvance.value = 60;
    maxAdvance.value = 14;
    timeSlots.value = defaultWeekdaySlots();
    blocks.value = [];
    return;
  }
  name.value = calendar.name;
  timezone.value = calendar.timezone;
  visibility.value = calendar.visibility;
  status.value = calendar.status;
  inboxIds.value = [...(calendar.inbox_ids || [])];
  memberIds.value = [...(calendar.member_ids || [])];
  interval.value = calendar.settings?.slot_interval_minutes || 30;
  duration.value = calendar.settings?.slot_duration_minutes || 30;
  capacity.value = calendar.settings?.max_bookings_per_slot || 1;
  minAdvance.value = calendar.settings?.min_advance_minutes || 60;
  maxAdvance.value = calendar.settings?.max_advance_days || 14;
  timeSlots.value = calendar.hours?.length
    ? timeSlotParse(calendar.hours)
    : defaultWeekdaySlots();
};

const loadBlocks = async () => {
  if (!props.calendar?.id) {
    blocks.value = [];
    return;
  }
  const response = await AppointmentCalendarsAPI.getBlocks(props.calendar.id);
  blocks.value = response.data.payload || [];
};

onMounted(() => {
  store.dispatch('inboxes/get');
  store.dispatch('agents/get');
  hydrate(props.calendar);
  loadBlocks();
});

watch(
  () => props.calendar,
  value => {
    hydrate(value);
    loadBlocks();
  }
);

watch(
  () => [inboxes.value, inboxIds.value],
  () => syncSelectedInboxesFromIds(),
  { deep: true }
);

const onSlotUpdate = (day, data) => {
  timeSlots.value = timeSlots.value.map(slot =>
    slot.day === day ? { ...slot, ...data } : slot
  );
};

const toggleDay = (slot, enabled) => {
  onSlotUpdate(
    slot.day,
    enabled
      ? { from: '09:00 AM', to: '06:00 PM', valid: true, openAllDay: false }
      : { from: '', to: '', valid: false, openAllDay: false }
  );
};

const updateDayTime = (slot, field, clock) => {
  const next = {
    ...slot,
    [field]: fromClock(clock),
  };
  next.valid = isRangeValid(next.from, next.to);
  onSlotUpdate(slot.day, next);
};

const applyWeekdays = () => {
  const monday = timeSlots.value.find(slot => slot.day === 1);
  if (!monday) return;
  timeSlots.value = timeSlots.value.map(slot => {
    if (slot.day < 1 || slot.day > 5) return slot;
    return {
      ...slot,
      from: monday.from,
      to: monday.to,
      valid: monday.valid,
      openAllDay: monday.openAllDay,
    };
  });
};

const scrollToSection = id => {
  activeSection.value = id;
  const target = sectionEl[id] && sectionEl[id].value;
  if (target) {
    target.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }
};

const payload = () => ({
  name: name.value.trim(),
  timezone: timezone.value,
  visibility: visibility.value,
  status: status.value,
  inbox_ids: inboxIds.value,
  member_ids: visibility.value === 'restricted' ? memberIds.value : [],
  hours: timeSlotTransform(timeSlots.value),
  settings: {
    slot_interval_minutes: Number(interval.value),
    slot_duration_minutes: Number(duration.value),
    max_bookings_per_slot: Number(capacity.value),
    min_advance_minutes: Number(minAdvance.value),
    max_advance_days: Number(maxAdvance.value),
  },
});

const persistPendingBlocks = async calendarId => {
  for (let index = 0; index < pendingBlocks.value.length; index += 1) {
    const block = pendingBlocks.value[index];
    await AppointmentCalendarsAPI.createBlock(calendarId, {
      starts_at: block.starts_at,
      ends_at: block.ends_at,
      reason: block.reason,
    });
  }
};

const save = async () => {
  if (!canSave.value) {
    useAlert(t('APPOINTMENT.SAVE_ERROR'));
    return;
  }
  saving.value = true;
  try {
    if (isEdit.value) {
      await store.dispatch('appointmentCalendars/update', {
        id: props.calendar.id,
        ...payload(),
      });
    } else {
      const record = await store.dispatch(
        'appointmentCalendars/create',
        payload()
      );
      if (record && record.id) {
        await persistPendingBlocks(record.id);
      }
    }
    useAlert(t('APPOINTMENT.SAVE_SUCCESS'));
    emit('saved');
  } catch (error) {
    useAlert(t('APPOINTMENT.SAVE_ERROR'));
  } finally {
    saving.value = false;
  }
};

const addBlock = async () => {
  if (!blockStart.value || !blockEnd.value) return;
  if (isEdit.value) {
    await AppointmentCalendarsAPI.createBlock(props.calendar.id, {
      starts_at: blockStart.value,
      ends_at: blockEnd.value,
      reason: blockReason.value,
    });
    clearBlockFormFields();
    showBlockForm.value = false;
    await loadBlocks();
    return;
  }
  pendingBlocks.value = [
    ...pendingBlocks.value,
    {
      id: `pending-${Date.now()}`,
      starts_at: blockStart.value,
      ends_at: blockEnd.value,
      reason: blockReason.value,
      pending: true,
    },
  ];
  clearBlockFormFields();
  showBlockForm.value = false;
};

const removeBlock = async block => {
  if (block.pending) {
    pendingBlocks.value = pendingBlocks.value.filter(item => item.id !== block.id);
    return;
  }
  await AppointmentCalendarsAPI.deleteBlock(props.calendar.id, block.id);
  await loadBlocks();
};
</script>

<template>
  <woot-modal show :on-close="() => emit('close')" size="large">
    <div class="flex flex-col max-h-[90vh]">
      <div
        class="shrink-0 px-6 pt-4 pb-3 border-b border-slate-100 dark:border-slate-700"
      >
        <h2
          class="mb-0 text-base font-semibold leading-5 text-slate-800 dark:text-slate-50"
        >
          {{ modalTitle }}
        </h2>
        <p
          v-if="modalHint"
          class="mb-0 mt-1 text-xs leading-4 text-slate-500 dark:text-slate-400"
        >
          {{ modalHint }}
        </p>
      </div>

      <div
        class="flex flex-1 min-h-0 border-t border-slate-100 dark:border-slate-700"
      >
        <aside
          class="hidden md:flex w-52 shrink-0 flex-col gap-1 p-3 bg-slate-25 dark:bg-slate-900 border-r border-slate-100 dark:border-slate-700"
        >
          <button
            v-for="section in SECTIONS"
            :key="section.id"
            type="button"
            :class="navItemClass(activeSection === section.id)"
            @click="scrollToSection(section.id)"
          >
            <fluent-icon
              :icon="section.icon"
              class="min-w-[1rem] mr-1.5 rtl:mr-0 rtl:ml-1.5"
              size="14"
            />
            {{ $t(section.label) }}
          </button>
        </aside>

        <div
          class="flex-1 min-w-0 overflow-y-auto px-6 py-5 space-y-8"
        >
          <section ref="infoSection" class="space-y-4">
            <div>
              <h3
                class="mb-1 text-sm font-semibold text-slate-900 dark:text-white"
              >
                {{ $t('APPOINTMENT.SECTION_INFO') }}
              </h3>
              <p class="mb-0 text-xs text-slate-500 dark:text-slate-400">
                {{ $t('APPOINTMENT.SECTION_INFO_HINT') }}
              </p>
            </div>
            <div class="grid grid-cols-1 lg:grid-cols-3 gap-3">
              <woot-input
                v-model="name"
                :label="$t('APPOINTMENT.NAME')"
                type="text"
                :placeholder="$t('APPOINTMENT.NAME_PLACEHOLDER')"
              />
              <label
                class="text-sm font-medium text-slate-700 dark:text-slate-200"
              >
                {{ $t('APPOINTMENT.TIMEZONE') }}
                <select
                  v-model="timezone"
                  class="mt-1 block w-full rounded-md border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-800 px-3 py-2 text-sm"
                >
                  <option v-for="zone in TIME_ZONES" :key="zone" :value="zone">
                    {{ zone }}
                  </option>
                </select>
              </label>
              <label
                class="text-sm font-medium text-slate-700 dark:text-slate-200"
              >
                {{ $t('APPOINTMENT.VISIBILITY') }}
                <select
                  v-model="visibility"
                  class="mt-1 block w-full rounded-md border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-800 px-3 py-2 text-sm"
                >
                  <option value="account">
                    {{ $t('APPOINTMENT.VISIBILITY_ACCOUNT') }}
                  </option>
                  <option value="restricted">
                    {{ $t('APPOINTMENT.VISIBILITY_RESTRICTED') }}
                  </option>
                </select>
              </label>
            </div>

            <label class="input-container mb-0">
              <span class="text-sm font-medium text-slate-700 dark:text-slate-200">
                {{ $t('APPOINTMENT.INBOXES') }}
              </span>
              <p class="mb-0 mt-1 text-xs text-slate-500 dark:text-slate-400">
                {{ $t('APPOINTMENT.INBOXES_HINT') }}
              </p>
              <div class="multiselect-wrap--small w-full mt-1">
                <multiselect
                  v-model="selectedInboxes"
                  class="no-margin"
                  :options="inboxes"
                  track-by="id"
                  label="name"
                  :multiple="true"
                  :close-on-select="false"
                  :clear-on-select="false"
                  :hide-selected="true"
                  :placeholder="$t('APPOINTMENT.INBOXES_PLACEHOLDER')"
                  selected-label
                  :select-label="$t('FORMS.MULTISELECT.ENTER_TO_SELECT')"
                  :deselect-label="$t('FORMS.MULTISELECT.ENTER_TO_REMOVE')"
                  @input="onInboxesChange"
                />
              </div>
            </label>

            <div v-if="visibility === 'restricted'">
              <p
                class="mb-2 text-sm font-medium text-slate-700 dark:text-slate-200"
              >
                {{ $t('APPOINTMENT.MEMBERS') }}
              </p>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                <label
                  v-for="agent in agents"
                  :key="agent.id"
                  class="flex items-center gap-2 px-3 py-2 rounded-lg border border-slate-200 dark:border-slate-700 text-sm text-slate-700 dark:text-slate-200"
                >
                  <input
                    v-model="memberIds"
                    type="checkbox"
                    :value="agent.id"
                  />
                  {{ agent.name }}
                </label>
              </div>
            </div>
          </section>

          <section ref="hoursSection" class="space-y-4">
            <div class="flex items-end justify-between gap-3">
              <div>
                <h3
                  class="mb-1 text-sm font-semibold text-slate-900 dark:text-white"
                >
                  {{ $t('APPOINTMENT.HOURS') }}
                </h3>
                <p class="mb-0 text-xs text-slate-500 dark:text-slate-400">
                  {{ $t('APPOINTMENT.HOURS_HINT') }}
                </p>
              </div>
              <woot-button
                size="small"
                variant="smooth"
                color-scheme="secondary"
                icon="copy"
                @click.prevent="applyWeekdays"
              >
                {{ $t('APPOINTMENT.APPLY_WEEKDAYS') }}
              </woot-button>
            </div>

            <div class="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-7 gap-2">
              <div
                v-for="slot in timeSlots"
                :key="slot.day"
                class="rounded-xl border p-2"
                :class="
                  isDayEnabled(slot)
                    ? 'border-2 border-woot-500 dark:border-woot-500 bg-white dark:bg-slate-800'
                    : 'border border-slate-200 dark:border-slate-700 bg-slate-50 dark:bg-slate-900'
                "
              >
                <div class="flex items-center justify-between gap-1 mb-2">
                  <span
                    class="text-xs font-semibold text-slate-800 dark:text-slate-100"
                    :title="weekdayLabel(slot.day)"
                  >
                    {{ weekdayShort(slot.day) }}
                  </span>
                  <woot-switch
                    size="small"
                    :value="isDayEnabled(slot)"
                    @input="enabled => toggleDay(slot, enabled)"
                  />
                </div>
                <div v-if="isDayEnabled(slot)" class="space-y-1">
                  <input
                    :value="toClock(slot.from)"
                    type="time"
                    class="block w-full rounded-md border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-900 px-1 py-1 text-xs"
                    @input="event => updateDayTime(slot, 'from', event.target.value)"
                  />
                  <input
                    :value="toClock(slot.to)"
                    type="time"
                    class="block w-full rounded-md border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-900 px-1 py-1 text-xs"
                    @input="event => updateDayTime(slot, 'to', event.target.value)"
                  />
                  <p
                    v-if="!slot.valid"
                    class="mb-0 text-xxs text-red-500"
                  >
                    {{ $t('APPOINTMENT.HOURS_INVALID') }}
                  </p>
                </div>
                <p
                  v-else
                  class="mb-0 text-xs text-slate-500 dark:text-slate-400"
                >
                  {{ $t('APPOINTMENT.CLOSED') }}
                </p>
              </div>
            </div>

            <div class="grid grid-cols-2 lg:grid-cols-5 gap-3">
              <woot-input
                v-model="interval"
                :label="$t('APPOINTMENT.INTERVAL')"
                type="number"
                min="5"
              />
              <woot-input
                v-model="duration"
                :label="$t('APPOINTMENT.DURATION')"
                type="number"
                min="5"
              />
              <woot-input
                v-model="capacity"
                :label="$t('APPOINTMENT.CAPACITY')"
                type="number"
                min="1"
              />
              <woot-input
                v-model="minAdvance"
                :label="$t('APPOINTMENT.MIN_ADVANCE')"
                type="number"
                min="0"
                :help-text="$t('APPOINTMENT.MIN_ADVANCE_HINT')"
              />
              <woot-input
                v-model="maxAdvance"
                :label="$t('APPOINTMENT.MAX_ADVANCE')"
                type="number"
                min="1"
              />
            </div>
          </section>

          <section ref="blocksSection" class="space-y-3">
            <div class="flex items-end justify-between gap-3">
              <div>
                <h3
                  class="mb-1 text-sm font-semibold text-slate-900 dark:text-white"
                >
                  {{ $t('APPOINTMENT.BLOCKS') }}
                </h3>
                <p class="mb-0 text-xs text-slate-500 dark:text-slate-400">
                  {{ $t('APPOINTMENT.BLOCKS_HINT') }}
                </p>
              </div>
              <woot-button
                v-if="!showBlockForm"
                size="small"
                variant="smooth"
                color-scheme="secondary"
                icon="add"
                @click.prevent="openBlockForm"
              >
                {{ $t('APPOINTMENT.ADD_BLOCK') }}
              </woot-button>
            </div>

            <div
              v-if="!visibleBlocks.length && !showBlockForm"
              class="flex items-center gap-2 px-3 py-3 rounded-xl border border-slate-200 dark:border-slate-700 bg-slate-50 dark:bg-slate-900 text-sm text-slate-500 dark:text-slate-400"
            >
              <fluent-icon icon="calendar" size="16" />
              {{ $t('APPOINTMENT.BLOCKS_EMPTY') }}
            </div>
            <div
              v-for="block in visibleBlocks"
              :key="block.id"
              class="flex items-center justify-between gap-3 px-3 py-2 rounded-xl border border-slate-200 dark:border-slate-700"
            >
              <div class="min-w-0">
                <p class="mb-0 text-sm text-slate-800 dark:text-slate-100">
                  {{ formatBlockTime(block.starts_at) }}
                  →
                  {{ formatBlockTime(block.ends_at) }}
                </p>
                <p
                  v-if="block.reason"
                  class="mb-0 text-xs text-slate-500 dark:text-slate-400"
                >
                  {{ block.reason }}
                </p>
              </div>
              <woot-button
                size="tiny"
                variant="clear"
                color-scheme="alert"
                @click.prevent="removeBlock(block)"
              >
                {{ $t('APPOINTMENT.REMOVE') }}
              </woot-button>
            </div>

            <div
              v-if="showBlockForm"
              class="space-y-3 rounded-xl border border-slate-200 dark:border-slate-700 p-3"
            >
              <div class="grid grid-cols-1 md:grid-cols-2 gap-3">
                <label
                  class="text-sm font-medium text-slate-700 dark:text-slate-200"
                >
                  {{ $t('APPOINTMENT.BLOCK_START') }}
                  <input
                    v-model="blockStart"
                    type="datetime-local"
                    class="mt-1 block w-full rounded-md border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-800 px-3 py-2 text-sm"
                  />
                </label>
                <label
                  class="text-sm font-medium text-slate-700 dark:text-slate-200"
                >
                  {{ $t('APPOINTMENT.BLOCK_END') }}
                  <input
                    v-model="blockEnd"
                    type="datetime-local"
                    class="mt-1 block w-full rounded-md border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-800 px-3 py-2 text-sm"
                  />
                </label>
              </div>
              <woot-input
                v-model="blockReason"
                :label="$t('APPOINTMENT.BLOCK_REASON')"
                type="text"
              />
              <div class="flex items-center justify-end gap-2">
                <woot-button
                  variant="clear"
                  type="button"
                  @click.prevent="cancelBlockForm"
                >
                  {{ $t('APPOINTMENT.CANCEL') }}
                </woot-button>
                <woot-button
                  size="small"
                  icon="add"
                  type="button"
                  :is-disabled="!blockStart || !blockEnd"
                  @click.prevent="addBlock"
                >
                  {{ $t('APPOINTMENT.ADD_BLOCK') }}
                </woot-button>
              </div>
            </div>
          </section>
        </div>
      </div>

      <div
        class="flex items-center justify-between gap-3 px-6 py-3 border-t border-slate-100 dark:border-slate-700"
      >
        <p class="mb-0 text-xs text-slate-500 dark:text-slate-400">
          {{ $t('APPOINTMENT.SAVE_HINT') }}
        </p>
        <div class="flex items-center gap-2">
          <woot-button variant="clear" type="button" @click.prevent="emit('close')">
            {{ $t('APPOINTMENT.CANCEL') }}
          </woot-button>
          <woot-button
            :is-loading="saving"
            :is-disabled="!canSave"
            @click="save"
          >
            {{ $t('APPOINTMENT.SAVE') }}
          </woot-button>
        </div>
      </div>
    </div>
  </woot-modal>
</template>
