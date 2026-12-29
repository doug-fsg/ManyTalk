/* global axios */
import ApiClient from './ApiClient';

class AppointmentCalendarsAPI extends ApiClient {
  constructor() {
    super('appointment_calendars', { accountScoped: true });
  }

  availability(id, params = {}) {
    return axios.get(`${this.url}/${id}/availability`, { params });
  }

  getBlocks(id) {
    return axios.get(`${this.url}/${id}/blocks`);
  }

  createBlock(id, payload) {
    return axios.post(`${this.url}/${id}/blocks`, { appointment_block: payload });
  }

  deleteBlock(id, blockId) {
    return axios.delete(`${this.url}/${id}/blocks/${blockId}`);
  }
}

export default new AppointmentCalendarsAPI();
