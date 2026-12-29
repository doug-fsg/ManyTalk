/* global axios */
import ApiClient from './ApiClient';

class AppointmentBookingsAPI extends ApiClient {
  constructor() {
    super('appointment_bookings', { accountScoped: true });
  }

  get(params = {}) {
    return axios.get(this.url, { params });
  }

  cancel(id) {
    return axios.post(`${this.url}/${id}/cancel`);
  }

  reschedule(id, startsAt) {
    return axios.post(`${this.url}/${id}/reschedule`, { starts_at: startsAt });
  }
}

export default new AppointmentBookingsAPI();
