import * as MutationHelpers from 'shared/helpers/vuex/mutationHelpers';
import types from '../mutation-types';
import AppointmentCalendarsAPI from '../../api/appointmentCalendars';
import AppointmentBookingsAPI from '../../api/appointmentBookings';

export const state = {
  records: [],
  bookings: [],
  filters: {
    type: 'all',
    status: 'all',
    calendarId: 'all',
  },
  createIntent: null,
  lastBookingParams: {},
  uiFlags: {
    isFetching: false,
    isCreating: false,
    isUpdating: false,
    fetchError: false,
  },
};

export const getters = {
  getCalendars(_state) {
    return _state.records;
  },
  getBookings(_state) {
    return _state.bookings;
  },
  getFilters(_state) {
    return _state.filters;
  },
  getCreateIntent(_state) {
    return _state.createIntent;
  },
  getUIFlags(_state) {
    return _state.uiFlags;
  },
};

const payloadFrom = response => response.data.payload || response.data;

export const actions = {
  get: async ({ commit }) => {
    commit(types.SET_APPOINTMENT_CALENDAR_UI_FLAG, { isFetching: true, fetchError: false });
    try {
      const response = await AppointmentCalendarsAPI.get();
      commit(types.SET_APPOINTMENT_CALENDARS, response.data.payload || []);
    } catch (error) {
      commit(types.SET_APPOINTMENT_CALENDAR_UI_FLAG, { fetchError: true });
    } finally {
      commit(types.SET_APPOINTMENT_CALENDAR_UI_FLAG, { isFetching: false });
    }
  },
  create: async ({ commit }, payload) => {
    commit(types.SET_APPOINTMENT_CALENDAR_UI_FLAG, { isCreating: true });
    try {
      const response = await AppointmentCalendarsAPI.create({ appointment_calendar: payload });
      const record = payloadFrom(response);
      commit(types.ADD_APPOINTMENT_CALENDAR, record);
      return record;
    } finally {
      commit(types.SET_APPOINTMENT_CALENDAR_UI_FLAG, { isCreating: false });
    }
  },
  update: async ({ commit }, { id, ...payload }) => {
    commit(types.SET_APPOINTMENT_CALENDAR_UI_FLAG, { isUpdating: true });
    try {
      const response = await AppointmentCalendarsAPI.update(id, { appointment_calendar: payload });
      const record = payloadFrom(response);
      commit(types.EDIT_APPOINTMENT_CALENDAR, record);
      return record;
    } finally {
      commit(types.SET_APPOINTMENT_CALENDAR_UI_FLAG, { isUpdating: false });
    }
  },
  delete: async ({ commit }, id) => {
    await AppointmentCalendarsAPI.delete(id);
    commit(types.DELETE_APPOINTMENT_CALENDAR, id);
  },
  getBookings: async ({ commit, state }, params = {}) => {
    const query = Object.keys(params).length ? params : state.lastBookingParams;
    commit('SET_CALENDAR_BOOKING_PARAMS', query);
    const response = await AppointmentBookingsAPI.get(query);
    commit(types.SET_APPOINTMENT_BOOKINGS, response.data.payload || []);
    return response.data.payload || [];
  },
  createBooking: async ({ dispatch }, payload) => {
    await AppointmentBookingsAPI.create({ appointment_booking: payload });
    await dispatch('getBookings');
  },
  cancelBooking: async ({ dispatch }, id) => {
    await AppointmentBookingsAPI.cancel(id);
    await dispatch('getBookings');
  },
  rescheduleBooking: async ({ dispatch }, { id, startsAt }) => {
    await AppointmentBookingsAPI.reschedule(id, startsAt);
    await dispatch('getBookings');
  },
  setFilters: ({ commit }, filters) => {
    commit(types.SET_CALENDAR_FILTERS, filters);
  },
  setCreateIntent: ({ commit }, intent) => {
    commit('SET_CALENDAR_CREATE_INTENT', intent);
  },
};

export const mutations = {
  [types.SET_APPOINTMENT_CALENDAR_UI_FLAG](_state, data) {
    _state.uiFlags = { ..._state.uiFlags, ...data };
  },
  [types.SET_APPOINTMENT_CALENDARS]: MutationHelpers.set,
  [types.ADD_APPOINTMENT_CALENDAR]: MutationHelpers.create,
  [types.EDIT_APPOINTMENT_CALENDAR]: MutationHelpers.update,
  [types.DELETE_APPOINTMENT_CALENDAR]: MutationHelpers.destroy,
  [types.SET_APPOINTMENT_BOOKINGS](_state, data) {
    _state.bookings = data;
  },
  [types.SET_CALENDAR_FILTERS](_state, data) {
    _state.filters = { ..._state.filters, ...data };
  },
  SET_CALENDAR_CREATE_INTENT(_state, intent) {
    _state.createIntent = intent;
  },
  SET_CALENDAR_BOOKING_PARAMS(_state, params) {
    _state.lastBookingParams = params || {};
  },
};

export default {
  namespaced: true,
  actions,
  state,
  getters,
  mutations,
};
