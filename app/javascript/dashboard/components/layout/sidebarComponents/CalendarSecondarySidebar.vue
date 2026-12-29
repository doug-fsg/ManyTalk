<template>
  <div
    class="h-full overflow-auto w-48 flex flex-col bg-white dark:bg-slate-900 border-r dark:border-slate-800/50 rtl:border-r-0 rtl:border-l border-slate-50 text-sm px-2 pb-8"
  >
    <account-context @toggle-accounts="$emit('toggle-accounts')" />
    <div
      v-on-clickaway="closeCreateMenu"
      class="relative px-0 pt-2 pb-1"
    >
      <button
        type="button"
        class="group flex items-center w-full p-2 text-sm font-medium leading-4 rounded-xl
               text-slate-700 dark:text-slate-100
               border border-slate-100 dark:border-slate-800/80
               bg-slate-25/70 dark:bg-slate-800/40
               hover:bg-woot-25/60 dark:hover:bg-slate-800
               hover:border-woot-200 dark:hover:border-woot-700/40
               hover:shadow-sm
               transition-all duration-200 ease-smooth cursor-pointer"
        @click="showCreateMenu = !showCreateMenu"
      >
        <fluent-icon
          icon="add"
          class="min-w-[1rem] mr-1.5 rtl:mr-0 rtl:ml-1.5 text-slate-700 dark:text-slate-100 group-hover:text-woot-500 dark:group-hover:text-woot-400"
          size="14"
        />
        {{ $t('CALENDAR.CREATE') }}
      </button>
      <div
        v-if="showCreateMenu"
        class="absolute left-0 right-0 z-20 mt-1 dropdown-pane dropdown-pane--open"
      >
        <woot-dropdown-menu>
          <woot-dropdown-item>
            <woot-button
              variant="clear"
              color-scheme="secondary"
              size="small"
              icon="add"
              @click="createItem('task')"
            >
              {{ $t('CALENDAR.NEW_TASK') }}
            </woot-button>
          </woot-dropdown-item>
          <woot-dropdown-item>
            <woot-button
              variant="clear"
              color-scheme="secondary"
              size="small"
              icon="send"
              @click="createItem('scheduled_message')"
            >
              {{ $t('CALENDAR.SCHEDULE_MESSAGE') }}
            </woot-button>
          </woot-dropdown-item>
          <woot-dropdown-item v-if="isAdmin">
            <woot-button
              variant="clear"
              color-scheme="secondary"
              size="small"
              icon="calendar-clock"
              @click="createItem('booking')"
            >
              {{ $t('CALENDAR.REGISTER_BOOKING') }}
            </woot-button>
          </woot-dropdown-item>
        </woot-dropdown-menu>
      </div>
    </div>

    <ul class="pt-2 list-none ml-0 mb-0">
      <li class="mt-1">
        <span
          class="px-2 pt-1 my-2 text-sm font-semibold text-slate-700 dark:text-slate-200"
        >
          {{ $t('CALENDAR.SHOW') }}
        </span>
        <ul class="mb-0 ml-0 list-none">
          <li
            v-for="item in showItems"
            :key="item.type"
            class="mt-1"
          >
            <button
              type="button"
              :class="navItemClass(filters.type === item.type)"
              @click="setFilter({ type: item.type, status: item.type === 'booking' ? 'all' : filters.status })"
            >
              <fluent-icon
                :icon="item.icon"
                class="min-w-[1rem] mr-1.5 rtl:mr-0 rtl:ml-1.5"
                size="14"
              />
              {{ $t(item.label) }}
            </button>
          </li>
        </ul>
      </li>

      <li v-if="showStatus" class="mt-1">
        <span
          class="px-2 pt-1 my-2 text-sm font-semibold text-slate-700 dark:text-slate-200"
        >
          {{ $t('CALENDAR.STATUS') }}
        </span>
        <ul class="mb-0 ml-0 list-none">
          <li class="mt-1">
            <button
              type="button"
              :class="navItemClass(filters.status === 'pending')"
              @click="setFilter({ status: 'pending' })"
            >
              <fluent-icon
                icon="clock"
                class="min-w-[1rem] mr-1.5 rtl:mr-0 rtl:ml-1.5"
                size="14"
              />
              {{ $t('CALENDAR.PENDING') }}
            </button>
          </li>
          <li class="mt-1">
            <button
              type="button"
              :class="navItemClass(filters.status === 'overdue')"
              @click="setFilter({ status: 'overdue' })"
            >
              <fluent-icon
                icon="warning"
                class="min-w-[1rem] mr-1.5 rtl:mr-0 rtl:ml-1.5"
                size="14"
              />
              {{ $t('CALENDAR.OVERDUE') }}
            </button>
          </li>
        </ul>
      </li>

      <li class="mt-1">
        <div class="flex justify-between">
          <span
            class="px-2 pt-1 my-2 text-sm font-semibold text-slate-700 dark:text-slate-200"
          >
            {{ $t('CALENDAR.TYPES') }}
          </span>
          <div v-if="isAdmin" class="flex items-center">
            <woot-button
              size="tiny"
              variant="clear"
              color-scheme="secondary"
              icon="add"
              class="p-0 ml-2"
              :title="$t('APPOINTMENT.CREATE')"
              @click="openHoursPanel(true)"
            />
          </div>
        </div>
        <ul class="mb-0 ml-0 list-none">
          <li class="mt-1">
            <button
              type="button"
              :class="navItemClass(filters.calendarId === 'all' && !isHoursPanel)"
              @click="selectCalendar('all')"
            >
              <fluent-icon
                icon="calendar"
                class="min-w-[1rem] mr-1.5 rtl:mr-0 rtl:ml-1.5"
                size="14"
              />
              {{ $t('CALENDAR.ALL_TYPES') }}
            </button>
          </li>
          <li
            v-for="calendar in calendars"
            :key="calendar.id"
            class="mt-1"
          >
            <button
              type="button"
              :class="navItemClass(String(filters.calendarId) === String(calendar.id) && !isHoursPanel)"
              @click="selectCalendar(calendar.id)"
            >
              <fluent-icon
                icon="calendar-clock"
                class="min-w-[1rem] mr-1.5 rtl:mr-0 rtl:ml-1.5"
                size="14"
              />
              <span class="truncate">{{ calendar.name }}</span>
            </button>
          </li>
        </ul>
        <div class="pl-1">
          <woot-button
            size="tiny"
            variant="clear"
            color-scheme="secondary"
            icon="settings"
            @click="openHoursPanel(false)"
          >
            {{ $t('CALENDAR.CONFIGURE') }}
          </woot-button>
        </div>
      </li>
    </ul>
  </div>
</template>

<script>
import { mapGetters } from 'vuex';
import { mixin as clickaway } from 'vue-clickaway';
import { useAdmin } from 'dashboard/composables/useAdmin';
import AccountContext from './AccountContext.vue';
import WootDropdownMenu from 'shared/components/ui/dropdown/DropdownMenu.vue';
import WootDropdownItem from 'shared/components/ui/dropdown/DropdownItem.vue';

export default {
  components: {
    AccountContext,
    WootDropdownMenu,
    WootDropdownItem,
  },
  mixins: [clickaway],
  setup() {
    const { isAdmin } = useAdmin();
    return { isAdmin };
  },
  data() {
    return {
      showCreateMenu: false,
      showItems: [
        { type: 'all', icon: 'calendar', label: 'CALENDAR.ALL' },
        { type: 'booking', icon: 'calendar-clock', label: 'CALENDAR.BOOKINGS' },
        { type: 'task', icon: 'clipboard', label: 'CALENDAR.TASKS' },
        {
          type: 'scheduled_message',
          icon: 'send',
          label: 'CALENDAR.MESSAGES',
        },
      ],
    };
  },
  computed: {
    ...mapGetters({
      calendars: 'appointmentCalendars/getCalendars',
      filters: 'appointmentCalendars/getFilters',
    }),
    showStatus() {
      return this.filters.type !== 'booking';
    },
    isHoursPanel() {
      return this.$route.query.panel === 'hours';
    },
  },
  mounted() {
    this.$store.dispatch('appointmentCalendars/get');
  },
  methods: {
    navItemClass(active) {
      return [
        'flex items-center w-full p-2 m-0 text-sm font-medium leading-4 rounded-xl text-left transition-all duration-200 ease-smooth',
        active
          ? 'bg-woot-25 dark:bg-slate-800 text-woot-500 dark:text-woot-500 hover:text-woot-500 dark:hover:text-woot-500'
          : 'text-slate-700 dark:text-slate-100 hover:bg-slate-25 dark:hover:bg-slate-800 hover:text-slate-700 dark:hover:text-slate-100',
      ];
    },
    closeCreateMenu() {
      this.showCreateMenu = false;
    },
    createItem(intent) {
      this.showCreateMenu = false;
      this.openCalendarView();
      this.$store.dispatch('appointmentCalendars/setCreateIntent', intent);
    },
    setFilter(patch) {
      this.openCalendarView();
      this.$store.dispatch('appointmentCalendars/setFilters', patch);
    },
    selectCalendar(calendarId) {
      this.setFilter({
        calendarId,
        type: calendarId === 'all' ? this.filters.type : 'booking',
      });
    },
    openCalendarView() {
      if (!this.isHoursPanel) return;
      this.$router.push({
        name: 'activities_view',
        params: { accountId: this.$route.params.accountId },
      });
    },
    openHoursPanel(createNew) {
      this.$router.push({
        name: 'activities_view',
        params: { accountId: this.$route.params.accountId },
        query: createNew ? { panel: 'hours', new: '1' } : { panel: 'hours' },
      });
    },
  },
};
</script>
