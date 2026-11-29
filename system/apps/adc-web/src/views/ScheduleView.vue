<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useRoute } from 'vue-router'
import { api, type Appointment, type Clinic } from '../api'
import EmptyState from '../components/EmptyState.vue'

/**
 * 时间表（UC-02 的可视化视图）。
 *
 * 两种看法：
 *   周视图 —— 7 列 × 半小时刻度的排班表，一条预约就是一块，颜色按牙医区分；
 *   30 天热力 —— 横轴 30 天、纵轴时段，格子深浅 = 该时段预约人数，用来回答
 *   “哪几天、哪个时段最挤”。
 *
 * 数据走已有的 /api/appointments?date= 逐日取，不新增后端接口：
 * 一周 7 次、30 天 30 次，按并发 6 分批，够快也不会把服务打满。
 */

const START_H = 8
const END_H = 19
const ROW = 54 // 每小时像素高度

const route = useRoute()
const clinics = ref<Clinic[]>([])
const clinicId = ref(1)
const mode = ref<'week' | 'month'>('week')
const loading = ref(false)
const err = ref('')

const rowH = (END_H - START_H) * ROW
const today = new Date()
const weekStart = ref(mondayOf(today))
const hours = Array.from({ length: END_H - START_H }, (_, i) => START_H + i)

/** 6 套牙医配色：克制的浅底 + 同色竖条，和系统本身的蓝绿主色不冲突。 */
const PALETTE = [
  { bg: 'rgba(55,138,221,.13)', bar: '#378ADD', ink: '#0C447C' },
  { bg: 'rgba(29,158,117,.14)', bar: '#1D9E75', ink: '#085041' },
  { bg: 'rgba(239,159,39,.16)', bar: '#EF9F27', ink: '#633806' },
  { bg: 'rgba(127,119,221,.13)', bar: '#7F77DD', ink: '#26215C' },
  { bg: 'rgba(216,90,48,.12)', bar: '#D85A30', ink: '#712B13' },
  { bg: 'rgba(212,83,126,.12)', bar: '#D4537E', ink: '#72243E' },
]

const cache = new Map<string, Appointment[]>()
const days = ref<Record<string, Appointment[]>>({})

function ymd(d: Date) {
  const m = String(d.getMonth() + 1).padStart(2, '0')
  const day = String(d.getDate()).padStart(2, '0')
  return `${d.getFullYear()}-${m}-${day}`
}

function mondayOf(d: Date) {
  const x = new Date(d.getFullYear(), d.getMonth(), d.getDate())
  x.setDate(x.getDate() - ((x.getDay() + 6) % 7)) // 周一 = 0
  return x
}

function addDays(d: Date, n: number) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n)
}

/** 周一 11/30 这样的表头 */
const weekDays = computed(() => {
  const labels = ['周一', '周二', '周三', '周四', '周五', '周六', '周日']
  return labels.map((label, i) => {
    const d = addDays(weekStart.value, i)
    return {
      label,
      key: ymd(d),
      short: `${d.getMonth() + 1}/${d.getDate()}`,
      weekend: i >= 5,
      isToday: ymd(d) === ymd(today),
      count: (days.value[ymd(d)] || []).length,
    }
  })
})

/** 30 天热力：今天起 30 天 */
const monthDays = computed(() => {
  const out: { key: string; short: string; weekend: boolean; isToday: boolean }[] = []
  for (let i = 0; i < 30; i++) {
    const d = addDays(today, i)
    out.push({
      key: ymd(d),
      short: `${d.getMonth() + 1}/${d.getDate()}`,
      weekend: d.getDay() === 0 || d.getDay() === 6,
      isToday: i === 0,
    })
  }
  return out
})

const weekRange = computed(() => {
  const a = weekStart.value
  const b = addDays(a, 6)
  return `${a.getFullYear()} 年 ${a.getMonth() + 1} 月 ${a.getDate()} 日 — ${b.getMonth() + 1} 月 ${b.getDate()} 日`
})

const total = computed(() => Object.values(days.value).reduce((n, list) => n + list.length, 0))

/** 最挤的“某天某小时”，给一个可读的结论而不是一堆数字 */
const peak = computed(() => {
  const m = new Map<string, number>()
  for (const [day, list] of Object.entries(days.value)) {
    for (const a of list) {
      const k = `${day} ${a.appointmentTime.slice(11, 13)}`
      m.set(k, (m.get(k) || 0) + 1)
    }
  }
  let best = { k: '', n: 0 }
  for (const [k, n] of m) if (n > best.n) best = { k, n }
  return best
})

/** 牙医 → 调色板下标，保证同一个牙医一周内颜色固定 */
const dentistColors = computed(() => {
  const m = new Map<number, number>()
  let i = 0
  for (const list of Object.values(days.value)) {
    for (const a of list) {
      if (!m.has(a.employeeId)) m.set(a.employeeId, i++ % PALETTE.length)
    }
  }
  return m
})

function colorOf(a: Appointment) {
  return PALETTE[dentistColors.value.get(a.employeeId) ?? 0]
}

/** 一条预约 → 块的位置：top 由开始时间决定，高度由时长决定 */
function blockStyle(a: Appointment) {
  const t = a.appointmentTime
  const min = (Number(t.slice(11, 13)) - START_H) * 60 + Number(t.slice(14, 16))
  const dead = a.status === '已取消' || a.status === '未到诊'
  const c = colorOf(a)
  return {
    top: Math.max(0, (min / 60) * ROW) + 'px',
    height: Math.max(22, (a.expectedMinutes / 60) * ROW - 2) + 'px',
    background: dead ? 'rgba(136,135,128,.10)' : c.bg,
    borderLeftColor: dead ? '#B4B2A9' : c.bar,
    color: dead ? '#5F5E5A' : c.ink,
    opacity: dead ? 0.7 : 1,
  }
}

function tip(a: Appointment) {
  return [
    `${a.appointmentTime.slice(11, 16)}（${a.expectedMinutes} 分钟）`,
    `${a.patientName || '患者'} · ${a.dentistName || '牙医'}`,
    `单号 ${a.appointmentNo}`,
    `${a.channel} · ${a.status}`,
  ].join('\n')
}

async function loadDay(date: string): Promise<Appointment[]> {
  const key = `${clinicId.value}|${date}`
  const hit = cache.get(key)
  if (hit) return hit
  const rows = await api.appointments({ date, clinicId: clinicId.value })
  cache.set(key, rows)
  return rows
}

async function load(dates: string[]) {
  loading.value = true
  err.value = ''
  try {
    const out: Record<string, Appointment[]> = {}
    const CH = 6 // 并发数：30 天也不会一瞬间打 30 个请求
    for (let i = 0; i < dates.length; i += CH) {
      const chunk = dates.slice(i, i + CH)
      const res = await Promise.all(chunk.map((d) => loadDay(d)))
      chunk.forEach((d, j) => {
        out[d] = res[j]
      })
    }
    days.value = out
  } catch (e: any) {
    err.value = e?.message || '加载失败'
  } finally {
    loading.value = false
  }
}

function loadWeek() {
  load(Array.from({ length: 7 }, (_, i) => ymd(addDays(weekStart.value, i))))
}

function loadMonth() {
  load(monthDays.value.map((d) => d.key))
}

function switchMode(m: 'week' | 'month') {
  if (mode.value === m) return
  mode.value = m
  if (m === 'week') loadWeek()
  else loadMonth()
}

function shiftWeek(n: number) {
  weekStart.value = addDays(weekStart.value, n * 7)
  loadWeek()
}

function goToday() {
  weekStart.value = mondayOf(today)
  loadWeek()
}

function onClinic() {
  cache.clear()
  if (mode.value === 'week') loadWeek()
  else loadMonth()
}

/** 热力图某格的人数 */
function cellCount(dayKey: string, hour: number) {
  return (days.value[dayKey] || []).filter(
    (a) => Number(a.appointmentTime.slice(11, 13)) === hour,
  ).length
}

function cellStyle(n: number) {
  if (n === 0) return { background: 'rgba(11,35,64,.035)' }
  const alpha = n === 1 ? 0.18 : n === 2 ? 0.34 : n === 3 ? 0.52 : 0.72
  return { background: `rgba(14,159,138,${alpha})`, color: n >= 3 ? '#fff' : '#085041' }
}

onMounted(async () => {
  try {
    clinics.value = await api.clinics()
    if (clinics.value.length) clinicId.value = clinics.value[0].clinicId
  } catch {
    /* 诊所列表失败也继续按 1 号店查，页面不至于全空 */
  }
  // 允许用 #/reception/schedule?mode=month 直接进热力图，方便分享与截图
  if (route.query.mode === 'month') {
    mode.value = 'month'
    loadMonth()
  } else {
    loadWeek()
  }
})
</script>

<template>
  <div class="page-head">
    <h2>时间表</h2>
    <span class="sub">按周看排班、按 30 天看密度 · 一条预约就是一块，颜色代表牙医</span>
  </div>

  <div v-if="err" class="notice error">{{ err }}</div>

  <div class="card">
    <div class="row">
      <div class="field" style="flex: 0 0 240px">
        <label>诊所</label>
        <select v-model.number="clinicId" @change="onClinic">
          <option v-for="c in clinics" :key="c.clinicId" :value="c.clinicId">{{ c.clinicName }}</option>
        </select>
      </div>

      <div class="seg">
        <button :class="{ on: mode === 'week' }" @click="switchMode('week')">周视图</button>
        <button :class="{ on: mode === 'month' }" @click="switchMode('month')">30 天热力</button>
      </div>

      <template v-if="mode === 'week'">
        <button class="btn ghost" @click="shiftWeek(-1)">‹ 上一周</button>
        <button class="btn" @click="goToday">本周</button>
        <button class="btn ghost" @click="shiftWeek(1)">下一周 ›</button>
      </template>

      <span class="spacer" style="flex: 1"></span>
      <span class="muted">{{ mode === 'week' ? weekRange : '今天起 30 天' }}</span>
      <b style="font-size: 20px; color: var(--adc-blue-800); margin-left: 12px">{{ total }}</b>
      <span class="muted" style="font-size: 12px">条</span>
      <span v-if="peak.n > 1" class="muted" style="font-size: 12px; margin-left: 10px">
        最挤 {{ peak.k.slice(5, 10) }} {{ peak.k.slice(11) }}:00 有 {{ peak.n }} 人
      </span>
    </div>
  </div>

  <div v-if="loading" class="card loading">加载中…</div>

  <div v-else-if="mode === 'week' && !total" class="card">
    <EmptyState
      title="这一周还没有预约"
      sub="换一周看看，或者去「预约登记」受理一条；预约一产生，就会落在对应的日期和时段上。"
    />
  </div>

  <!-- 周视图 -->
  <div v-else-if="mode === 'week'" class="card sched-card">
    <div class="sched">
      <div class="sched-corner">时间</div>
      <div
        v-for="d in weekDays"
        :key="d.key"
        class="sched-head"
        :class="{ weekend: d.weekend, today: d.isToday }"
      >
        <span class="dw">{{ d.label }}</span>
        <span class="dn">{{ d.short }}</span>
        <span class="dc">{{ d.count }}</span>
      </div>

      <div class="sched-times">
        <span v-for="h in hours" :key="h" class="sched-time">{{ String(h).padStart(2, '0') }}:00</span>
      </div>

      <div
        v-for="d in weekDays"
        :key="d.key + '-col'"
        class="sched-col"
        :class="{ weekend: d.weekend, today: d.isToday }"
        :style="{ height: rowH + 'px' }"
      >
        <div
          v-for="a in days[d.key] || []"
          :key="a.appointmentId"
          class="ev"
          :class="{ sm: a.expectedMinutes < 60 }"
          :style="blockStyle(a)"
          :title="tip(a)"
        >
          <b>{{ a.appointmentTime.slice(11, 16) }}</b>
          <span class="ev-name">{{ a.patientName || '—' }}</span>
          <span class="ev-dent">{{ a.dentistName }}</span>
        </div>
      </div>
    </div>
  </div>

  <!-- 30 天热力 -->
  <div v-else class="card">
    <div class="card-title">
      每天各时段的预约人数
      <span class="hint">颜色越深人越多；空白表示那个时段没有预约，可用来看哪几天该加开班次。</span>
    </div>

    <div class="heat-wrap">
      <div class="heat" :style="{ gridTemplateColumns: '48px repeat(30, 1fr)' }">
        <div class="heat-corner"></div>
        <div
          v-for="d in monthDays"
          :key="d.key + '-h'"
          class="heat-day"
          :class="{ weekend: d.weekend, today: d.isToday }"
        >
          <span>{{ d.short }}</span>
        </div>

        <template v-for="h in hours" :key="'r' + h">
          <div class="heat-hour">{{ String(h).padStart(2, '0') }}:00</div>
          <div
            v-for="d in monthDays"
            :key="d.key + h"
            class="heat-cell"
            :class="{ zero: cellCount(d.key, h) === 0 }"
            :style="cellStyle(cellCount(d.key, h))"
            :title="`${d.key} ${String(h).padStart(2, '0')}:00 — ${cellCount(d.key, h)} 人`"
          >{{ cellCount(d.key, h) || '' }}</div>
        </template>
      </div>
    </div>

    <div class="legend">
      <span class="muted">人数</span>
      <span class="lg" style="background: rgba(11,35,64,.035)">0</span>
      <span class="lg" style="background: rgba(14,159,138,.18)">1</span>
      <span class="lg" style="background: rgba(14,159,138,.34)">2</span>
      <span class="lg" style="background: rgba(14,159,138,.52); color: #fff">3</span>
      <span class="lg" style="background: rgba(14,159,138,.72); color: #fff">4+</span>
    </div>
  </div>
</template>

<style scoped>
/* ---------- 周视图 ---------- */
.sched-card {
  padding: 0;
  overflow: hidden;
}

.sched {
  display: grid;
  grid-template-columns: 58px repeat(7, 1fr);
}

.sched-corner {
  font-size: 11px;
  color: var(--ink-3, #8493a6);
  padding: 10px 0 8px 10px;
  border-bottom: 1px solid var(--line, #e1e8f0);
}

.sched-head {
  display: flex;
  align-items: baseline;
  gap: 6px;
  padding: 10px 12px 8px;
  border-bottom: 1px solid var(--line, #e1e8f0);
  border-left: 1px solid var(--line, #e1e8f0);
}

.sched-head .dw {
  font-size: 12px;
  color: var(--ink-3, #8493a6);
}

.sched-head .dn {
  font-size: 14px;
  font-weight: 500;
  color: var(--adc-blue-900, #0b2340);
}

.sched-head .dc {
  margin-left: auto;
  font-size: 11px;
  color: #0f6e56;
  background: rgba(14, 159, 138, 0.1);
  border-radius: 9px;
  padding: 1px 7px;
}

.sched-head.weekend,
.sched-col.weekend {
  background: repeating-linear-gradient(
    135deg,
    rgba(11, 35, 64, 0.028) 0 6px,
    transparent 6px 12px
  );
}

.sched-head.today .dn {
  color: var(--adc-teal, #0e9f8a);
}

.sched-times {
  display: flex;
  flex-direction: column;
  border-right: 1px solid var(--line, #e1e8f0);
}

.sched-time {
  height: 54px;
  font-size: 11px;
  color: var(--ink-3, #8493a6);
  text-align: right;
  padding-right: 8px;
  transform: translateY(-7px);
}

.sched-col {
  position: relative;
  border-left: 1px solid var(--line, #e1e8f0);
  background-image: repeating-linear-gradient(
    to bottom,
    rgba(11, 35, 64, 0.055) 0 1px,
    transparent 1px 54px
  );
}

.sched-col.today {
  background-color: rgba(14, 159, 138, 0.035);
}

.ev {
  position: absolute;
  left: 3px;
  right: 3px;
  border-radius: 6px;
  border-left: 3px solid #378add;
  padding: 3px 6px;
  font-size: 11px;
  line-height: 1.35;
  overflow: hidden;
  cursor: default;
  transition: filter 0.15s ease;
}

.ev:hover {
  filter: brightness(0.97) saturate(1.1);
}

.ev b {
  font-weight: 500;
  margin-right: 4px;
}

.ev-name {
  display: block;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

/* 30 分钟的块只有约 25px 高：改成单行「时间 + 姓名」，牙医名不显示，
   否则两行文字会被 overflow 裁成半截字 */
.ev.sm {
  padding: 2px 5px;
  line-height: 1.35;
  white-space: nowrap;
  text-overflow: ellipsis;
}

.ev.sm .ev-name {
  display: inline;
}

.ev.sm .ev-dent {
  display: none;
}

.ev-dent {
  display: block;
  font-size: 10px;
  opacity: 0.72;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

/* ---------- 30 天热力 ---------- */
.heat-wrap {
  overflow-x: auto;
  padding-bottom: 4px;
}

.heat {
  display: grid;
  gap: 2px;
  min-width: 640px;
}

.heat-corner {
  height: 18px;
}

.heat-day {
  font-size: 10px;
  color: var(--ink-3, #8493a6);
  text-align: center;
  white-space: nowrap;
}

.heat-day.today {
  color: var(--adc-teal, #0e9f8a);
  font-weight: 500;
}

.heat-hour {
  font-size: 10px;
  color: var(--ink-3, #8493a6);
  text-align: right;
  padding-right: 6px;
  line-height: 22px;
}

.heat-cell {
  height: 22px;
  border-radius: 3px;
  font-size: 10px;
  text-align: center;
  line-height: 22px;
  color: #085041;
}

.heat-cell.zero {
  color: transparent;
}

.legend {
  display: flex;
  align-items: center;
  gap: 6px;
  margin-top: 12px;
  font-size: 11px;
}

.lg {
  display: inline-block;
  min-width: 22px;
  padding: 2px 6px;
  border-radius: 4px;
  text-align: center;
  color: #085041;
}

/* ---------- 视图切换 ---------- */
.seg {
  display: inline-flex;
  border: 1px solid var(--line, #e1e8f0);
  border-radius: 8px;
  overflow: hidden;
}

.seg button {
  border: 0;
  background: transparent;
  padding: 6px 14px;
  font-size: 13px;
  color: var(--ink-3, #8493a6);
  cursor: pointer;
}

.seg button.on {
  background: var(--adc-blue-900, #0b2340);
  color: #fff;
}
</style>
