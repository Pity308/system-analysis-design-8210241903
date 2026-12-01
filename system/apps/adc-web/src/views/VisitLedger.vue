<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { api, type Clinic } from '../api'

/**
 * 前台「就诊流水」。
 *
 * 只给四样：时间、患者、诊所、金额。前台用它核对今天的开单与欠费，
 * 不需要也不该看到诊断——病种属于病史，只有接诊牙医与患者本人能看。
 * 服务端同样只回这四列（/api/visits/ledger），不是前端藏起来。
 */
const date = ref(today())
const clinicId = ref<number | null>(null)
const clinics = ref<Clinic[]>([])
const rows = ref<any[]>([])
const loading = ref(false)
const err = ref('')

function today() {
  const d = new Date()
  const p = (n: number) => String(n).padStart(2, '0')
  return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate())
}

function money(v: number) {
  return '¥' + Number(v || 0).toFixed(2)
}

const total = computed(() => rows.value.reduce((s, r) => s + Number(r.amount || 0), 0))

async function load() {
  loading.value = true
  err.value = ''
  try {
    rows.value = await api.visitLedger(date.value, clinicId.value || undefined)
  } catch (e: any) {
    err.value = e?.message || '流水加载失败'
    rows.value = []
  } finally {
    loading.value = false
  }
}

onMounted(async () => {
  try {
    clinics.value = (await api.clinics()).filter((c) => c.status === '营业')
  } catch { /* 无权限时不影响流水 */ }
  await load()
})
</script>

<template>
  <div class="page-head">
    <h2>就诊流水</h2>
    <span class="sub">UC-04 · 只显示时间、患者、诊所与金额；诊断与治疗明细不在前台可见范围</span>
  </div>

  <div v-if="err" class="notice error">{{ err }}</div>

  <div class="card">
    <div class="row">
      <div class="field" style="flex: 0 0 190px">
        <label>日期</label>
        <input v-model="date" type="date" @change="load" />
      </div>
      <div class="field" style="flex: 0 0 240px">
        <label>诊所</label>
        <select v-model.number="clinicId" @change="load">
          <option :value="null">全部营业门店</option>
          <option v-for="c in clinics" :key="c.clinicId" :value="c.clinicId">{{ c.clinicName }}</option>
        </select>
      </div>
      <div class="field" style="flex: 1; justify-content: flex-end">
        <span class="sum">当天 {{ rows.length }} 人次 · 合计 <b>{{ money(total) }}</b></span>
      </div>
    </div>

    <div class="divider"></div>

    <div v-if="loading" class="notice">正在加载…</div>
    <p v-else-if="!rows.length" class="muted" style="padding: 18px 0">当天没有就诊记录。</p>

    <table v-else class="data">
      <thead>
        <tr><th>时间</th><th>患者</th><th>诊所</th><th class="right">金额</th></tr>
      </thead>
      <tbody>
        <tr v-for="(r, i) in rows" :key="i">
          <td class="mono nowrap">{{ r.arrivalTime.slice(11, 16) }}</td>
          <td>{{ r.patientName }}</td>
          <td class="muted">{{ r.clinicName }}</td>
          <td class="right mono">{{ money(r.amount) }}</td>
        </tr>
      </tbody>
    </table>

    <p class="note">
      金额来自本次就诊的治疗明细合计；未开单的就诊也会计入，用于核对"做了治疗但没开单"的情况。
    </p>
  </div>
</template>

<style scoped>
.sum { font-size: 12.5px; color: #4d5e73; }
.sum b { color: #c47b16; font-size: 15px; }
.note { margin: 14px 0 0; font-size: 11.5px; line-height: 1.7; color: #98a5b5; }
</style>
