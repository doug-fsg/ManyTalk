<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useRoute, useRouter } from 'dashboard/composables/route';
import { useStore, useStoreGetters } from 'dashboard/composables/store';
import { useI18n } from 'dashboard/composables/useI18n';
import { useAlert } from 'dashboard/composables';
import EmptyState from 'dashboard/components/widgets/EmptyState.vue';
import Spinner from 'shared/components/Spinner.vue';
import AppointmentCalendarEditor from './AppointmentCalendarEditor.vue';

const store = useStore();
const getters = useStoreGetters();
const route = useRoute();
const router = useRouter();
const { t } = useI18n();

const showEditor = ref(false);
const editingCalendar = ref(null);

const records = computed(
  () => getters['appointmentCalendars/getCalendars'].value
);
const uiFlags = computed(
  () => getters['appointmentCalendars/getUIFlags'].value
);
const isAdmin = computed(
  () => getters.getCurrentRole.value === 'administrator'
);

const load = () => store.dispatch('appointmentCalendars/get');

const openNew = () => {
  editingCalendar.value = null;
  showEditor.value = true;
};

const openEdit = calendar => {
  editingCalendar.value = calendar;
  showEditor.value = true;
};

const closeEditor = () => {
  showEditor.value = false;
  editingCalendar.value = null;
  if (route.query.new) {
    router.replace({
      name: 'activities_view',
      params: { accountId: route.params.accountId },
      query: { panel: 'hours' },
    });
  }
};

const onSaved = () => {
  closeEditor();
  load();
};

const deactivate = async calendar => {
  try {
    await store.dispatch('appointmentCalendars/delete', calendar.id);
    useAlert(t('APPOINTMENT.DEACTIVATE_SUCCESS'));
    load();
  } catch (error) {
    const message = error && error.response && error.response.data
      ? error.response.data.error
      : null;
    useAlert(message || t('APPOINTMENT.FUTURE_BOOKINGS'));
  }
};

const openCalendar = () => {
  router.push({
    name: 'activities_view',
    params: { accountId: route.params.accountId },
  });
};

const maybeOpenNew = () => {
  if (isAdmin.value && route.query.new === '1') {
    openNew();
  }
};

onMounted(() => {
  load();
  maybeOpenNew();
});

watch(
  () => route.query.new,
  () => maybeOpenNew()
);
</script>

<template>
  <div class="flex flex-col h-full min-h-0 bg-slate-50 dark:bg-slate-900">
    <div
      class="bg-white dark:bg-slate-800 border-b border-slate-200 dark:border-slate-700 px-6 py-3"
    >
      <div class="flex items-center justify-between gap-4">
        <div class="min-w-0">
          <h2 class="text-lg font-semibold text-slate-900 dark:text-white mb-0">
            {{ $t('APPOINTMENT.HEADER') }}
          </h2>
          <p class="text-sm text-slate-600 dark:text-slate-300 mb-0">
            {{ $t('APPOINTMENT.DESCRIPTION') }}
          </p>
        </div>
        <div class="flex items-center gap-2 shrink-0">
          <woot-button
            variant="smooth"
            color-scheme="secondary"
            size="small"
            @click="openCalendar"
          >
            {{ $t('APPOINTMENT.OPEN_CALENDAR') }}
          </woot-button>
          <woot-button
            v-if="isAdmin"
            icon="add-circle"
            size="small"
            color-scheme="success"
            @click="openNew"
          >
            {{ $t('APPOINTMENT.CREATE') }}
          </woot-button>
        </div>
      </div>
    </div>

    <div class="flex-1 min-h-0 overflow-y-auto px-6 py-6">
      <div
        v-if="uiFlags.isFetching"
        class="flex items-center justify-center py-16"
      >
        <spinner />
      </div>
      <EmptyState
        v-else-if="!records.length"
        :title="$t('APPOINTMENT.EMPTY_TITLE')"
        :message="$t('APPOINTMENT.EMPTY')"
      >
        <woot-button v-if="isAdmin" @click="openNew">
          {{ $t('APPOINTMENT.CREATE') }}
        </woot-button>
      </EmptyState>
      <div v-else class="space-y-2">
        <div
          v-for="calendar in records"
          :key="calendar.id"
          class="flex items-center justify-between p-4 rounded-xl border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800"
        >
          <div>
            <p class="text-sm font-medium text-slate-900 dark:text-white mb-0">
              {{ calendar.name }}
            </p>
            <p class="text-xs text-slate-500 dark:text-slate-400 mb-0">
              {{ calendar.timezone }}
              ·
              {{
                calendar.visibility === 'restricted'
                  ? $t('APPOINTMENT.VISIBILITY_RESTRICTED')
                  : $t('APPOINTMENT.VISIBILITY_ACCOUNT')
              }}
              ·
              {{
                calendar.status === 'active'
                  ? $t('APPOINTMENT.STATUS_ACTIVE')
                  : $t('APPOINTMENT.STATUS_INACTIVE')
              }}
            </p>
          </div>
          <div class="flex items-center gap-2">
            <woot-button
              v-if="isAdmin"
              size="small"
              variant="smooth"
              @click="openEdit(calendar)"
            >
              {{ $t('APPOINTMENT.EDIT') }}
            </woot-button>
            <woot-button
              v-if="isAdmin && calendar.status === 'active'"
              size="small"
              variant="smooth"
              color-scheme="alert"
              @click="deactivate(calendar)"
            >
              {{ $t('APPOINTMENT.STATUS_INACTIVE') }}
            </woot-button>
          </div>
        </div>
      </div>
    </div>

    <AppointmentCalendarEditor
      v-if="showEditor"
      :calendar="editingCalendar"
      @close="closeEditor"
      @saved="onSaved"
    />
  </div>
</template>
