/* global axios */
import ApiClient from './ApiClient';

class ConversationMonitorsAPI extends ApiClient {
  constructor() {
    super('conversation_monitors', { accountScoped: true });
  }

  get(params, signal) {
    return axios.get(this.url, { params, signal });
  }

  timeseries(id, params, signal) {
    return axios.get(`${this.url}/${id}/timeseries`, { params, signal });
  }

  conversations(monitorId, params, signal) {
    const id = typeof monitorId === 'object' ? monitorId.monitorId : monitorId;
    return axios.get(`${this.url}/${id}/conversations`, { params, signal });
  }

  preview(condition) {
    return axios.post(`${this.url}/preview`, { condition });
  }

  previewStatus(token) {
    return axios.get(`${this.url}/preview/${token}`);
  }

  scanEstimate(monitorId, params) {
    return axios.get(`${this.url}/${monitorId}/scan_estimate`, { params });
  }

  createScan(monitorId, data) {
    return axios.post(`${this.url}/${monitorId}/scans`, data);
  }

  showScan(monitorId, scanId) {
    return axios.get(`${this.url}/${monitorId}/scans/${scanId}`);
  }
}

export default new ConversationMonitorsAPI();