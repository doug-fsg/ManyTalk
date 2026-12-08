import { onBeforeUnmount } from 'vue';
import { useIntervalFn, useThrottleFn } from '@vueuse/core';

const REFRESH_INTERVAL_MS = 30000;
const REFRESH_THROTTLE_MS = 2000;

export function useMonitorRefresh(refresh, { onDeleted } = {}) {
  let isActive = true;
  const isVisible = () => document.visibilityState === 'visible';
  const refreshIfVisible = () => {
    if (isActive && isVisible()) refresh();
  };
  const throttledRefresh = useThrottleFn(refreshIfVisible, REFRESH_THROTTLE_MS, true);

  useIntervalFn(refreshIfVisible, REFRESH_INTERVAL_MS);

  const onFocus = useThrottleFn(refresh, REFRESH_THROTTLE_MS);
  window.addEventListener('focus', onFocus);
  document.addEventListener('visibilitychange', () => {
    if (isVisible()) onFocus();
  });

  onBeforeUnmount(() => {
    isActive = false;
    window.removeEventListener('focus', onFocus);
    if (onDeleted) {
      // placeholder for parity with upstream websocket hooks
    }
  });

  return { throttledRefresh };
}