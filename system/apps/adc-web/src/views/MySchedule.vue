<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { api, type Appointment } from '../api'
import EmptyState from '../components/EmptyState.vue'

/**
 * 牙医工作台：我的未来一周预约。
 *
 * 人员由服务端按登录票里的 employeeId 定，接口不接受前端传 employeeId——
 * 三位医生各看各的，改请求参数也串不到别人的患者。
 */
const list = ref<Appointment[]>([])
const loading = ref(true)
const err = ref('')
const days = ref(7)

const WEEK = ['周日', '周一', '周二', '周三', '周四', '周五', '周六']

function dayKey(iso: string) {
  return (iso || '').slice(0, 10)
}

function dayLabel(iso: string) {
  const d = new Date(iso)
  const today = new Date()
  const t0 = new Date(today.getFullYear(), today.getMonth(), today.getDate()).getTime()
  const d0 = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
  const diff = Math.round((d0 - t0) / 86400000)
  const md = (d.getMonth() + 1) + ' 月 ' + d.getDate() + ' 日'
  if (diff === 0) return '今天 · ' + md
  if (diff === 1) return '明天 · ' + md
  return WEEK[d.getDay()] + ' · ' + md
}

function hhmm(iso: string) {
  return (iso || '').slice(11, 16)
}

function endTime(a: Appointment) {
  const d = new Date(a.appointmentTime)
  d.setMinutes(d.getMinutes() + (a.expectedMinutes || 30))
  return String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0')
}

const groups = computed(() => {
  const map = new Map<string, { key: string; label: string; rows: Appointment[] }>()
  for (const a of list.value) {
    const k = dayKey(a.appointmentTime)
    if (!map.has(k)) map.set(k, { key: k, label: dayLabel(a.appointmentTime), rows: [] })
    map.get(k)!.rows.push(a)
  }
  return Array.from(map.values())
})

const todayCount = computed(() => {
  const k = new Date().toISOString().slice(0, 10)
  return list.value.filter((a) => dayKey(a.appointmentTime) === k).length
})

async function load() {
  loading.value = true
  err.value = ''
  try {
    list.value = await api.myUpcoming(days.value)
  } catch (e: any) {
    err.value = e?.message || '预约加载失败'
  } finally {
    loading.value = false
  }
}

onMounted(load)
</script>

<template>
  <div class="page-head">
    <h2>我的预约</h2>
    <span class="sub">未来 {{ days }} 天 · 只显示你本人接诊的预约</span>
  </div>

  <div v-if="err" class="notice error">{{ err }}</div>

  <div class="board">
    <div class="kpi">
      <div><b>{{ todayCount }}</b><span>今天接诊</span></div>
      <div><b>{{ list.length }}</b><span>未来 {{ days }} 天共</span></div>
    </div>

    <div v-if="loading" class="notice">正在加载…</div>
    <EmptyState v-else-if="!list.length" title="未来一周没有预约" sub="前台受理或患者自助预约后，会自动出现在这里。" />

    <div v-else class="days">
      <section v-for="g in groups" :key="g.key" class="day">
        <header class="day-head">
          <span class="day-label">{{ g.label }}</span>
          <span class="day-count">{{ g.rows.length }} 位</span>
        </header>
        <div class="rows">
          <div v-for="a in g.rows" :key="a.appointmentId" class="row">
            <div class="time">
              <b>{{ hhmm(a.appointmentTime) }}</b>
              <span>{{ endTime(a) }}</span>
            </div>
            <div class="who">
              <b>{{ a.patientName }}</b>
              <span class="meta">
                {{ a.expectedMinutes }} 分钟 · {{ a.channel }}
                <template v-if="a.note"> · {{ a.note }}</template>
              </span>
            </div>
            <span class="no">{{ a.appointmentNo }}</span>
          </div>
        </div>
      </section>
    </div>
  </div>
</template>

<style scoped>
.board {
  background: var(--card, #fff);
  border: 1px solid var(--line, #e1e8f0);
  border-radius: 14px;
  padding: 22px 24px;
  box-shadow: var(--shadow, 0 1px 2px rgba(11,35,64,.05));
}

.kpi {
  display: flex; gap: 28px; padding-bottom: 18px; margin-bottom: 6px;
  border-bottom: 1px solid var(--line, #e1e8f0);
}
.kpi div { display: flex; align-items: baseline; gap: 8px; }
.kpi b { font-size: 26px; color: var(--adc-blue-900, #0b2340); }
.kpi span { font-size: 12px; color: var(--ink-3, #8493a6); }

.days { margin-top: 6px; }
.day + .day { margin-top: 22px; }
.day-head {
  display: flex; align-items: baseline; gap: 10px;
  padding: 10px 0 8px;
}
.day-label { font-size: 13.5px; font-weight: 600; color: var(--adc-blue-900, #0b2340); }
.day-count { font-size: 11.5px; color: var(--ink-3, #8493a6); }

.rows { border-top: 1px dashed var(--line, #e1e8f0); }
.row {
  display: flex; align-items: center; gap: 18px;
  padding: 12px 4px;
  border-bottom: 1px solid #f2f6fb;
}
.row:last-child { border-bottom: 0; }
.time { flex: 0 0 96px; }
.time b { font-size: 15px; color: var(--adc-blue-700, #1a5488); font-variant-numeric: tabular-nums; }
.time span { display: block; font-size: 11px; color: var(--ink-3, #8493a6); }
.who { flex: 1; min-width: 0; }
.who b { font-size: 14px; color: #1a2738; }
.meta { display: block; margin-top: 3px; font-size: 11.5px; color: var(--ink-3, #8493a6); }
.no { flex: 0 0 auto; font-size: 11px; color: #b3bfcd; font-variant-numeric: tabular-nums; }

@media (max-width: 720px) {
  .row { flex-wrap: wrap; gap: 8px; }
  .no { width: 100%; }
}
</style>
