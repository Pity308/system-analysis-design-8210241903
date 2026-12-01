<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { api, type Appointment, type DentistCard } from '../api'
import { session } from '../stores/session'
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

/**
 * 牙医登录时不需要选人：服务端只用票里的 employeeId，选了也没用。
 * 总部（demo 账号）票据是 ADMIN，切到牙医视角后必须指定看哪位医生，
 * 否则没有"我"这个人可查。
 */
const isDentist = computed(() => session.profile?.roleCode === 'DENTIST')
const doctors = ref<DentistCard[]>([])
const pickedDoctor = ref<number | null>(null)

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
    if (!isDentist.value && !pickedDoctor.value) {
      list.value = []
      return
    }
    list.value = await api.myUpcoming(days.value, pickedDoctor.value || undefined)
  } catch (e: any) {
    err.value = e?.message || '预约加载失败'
  } finally {
    loading.value = false
  }
}

async function loadDoctors() {
  if (isDentist.value) return
  try {
    doctors.value = await api.dentistCards()
    if (!doctors.value.length) return
    // 优先沿用顶栏「演示身份」里那位医生，其次是上次选的，最后取第一位。
    // 三者必须一致，否则切了身份却还在看别人的患者。
    const preferred = session.dentistId
      || Number(localStorage.getItem('adc_myschedule_doctor') || 0)
    const hit = doctors.value.find((d) => d.employeeId === preferred)
    setDoctor(hit || doctors.value[0], false)
  } catch {
    doctors.value = []
  }
}

function setDoctor(d: DentistCard, reload = true) {
  pickedDoctor.value = d.employeeId
  session.dentistId = d.employeeId
  session.dentistName = d.fullName
  localStorage.setItem('adc_myschedule_doctor', String(d.employeeId))
  if (reload) load()
}

function pickDoctor(d: DentistCard) {
  setDoctor(d)
}

onMounted(async () => {
  await loadDoctors()
  await load()
})
</script>

<template>
  <div class="page-head">
    <h2>我的预约</h2>
    <span class="sub">
      {{ isDentist ? '未来 ' + days + ' 天 · 只显示你本人接诊的预约' : '未来 ' + days + ' 天 · 每位医生只看到自己的患者' }}
    </span>
  </div>

  <!-- 总部（演示）视角：直接点医生名切换，比藏在角落的下拉清楚 -->
  <div v-if="!isDentist && doctors.length" class="picker">
    <span class="picker-label">查看哪位医生</span>
    <button
      v-for="d in doctors" :key="d.employeeId"
      class="picker-btn" :class="{ on: pickedDoctor === d.employeeId }"
      @click="pickDoctor(d)"
    >
      {{ d.fullName }}
      <em>{{ d.title }}</em>
    </button>
  </div>

  <div v-if="err" class="notice error">{{ err }}</div>

  <div class="board">
    <div class="kpi">
      <div><b>{{ todayCount }}</b><span>今天接诊</span></div>
      <div><b>{{ list.length }}</b><span>未来 {{ days }} 天</span></div>
    </div>

    <div v-if="!isDentist && !pickedDoctor" class="notice warn">请先在上方选择要查看的医生。</div>
    <div v-else-if="loading" class="notice">正在加载…</div>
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
.picker {
  display: flex; align-items: center; gap: 10px; flex-wrap: wrap;
  margin-bottom: 14px;
}
.picker-label { font-size: 12.5px; color: var(--ink-3, #8493a6); margin-right: 2px; }
.picker-btn {
  display: inline-flex; align-items: baseline; gap: 6px;
  padding: 8px 16px; border-radius: 20px; cursor: pointer;
  border: 1px solid #d7e3ef; background: #fff; color: #1a2738;
  font-size: 13.5px; transition: .15s;
}
.picker-btn em { font-style: normal; font-size: 11px; color: #8493a6; }
.picker-btn:hover { border-color: #2f7cc4; }
.picker-btn.on {
  background: linear-gradient(120deg, #2f7cc4, #0e9f8a);
  border-color: transparent; color: #fff;
}
.picker-btn.on em { color: rgba(255,255,255,.78); }

.board {
  background: var(--card, #fff);
  border: 1px solid var(--line, #e1e8f0);
  border-radius: 14px;
  padding: 22px 24px;
  box-shadow: var(--shadow, 0 1px 2px rgba(11,35,64,.05));
}

.kpi {
  display: grid; grid-template-columns: 1fr 1fr; gap: 14px;
  padding-bottom: 18px; margin-bottom: 6px;
  border-bottom: 1px solid var(--line, #e1e8f0);
}
.kpi > div {
  display: flex; align-items: baseline; gap: 8px;
  padding: 14px 16px; background: #f6f9fd; border-radius: 10px;
}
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
