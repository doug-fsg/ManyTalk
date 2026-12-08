import { ref } from 'vue';

export function useAbortableRequest() {
  const isPending = ref(false);
  let controller = null;

  const abort = () => {
    controller?.abort();
    controller = null;
  };

  const run = async request => {
    abort();
    controller = new AbortController();
    isPending.value = true;
    try {
      return await request(controller.signal);
    } catch (error) {
      if (error?.code === 'ERR_CANCELED' || error?.name === 'CanceledError') {
        return null;
      }
      throw error;
    } finally {
      isPending.value = false;
    }
  };

  return { run, abort, isPending };
}