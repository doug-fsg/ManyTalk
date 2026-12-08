<script>
import { Bar } from 'vue-chartjs';

const tickColor = () =>
  document.documentElement.classList.contains('dark') ? '#94a3b8' : '#64748b';

const gridColor = () =>
  document.documentElement.classList.contains('dark')
    ? 'rgba(148, 163, 184, 0.16)'
    : 'rgba(15, 23, 42, 0.08)';

export default {
  extends: Bar,
  props: {
    labels: { type: Array, default: () => [] },
    data: { type: Array, default: () => [] },
    cssClasses: { type: String, default: 'h-56 w-full' },
  },
  watch: {
    labels: { handler: 'renderChartData', deep: true },
    data: { handler: 'renderChartData', deep: true },
  },
  mounted() {
    this.renderChartData();
  },
  methods: {
    renderChartData() {
      const color = tickColor();
      const peak = this.data.reduce((max, value) => Math.max(max, Number(value) || 0), 0);
      this.renderChart(
        {
          labels: this.labels,
          datasets: [
            {
              label: 'matches',
              backgroundColor: '#3B82F6',
              hoverBackgroundColor: '#60A5FA',
              data: this.data,
              barPercentage: 0.72,
              categoryPercentage: 0.8,
            },
          ],
        },
        {
          responsive: true,
          maintainAspectRatio: false,
          legend: { display: false },
          layout: { padding: { top: 8, right: 4, left: 0, bottom: 0 } },
          scales: {
            xAxes: [
              {
                gridLines: { display: false, drawBorder: false },
                ticks: {
                  fontColor: color,
                  maxRotation: 0,
                  autoSkip: true,
                  maxTicksLimit: 8,
                },
              },
            ],
            yAxes: [
              {
                ticks: {
                  beginAtZero: true,
                  precision: 0,
                  fontColor: color,
                  padding: 8,
                  ...(peak > 0 ? {} : { suggestedMax: 4 }),
                },
                gridLines: {
                  color: gridColor(),
                  drawBorder: false,
                  zeroLineColor: gridColor(),
                },
              },
            ],
          },
          tooltips: {
            displayColors: false,
            callbacks: {
              label(item) {
                return String(item.yLabel);
              },
            },
          },
          onHover: (event, elements) => {
            const canvas = event && event.target;
            if (canvas) canvas.style.cursor = elements.length ? 'pointer' : 'default';
          },
          onClick: (_event, elements) => {
            if (elements && elements.length) {
              this.$emit('bar-click', elements[0]._index);
            }
          },
        }
      );
    },
  },
};
</script>
