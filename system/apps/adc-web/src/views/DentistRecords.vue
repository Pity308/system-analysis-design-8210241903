<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { api, type Appointment } from '../api'
import { session } from '../stores/session'
import DentistSwitch from '../components/DentistSwitch.vue'
import EmptyState from '../components/EmptyState.vue'

/**
 * 牙医工作台「患者就诊记录」（独立菜单，排在"我的预约"之后）。
 *
 * 两栏：左边是"我接诊过的患者"（由就诊记录反推，不是全院档案），
 * 右边是选中患者的历次就诊与治疗明细。
 *
 * 权限边界写在页头和空态里：牙医只看得见自己看过的患者；
 * 医院里其他人的病史，谁也翻不到。
 */
const patients = ref<any[]>([])
const picked = ref<any | null>(null)
const visits = ref<any[]>([])
const loading = ref(false)
const loadingDetail = ref(false)
const err = ref('')
const kw = ref('')

const filtered = computed(() => {
  const k = kw.value.trim()
  if (!k) return patients.value
  return patients.value.filter((p) => (p.fullName || '').includes(k) || (p.phone || '').includes(k))
})

function money(v: number) {
  return '¥' + Number(v || 0).toFixed(2)
}

function sumOf(v: any) {
  return (v.treatments || []).reduce((s: number, t: any) => s + Number(t.subtotal || 0), 0)
}

function fmtDay(iso: string) {
  if (!iso) return ''
  return iso.slice(0, 10).replace(/-/g, '/') + ' ' + iso.slice(11, 16)
}

async function loadPatients() {
  loading.value = true
  err.value = ''
  try {
    const isDentist = session.profile?.roleCode === 'DENTIST'
    const forWho = isDentist ? undefined : (session.dentistId || undefined)
    if (!isDentist && !forWho) {
      patients.value = []
      visitedEmpty()
      return
    }
    patients.value = await api.dentistPatients(forWho)
    if (patients.value.length) {
      const keep = patients.value.find((p) => p.patientId === picked.value?.patientId)
      await pick(keep || patients.value[0])
    } else {
      visitedEmpty()
    }
  } catch (e: any) {
    err.value = e?.message || '患者列表加载失败'
    patients.value = []
  } finally {
    loading.value = false
  }
}

async function pick(p: any) {
  picked.value = p
  loadingDetail.value = true
  try {
    visits.value = await api.patientVisits(p.patientId)
  } catch (e: any) {
    err.value = e?.message || '就诊记录加载失败'
    visits.value = []
  } finally {
    loadingDetail.value = false
  }
}

function visitedEmpty() {
  picked.value = null
  visits.value = []
}

onMounted(loadPatients)
</script>

<template>
  <div class="page-head">
    <h2>患者就诊记录</h2>
    <span class="sub">UC-03 · 只看得到我自己接诊过的患者；处方与病史不对外共享</span>
  </div>

  <DentistSwitch @change="loadPatients" />

  <div class="demo-note">
    <b>演示说明</b>：本页仅用于课程演示。真实系统中，<b>患者就诊记录只有患者本人与其接诊牙医</b>可见，
    前台、总部及其他医生都无权查看；且牙医只能看到自己接诊过的患者，不做全院检索。
  </div>

  <div v-if="err" class="notice error">{{ err }}</div>

  <div class="split-record">
    <div class="card list">
      <div class="card-title">
        我接诊过的患者
        <span class="hint">近 90 天 · {{ patients.length }} 位</span>
      </div>
      <input v-model="kw" class="search" placeholder="按姓名或手机号筛选" />
      <div v-if="loading" class="notice">正在加载…</div>
      <EmptyState
        v-else-if="!filtered.length"
        title="还没有接诊记录"
        sub="到诊登记后开诊并完成治疗，这位患者就会出现在这里。"
      />
      <div v-else class="plist">
        <div
          v-for="p in filtered" :key="p.patientId"
          class="pitem" :class="{ on: picked?.patientId === p.patientId }"
          @click="pick(p)"
        >
          <div class="pname">{{ p.fullName }}</div>
          <div class="pmeta">最近 {{ fmtDay(p.lastVisit) }} · 共 {{ p.visitCount }} 次</div>
        </div>
      </div>
    </div>

    <div class="card detail">
      <template v-if="!picked">
        <EmptyState title="选择左侧一位患者" sub="右侧会列出他历次就诊的诊断与治疗明细。" />
      </template>
      <template v-else>
        <div class="detail-head">
          <div>
            <b>{{ picked.fullName }}</b>
            <span class="muted"> · {{ picked.phone }}</span>
          </div>
          <span class="hint">共 {{ visits.length }} 次就诊</span>
        </div>

        <div v-if="loadingDetail" class="notice">正在加载…</div>
        <EmptyState v-else-if="!visits.length" title="这位患者暂无就诊记录" sub="可能尚未完成就诊。" />
        <div v-else class="vlist">
          <div v-for="v in visits" :key="v.visitId" class="vitem">
            <div class="vtop">
              <b>{{ fmtDay(v.arrivalTime) }}</b>
              <span class="muted">{{ v.dentistName }} · {{ v.clinicName }}</span>
              <span class="tag" :class="v.status === '已完成' ? 'green' : 'amber'">{{ v.status }}</span>
            </div>
            <div class="vline"><span>主诉</span>{{ v.chiefComplaint || '—' }}</div>
            <div class="vline"><span>诊断</span>{{ v.diagnosis || '—' }}</div>
            <div class="vitems">
              <div v-for="t in v.treatments || []" :key="t.treatmentId" class="vtreat">
                <span class="t-name">{{ t.itemName }}<em v-if="t.toothCode">（{{ t.toothCode }}）</em></span>
                <span class="t-qty">×{{ t.quantity }}</span>
                <span class="t-fee">{{ money(t.subtotal) }}</span>
              </div>
              <div v-if="!(v.treatments || []).length" class="vtreat muted">未录入治疗项目</div>
            </div>
            <div class="vsum">本次合计 <b>{{ money(sumOf(v)) }}</b></div>
          </div>
        </div>
      </template>
    </div>
  </div>
</template>

<style scoped>
.demo-note {
  margin-bottom: 14px; padding: 11px 14px; border-radius: 10px;
  background: #fff8e6; border: 1px solid #f2dfae; color: #7a5a12;
  font-size: 12.5px; line-height: 1.75;
}
.split-record { display: grid; grid-template-columns: 320px minmax(0, 1fr); gap: 16px; align-items: start; }
.list { padding: 18px 18px 8px; }
.search {
  width: 100%; margin: 6px 0 10px; padding: 8px 12px;
  border: 1px solid #cfdcea; border-radius: 8px; font-size: 12.5px;
}
.plist { max-height: 620px; overflow: auto; }
.pitem {
  padding: 10px 12px; border-radius: 8px; cursor: pointer;
  border-bottom: 1px solid #f2f6fb;
}
.pitem:hover { background: #f6f9fd; }
.pitem.on { background: #eaf3fd; }
.pname { font-size: 13.5px; color: #1a2738; }
.pmeta { margin-top: 3px; font-size: 11px; color: #8493a6; }

.detail { padding: 20px 22px; min-height: 300px; }
.detail-head { display: flex; align-items: baseline; justify-content: space-between; padding-bottom: 12px; border-bottom: 1px solid #eef3f9; }
.detail-head b { font-size: 15px; color: #0b2340; }

.vlist { margin-top: 14px; display: grid; gap: 12px; }
.vitem { border: 1px solid #e8eef6; border-radius: 10px; padding: 14px 16px; }
.vtop { display: flex; align-items: baseline; gap: 10px; }
.vtop b { font-size: 13.5px; color: #0b2340; font-variant-numeric: tabular-nums; }
.vtop .tag { margin-left: auto; }
.vline { margin-top: 8px; font-size: 12.5px; color: #1a2738; }
.vline span { color: #8493a6; margin-right: 8px; }
.vitems { margin-top: 8px; border-top: 1px dashed #e8eef6; padding-top: 8px; }
.vtreat { display: flex; gap: 10px; font-size: 12.5px; padding: 3px 0; color: #1a2738; }
.vtreat .t-name { flex: 1; }
.vtreat .t-qty { color: #8493a6; }
.vtreat .t-fee { width: 84px; text-align: right; font-variant-numeric: tabular-nums; }
.vsum { margin-top: 8px; text-align: right; font-size: 12.5px; color: #4d5e73; }
.vsum b { color: #c47b16; font-size: 14px; }

@media (max-width: 960px) {
  .split-record { grid-template-columns: 1fr; }
}
</style>
