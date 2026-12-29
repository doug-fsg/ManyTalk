<script setup>
import { computed, onMounted } from 'vue';
import { useStore } from 'dashboard/composables/store';
import { useI18n } from 'dashboard/composables/useI18n';

const MESSAGE_FIELDS = [
  {
    key: 'menu_title',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_MENU_TITLE',
    group: 'menu',
  },
  {
    key: 'menu_footer',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_MENU_FOOTER',
    group: 'menu',
  },
  {
    key: 'menu_book',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_MENU_BOOK',
    group: 'menu',
    operation: 'book',
  },
  {
    key: 'menu_list',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_MENU_LIST',
    group: 'menu',
    operation: 'list',
  },
  {
    key: 'menu_cancel',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_MENU_CANCEL',
    group: 'menu',
    operation: 'cancel',
  },
  {
    key: 'menu_reschedule',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_MENU_RESCHEDULE',
    group: 'menu',
    operation: 'reschedule',
  },
  {
    key: 'pick_date',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_PICK_DATE',
    group: 'prompts',
    operations: ['book', 'reschedule'],
  },
  {
    key: 'pick_time',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_PICK_TIME',
    group: 'prompts',
    operations: ['book', 'reschedule'],
  },
  {
    key: 'pick_cancel',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_PICK_CANCEL',
    group: 'prompts',
    operation: 'cancel',
  },
  {
    key: 'pick_reschedule',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_PICK_RESCHEDULE',
    group: 'prompts',
    operation: 'reschedule',
  },
  {
    key: 'no_availability',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_NO_AVAILABILITY',
    group: 'errors',
    operations: ['book', 'reschedule'],
  },
  {
    key: 'calendar_unavailable',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_CALENDAR_UNAVAILABLE',
    group: 'errors',
  },
  {
    key: 'no_slots_day',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_NO_SLOTS_DAY',
    group: 'errors',
    operations: ['book', 'reschedule'],
  },
  {
    key: 'no_bookings',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_NO_BOOKINGS',
    group: 'errors',
    operations: ['list', 'cancel', 'reschedule'],
  },
  {
    key: 'invalid_option',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_INVALID_OPTION',
    group: 'errors',
  },
  {
    key: 'slot_taken',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_SLOT_TAKEN',
    group: 'errors',
    operations: ['book', 'reschedule'],
  },
  {
    key: 'booking_error',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_BOOKING_ERROR',
    group: 'errors',
    operations: ['book', 'reschedule'],
  },
  {
    key: 'cancelled',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_CANCELLED',
    group: 'errors',
    operation: 'cancel',
  },
  {
    key: 'timeout',
    labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_TIMEOUT',
    group: 'errors',
  },
];

const MESSAGE_GROUPS = [
  { key: 'menu', labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_GROUP_MENU' },
  { key: 'prompts', labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_GROUP_PROMPTS' },
  { key: 'errors', labelKey: 'WORKFLOW.EDITOR.SCHEDULING_MSG_GROUP_ERRORS' },
];

const MENU_OPTION_KEYS = {
  book: 'menu_book',
  list: 'menu_list',
  cancel: 'menu_cancel',
  reschedule: 'menu_reschedule',
};

const DEFAULT_MESSAGES = {
  menu_title: 'O que você quer fazer?',
  menu_footer: 'Digite o número da opção.',
  menu_book: 'Reservar horário',
  menu_list: 'Ver meus horários',
  menu_cancel: 'Cancelar reserva',
  menu_reschedule: 'Alterar horário',
  pick_date: 'Escolha o dia',
  pick_time: 'Escolha o horário',
  pick_cancel: 'Qual reserva deseja cancelar?',
  pick_reschedule: 'Qual reserva deseja alterar?',
  no_availability: 'Não há horários disponíveis no momento.',
  calendar_unavailable:
    'Este tipo de horário não está disponível neste atendimento.',
  no_slots_day: 'Não há horários neste dia. Escolha outra data.',
  no_bookings: 'Você não tem reservas futuras.',
  invalid_option: 'Não entendi. Escolha uma opção da lista.',
  slot_taken: 'Esse horário acabou de ser preenchido. Escolha outro.',
  booking_error: 'Não foi possível reservar. Escolha outro horário.',
  cancelled: 'Reserva cancelada.',
  timeout:
    'Não recebemos sua resposta. Quando quiser, envie uma mensagem de novo.',
};

const props = defineProps({
  nodeProps: { type: Object, default: () => ({}) },
  readOnly: { type: Boolean, default: false },
});

const emit = defineEmits(['update-node']);
const { t } = useI18n();
const store = useStore();

const inputClass =
  'w-full text-sm border border-slate-200 dark:border-slate-600 rounded-lg px-3 py-2 bg-white dark:bg-slate-800 text-slate-900 dark:text-slate-100 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-woot-500/30 disabled:opacity-50';
const labelClass =
  'block text-xs font-semibold text-slate-600 dark:text-slate-400 uppercase tracking-wider mb-1.5';

const appointmentCalendars = computed(() =>
  (store.getters['appointmentCalendars/getCalendars'] || []).filter(
    calendar => calendar.status === 'active'
  )
);

const schedulingOperations = computed(() => {
  const ops = props.nodeProps.operations;
  return Array.isArray(ops) && ops.length
    ? ops
    : ['book', 'list', 'cancel', 'reschedule'];
});

const messages = computed(() => props.nodeProps.messages || {});

const showsMenu = computed(() => schedulingOperations.value.length > 1);

const schedulingPreview = computed(() => {
  if (!showsMenu.value) {
    const onlyOperation = schedulingOperations.value[0];
    if (onlyOperation === 'book' || onlyOperation === 'reschedule') {
      return {
        title: messageValue('pick_date'),
        items: [],
        footer: '',
      };
    }
    if (onlyOperation === 'cancel') {
      return {
        title: messageValue('pick_cancel'),
        items: [],
        footer: '',
      };
    }
    return {
      title: messageValue('menu_list'),
      items: [],
      footer: '',
    };
  }

  return {
    title: messageValue('menu_title'),
    items: schedulingOperations.value.map(
      operation => messageValue(MENU_OPTION_KEYS[operation]) || operation
    ),
    footer: messageValue('menu_footer'),
  };
});

const visibleMessageGroups = computed(() =>
  MESSAGE_GROUPS.map(group => ({
    ...group,
    fields: MESSAGE_FIELDS.filter(
      field => field.group === group.key && isMessageFieldVisible(field)
    ),
  })).filter(group => group.fields.length)
);

onMounted(() => {
  store.dispatch('appointmentCalendars/get');
});

const messageValue = key => messages.value[key] || DEFAULT_MESSAGES[key] || '';

const updateProp = (key, value) => emit('update-node', { [key]: value });

const onSchedulingCalendarChange = value => {
  const calendar = appointmentCalendars.value.find(
    item => String(item.id) === String(value)
  );
  emit('update-node', {
    calendar_id: value ? Number(value) : '',
    calendar_name: calendar ? calendar.name : '',
  });
};

const toggleSchedulingOperation = operation => {
  if (props.readOnly) return;
  const current = [...schedulingOperations.value];
  const index = current.indexOf(operation);
  if (index === -1) current.push(operation);
  else if (current.length > 1) current.splice(index, 1);
  updateProp('operations', current);
};

const schedulingOperationLabel = operation => {
  const keys = {
    book: 'WORKFLOW.EDITOR.SCHEDULING_BOOK',
    list: 'WORKFLOW.EDITOR.SCHEDULING_LIST',
    cancel: 'WORKFLOW.EDITOR.SCHEDULING_CANCEL',
    reschedule: 'WORKFLOW.EDITOR.SCHEDULING_RESCHEDULE',
  };
  return t(keys[operation] || 'WORKFLOW.EDITOR.SCHEDULING_BOOK');
};

const onMessageInput = (key, value) => {
  updateProp('messages', { ...messages.value, [key]: value });
};

const isMessageFieldVisible = field => {
  if (field.group === 'menu' && !field.operation) return showsMenu.value;
  if (field.operation) {
    if (field.group === 'menu') {
      return (
        showsMenu.value && schedulingOperations.value.includes(field.operation)
      );
    }
    return schedulingOperations.value.includes(field.operation);
  }
  if (field.operations) {
    return field.operations.some(operation =>
      schedulingOperations.value.includes(operation)
    );
  }
  return true;
};

const menuKeycap = index => {
  const number = index + 1;
  if (number === 10) return '🔟';
  if (number < 1 || number > 9) return String(number);
  return `${number}\uFE0F\u20E3`;
};
</script>

<template>
  <div class="space-y-5">
    <p class="text-xs text-slate-500 dark:text-slate-400">
      {{ $t('WORKFLOW.EDITOR.SCHEDULING_HINT') }}
    </p>
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <div class="space-y-5 min-w-0">
        <div>
          <label :class="labelClass">{{ $t('WORKFLOW.EDITOR.SCHEDULING_CALENDAR') }}</label>
          <select
            :value="nodeProps.calendar_id || ''"
            :disabled="readOnly"
            :class="inputClass"
            @change="onSchedulingCalendarChange($event.target.value)"
          >
            <option value="" disabled>
              {{ $t('WORKFLOW.EDITOR.SCHEDULING_CALENDAR') }}
            </option>
            <option
              v-for="calendar in appointmentCalendars"
              :key="calendar.id"
              :value="calendar.id"
            >
              {{ calendar.name }}
            </option>
          </select>
        </div>
        <div>
          <label :class="labelClass">{{ $t('WORKFLOW.EDITOR.SCHEDULING_OPERATIONS') }}</label>
          <div class="space-y-2">
            <label
              v-for="operation in ['book', 'list', 'cancel', 'reschedule']"
              :key="operation"
              class="flex items-center gap-2 text-sm text-slate-700 dark:text-slate-200"
            >
              <input
                type="checkbox"
                :checked="schedulingOperations.includes(operation)"
                :disabled="readOnly"
                @change="toggleSchedulingOperation(operation)"
              />
              {{ schedulingOperationLabel(operation) }}
            </label>
          </div>
        </div>
        <div>
          <label :class="labelClass">{{ $t('WORKFLOW.EDITOR.SCHEDULING_TIMEOUT') }}</label>
          <p class="text-xs text-slate-500 dark:text-slate-400 mb-1.5">
            {{ $t('WORKFLOW.EDITOR.SCHEDULING_TIMEOUT_HINT') }}
          </p>
          <div class="flex gap-2">
            <input
              type="number"
              min="1"
              :value="nodeProps.duration || 24"
              :disabled="readOnly"
              :class="inputClass"
              @input="updateProp('duration', Number($event.target.value))"
            />
            <select
              :value="nodeProps.unit || 'hours'"
              :disabled="readOnly"
              :class="inputClass"
              @change="updateProp('unit', $event.target.value)"
            >
              <option value="minutes">{{ $t('WORKFLOW.EDITOR.MINUTES') }}</option>
              <option value="hours">{{ $t('WORKFLOW.EDITOR.HOURS') }}</option>
              <option value="days">{{ $t('WORKFLOW.EDITOR.DAYS') }}</option>
            </select>
          </div>
        </div>
        <div class="space-y-4">
          <div>
            <label :class="labelClass">{{ $t('WORKFLOW.EDITOR.SCHEDULING_MESSAGES') }}</label>
            <p class="text-xs text-slate-500 dark:text-slate-400">
              {{ $t('WORKFLOW.EDITOR.SCHEDULING_MESSAGES_HINT') }}
            </p>
          </div>
          <div
            v-for="group in visibleMessageGroups"
            :key="group.key"
            class="space-y-3"
          >
            <p class="text-xs font-semibold text-slate-600 dark:text-slate-400 uppercase tracking-wider">
              {{ $t(group.labelKey) }}
            </p>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div v-for="field in group.fields" :key="field.key">
                <label class="block text-xs text-slate-600 dark:text-slate-400 mb-1">
                  {{ $t(field.labelKey) }}
                </label>
                <textarea
                  :value="messageValue(field.key)"
                  :disabled="readOnly"
                  :class="inputClass"
                  rows="2"
                  maxlength="500"
                  @input="onMessageInput(field.key, $event.target.value)"
                />
              </div>
            </div>
          </div>
        </div>
      </div>
      <div class="min-w-0">
        <div class="lg:sticky lg:top-0 space-y-4 bg-white dark:bg-slate-800">
          <div>
            <label :class="labelClass">{{ $t('WORKFLOW.EDITOR.SCHEDULING_PREVIEW') }}</label>
            <div
              class="rounded-lg border border-slate-200 dark:border-slate-700 p-3 space-y-1 text-sm text-slate-700 dark:text-slate-200"
            >
              <p class="font-medium">{{ schedulingPreview.title }}</p>
              <p
                v-for="(item, index) in schedulingPreview.items"
                :key="`${item}-${index}`"
              >
                {{ menuKeycap(index) }} {{ item }}
              </p>
              <p v-if="schedulingPreview.footer" class="pt-1">
                {{ schedulingPreview.footer }}
              </p>
            </div>
          </div>
          <div class="space-y-1">
            <p class="text-xs text-slate-500 dark:text-slate-400">
              {{ $t('WORKFLOW.EDITOR.BRANCH_SCHEDULING_COMPLETED_HINT') }}
            </p>
            <p class="text-xs text-slate-500 dark:text-slate-400">
              {{ $t('WORKFLOW.EDITOR.BRANCH_SCHEDULING_NONE_HINT') }}
            </p>
            <p class="text-xs text-slate-500 dark:text-slate-400">
              {{ $t('WORKFLOW.EDITOR.BRANCH_SCHEDULING_TIMEOUT_HINT') }}
            </p>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>
