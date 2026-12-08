<script setup>
import { computed, getCurrentInstance, nextTick, onActivated, ref, watch } from 'vue';
import { useI18n } from 'dashboard/composables/useI18n';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import TableFooter from 'dashboard/components/widgets/TableFooter.vue';
import ConversationMonitorsAPI from 'dashboard/api/conversationMonitors';
import MonitorActionDialog from './MonitorActionDialog.vue';
import MonitorCreateDialog from './MonitorCreateDialog.vue';
import MonitorListItem from './MonitorListItem.vue';
import MonitorTemplateCard from './MonitorTemplateCard.vue';
import MonitorUsageWarning from './MonitorUsageWarning.vue';
import { MONITOR_TEMPLATES, FEATURED_TEMPLATE_ID } from './monitorTemplates';
import { PAGE_SIZE } from './constants';
import { useMonitorRefresh } from './useMonitorRefresh';

const { t } = useI18n();
const { proxy } = getCurrentInstance();
const { run, isPending } = useAbortableRequest();

const monitors = ref([]);
const meta = ref({ total_count: 0, configured: true, usage: null });
const loaded = ref(false);
const hasError = ref(false);
const activeSection = ref('monitors');
const formRef = ref(null);
const actionDialog = ref(null);
const notice = ref('');

const page = computed({
  get: () => Number(proxy.$route.query.page) || 1,
  set: value =>
    proxy.$router.replace({
      query: { ...proxy.$route.query, page: value > 1 ? value : undefined },
    }),
});

const templates = computed(() =>
  MONITOR_TEMPLATES.map(template => ({
    ...template,
    name: t(`CONVERSATION_MONITORS.TEMPLATES.${template.key}.NAME`),
    audience: t(`CONVERSATION_MONITORS.TEMPLATES.${template.key}.AUDIENCE`),
    summary: t(`CONVERSATION_MONITORS.TEMPLATES.${template.key}.SUMMARY`),
    condition: t(`CONVERSATION_MONITORS.TEMPLATES.${template.key}.CONDITION`),
  }))
);

const featuredTemplate = computed(() =>
  templates.value.find(item => item.id === FEATURED_TEMPLATE_ID)
);

const tabNames = computed(() => [
  t('CONVERSATION_MONITORS.SECTIONS.YOUR_MONITORS'),
  t('CONVERSATION_MONITORS.SECTIONS.TEMPLATES'),
]);

const activeTabIndex = computed({
  get: () => (activeSection.value === 'templates' ? 1 : 0),
  set: index => {
    activeSection.value = index === 1 ? 'templates' : 'monitors';
  },
});

const showTemplates = computed(
  () =>
    activeSection.value === 'templates' ||
    (loaded.value && !meta.value.total_count)
);

const isChangingPage = computed(
  () => isPending.value && loaded.value && meta.value.page !== page.value
);

const fetchMonitors = async () => {
  try {
    const response = await run(signal =>
      ConversationMonitorsAPI.get({ page: page.value }, signal)
    );
    if (!response) return;
    monitors.value = response.data.payload || [];
    meta.value = response.data.meta || meta.value;
    loaded.value = true;
    hasError.value = false;
  } catch {
    hasError.value = true;
    monitors.value = [];
  }
};

watch(
  () => proxy.$route.params.accountId,
  () => {
    monitors.value = [];
    loaded.value = false;
    notice.value = '';
    activeSection.value = 'monitors';
    page.value = 1;
  }
);
watch(page, fetchMonitors, { immediate: true });
useMonitorRefresh(fetchMonitors);

const openForm = async prefill => {
  await nextTick();
  formRef.value?.open(prefill);
};

const openTemplate = template =>
  openForm({
    name: template.name,
    condition: template.condition,
    icon: template.icon,
    icon_color: template.icon_color,
    templateName: template.name,
  });

const onCreated = monitor => {
  proxy.$router.push({
    name: 'settings_monitors_show',
    params: { monitorId: monitor.id },
  });
};

const openMonitor = monitor => {
  proxy.$router.push({
    name: 'settings_monitors_show',
    params: { monitorId: monitor.id },
  });
};

const onListAction = (key, monitor) => actionDialog.value?.open(key, monitor);

const onActionSaved = action => {
  notice.value = '';
  if (action === 'delete' && monitors.value.length === 1 && page.value > 1) {
    page.value -= 1;
  } else {
    fetchMonitors();
  }
};

const onMonitorChanged = message => {
  notice.value = message;
  fetchMonitors();
};

watch(
  () => [proxy.$route.query.template, proxy.$route.query.condition],
  ([templateId, prefillCondition]) => {
    if (typeof templateId === 'string') activeSection.value = 'templates';
    const selectedTemplate = templates.value.find(({ id }) => id === templateId);
    if (selectedTemplate) openTemplate(selectedTemplate);
    else if (typeof prefillCondition === 'string') openForm({ condition: prefillCondition });
    if (templateId || prefillCondition) {
      const { template, condition, ...query } = proxy.$route.query;
      proxy.$router.replace({ query });
    }
  },
  { immediate: true }
);

const onTabChange = index => {
  activeTabIndex.value = index;
};

onActivated(fetchMonitors);
</script>

<template>
  <SettingsLayout
    :is-loading="isPending && !loaded"
    :loading-message="$t('CONVERSATION_MONITORS.LOADING')"
  >
    <template #header>
      <BaseSettingsHeader
        :title="$t('CONVERSATION_MONITORS.HEADER')"
        :description="$t('CONVERSATION_MONITORS.DESCRIPTION')"
        feature-name="monitores_conversa"
      >
        <template #actions>
          <woot-button class="button nice rounded-lg" icon="add-circle" @click="openForm()">
            {{ $t('CONVERSATION_MONITORS.CREATE') }}
          </woot-button>
        </template>
      </BaseSettingsHeader>
    </template>

    <template #body>
      <div class="flex w-full max-w-5xl flex-col gap-4">
        <MonitorUsageWarning :usage="meta.usage" />
        <p v-if="notice" role="status" class="text-sm text-slate-600">{{ notice }}</p>

        <woot-tabs v-if="meta.total_count" :index="activeTabIndex" @change="onTabChange">
          <woot-tabs-item v-for="name in tabNames" :key="name" :name="name" />
        </woot-tabs>

        <section v-if="showTemplates" class="flex flex-col gap-4">
          <h2 v-if="!meta.total_count" class="m-0 text-base font-semibold text-slate-900 dark:text-slate-25">
            {{ $t('CONVERSATION_MONITORS.TEMPLATES.TITLE') }}
          </h2>
          <MonitorTemplateCard
            v-if="!meta.total_count && featuredTemplate"
            :template="featuredTemplate"
            featured
            @use="openTemplate"
          />
          <p v-if="!meta.total_count" class="help-text mb-0">
            {{ $t('CONVERSATION_MONITORS.TEMPLATES.BROWSE') }}
          </p>
          <div class="grid grid-cols-1 gap-4 md:grid-cols-2">
            <MonitorTemplateCard
              v-for="template in templates"
              :key="template.id"
              :template="template"
              @use="openTemplate"
            />
          </div>
        </section>

        <div v-else-if="hasError" class="flex flex-col items-center gap-3 py-12">
          <p class="text-sm text-red-600">{{ $t('CONVERSATION_MONITORS.LIST.FETCH_FAILED') }}</p>
          <woot-button @click="fetchMonitors">{{ $t('CONVERSATION_MONITORS.RETRY') }}</woot-button>
        </div>

        <div
          v-else
          class="border-t border-slate-75 dark:border-slate-700"
          :class="{ 'pointer-events-none opacity-50': isChangingPage }"
        >
          <MonitorListItem
            v-for="monitor in monitors"
            :key="monitor.id"
            :monitor="monitor"
            @open="openMonitor(monitor)"
            @action="key => onListAction(key, monitor)"
          />
        </div>

        <TableFooter
          v-if="activeSection === 'monitors' && !hasError && meta.total_count > PAGE_SIZE"
          :current-page="page"
          :total-count="meta.total_count"
          :page-size="PAGE_SIZE"
          @page-change="value => (page = value)"
        />
      </div>
    </template>

    <MonitorCreateDialog ref="formRef" @created="onCreated" />
    <MonitorActionDialog ref="actionDialog" @saved="onActionSaved" @changed="onMonitorChanged" />
  </SettingsLayout>
</template>