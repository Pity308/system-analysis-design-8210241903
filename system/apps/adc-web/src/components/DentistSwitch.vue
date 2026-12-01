<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { api, type DentistCard } from '../api'
import { session } from '../stores/session'

/**
 * 医生切换条（仅演示/总部视角出现）。
 *
 * 为什么需要它：演示账号的票据是 ADMIN，顶栏「演示身份」只在
 * 前台 / 牙医 / 总部 之间换视角，并没有"换成周敏"这个动作。
 * 原先牙医视角固定给陈立群，于是切来切去看到的都是陈立群的患者，
 * 看起来就像"三个医生数据一样"——不是没隔离，是根本没换人。
 *
 * 真登录牙医账号时这一条不渲染：票里的 employeeId 说了算，选了也没用。
 */
const emit = defineEmits<{ (e: 'change', id: number): void }>()

const isDentist = computed(() => session.profile?.roleCode === 'DENTIST')
const doctors = ref<DentistCard[]>([])
const picked = ref<number | null>(session.dentistId || null)

async function load() {
  if (isDentist.value) return
  try {
    doctors.value = await api.dentistCards()
    if (!doctors.value.length) return
    const preferred = session.dentistId
      || Number(localStorage.getItem('adc_myschedule_doctor') || 0)
    const hit = doctors.value.find((d) => d.employeeId === preferred)
    // 初次也要通知父组件：否则页面带着空 id 查了一次，之后不再刷新，首屏是空的
    apply(hit || doctors.value[0], true)
  } catch {
    doctors.value = []
  }
}

function apply(d: DentistCard, notify = true) {
  picked.value = d.employeeId
  session.dentistId = d.employeeId
  session.dentistName = d.fullName
  localStorage.setItem('adc_myschedule_doctor', String(d.employeeId))
  if (notify) emit('change', d.employeeId)
}

onMounted(load)
</script>

<template>
  <div v-if="!isDentist && doctors.length" class="picker">
    <span class="picker-label">查看哪位医生</span>
    <button
      v-for="d in doctors" :key="d.employeeId"
      class="picker-btn" :class="{ on: picked === d.employeeId }"
      @click="apply(d)"
    >
      {{ d.fullName }}
      <em>{{ d.title }}</em>
    </button>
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
</style>
