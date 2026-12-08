import { frontendURL } from '../../../../helper/URLHelper';
import store from '../../../../store';
import { FEATURE_FLAGS } from '../../../../featureFlags';

const SettingsWrapper = () => import('../SettingsWrapper.vue');
const Index = () => import('./Index.vue');
const Show = () => import('./Show.vue');

function monitorsEnabled(accountId) {
  const id = Number(accountId);
  const enabled = feature =>
    store.getters['accounts/isFeatureEnabledonAccount'](id, feature);

  return (
    enabled(FEATURE_FLAGS.CONVERSATION_MONITORS) &&
    enabled(FEATURE_FLAGS.ATENDIMENTO_IA_NATIVO)
  );
}

function guardMonitors(to, _from, next) {
  next(monitorsEnabled(to.params.accountId) ? undefined : false);
}

const monitorRoutes = [
  {
    path: frontendURL('accounts/:accountId/settings/monitors'),
    component: SettingsWrapper,
    children: [
      {
        path: '',
        name: 'settings_monitors_index',
        component: Index,
        meta: {
          permissions: ['administrator'],
        },
        beforeEnter: guardMonitors,
      },
      {
        path: ':monitorId',
        name: 'settings_monitors_show',
        component: Show,
        meta: {
          permissions: ['administrator'],
        },
        beforeEnter: guardMonitors,
      },
    ],
  },
  {
    path: frontendURL('accounts/:accountId/reports/monitors'),
    redirect: to => ({
      name: 'settings_monitors_index',
      params: { accountId: to.params.accountId },
    }),
  },
  {
    path: frontendURL('accounts/:accountId/reports/monitors/:monitorId'),
    redirect: to => ({
      name: 'settings_monitors_show',
      params: {
        accountId: to.params.accountId,
        monitorId: to.params.monitorId,
      },
    }),
  },
];

export default {
  routes: monitorRoutes,
};