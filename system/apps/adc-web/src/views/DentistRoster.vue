<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useRoute } from 'vue-router'
import { api, type DentistCard } from '../api'

/**
 * UC-02 选牙医 · 对外名片的员工端视图。
 *
 * 患者在小程序里看到的就是这份数据：头像、职称、学历、擅长、接诊量与简介。
 * 这里把它放到总部工作台，方便核对"患者看到的到底是哪一版"；
 * 证书编号、资质有效期等管理口径字段仍留在 UC-06 资质维护页，不在本页出现。
 */
const cards = ref<DentistCard[]>([])
const current = ref<DentistCard | null>(null)
const err = ref('')
const loading = ref(true)

/** 同一个页面挂在前台与总部两个入口，副标题按入口换说法。 */
const route = useRoute()
const sub = computed(() => route.meta.ws === 'reception'
  ? 'UC-02 · 电话 / 到店预约时帮患者挑医生 · 与小程序展示同一份数据'
  : 'UC-02 · 患者在小程序选医生时看到的就是这份内容 · 累计挂号 = 上线前台账 + 系统实时统计')

onMounted(async () => {
  try {
    cards.value = await api.dentistCards()
  } catch (e: any) {
    err.value = e?.message || '牙医名片加载失败'
  } finally {
    loading.value = false
  }
})

function tags(s: string | null): string[] {
  return (s || '').split('、').filter(Boolean)
}

function honors(s: string | null): string[] {
  return (s || '').split('\n').filter(Boolean)
}

function n(v: number): string {
  return v.toLocaleString('zh-CN')
}
</script>

<template>
  <div class="page-head">
    <h2>牙医名片</h2>
    <span class="sub">{{ sub }}</span>
  </div>

  <div v-if="err" class="notice error">{{ err }}</div>
  <div v-if="loading" class="notice">正在读取牙医名片…</div>
  <div v-if="!loading && !cards.length" class="notice warn">暂无已录入简介的牙医。</div>

  <div class="roster">
    <article v-for="d in cards" :key="d.employeeId" class="doc" @click="current = d">
      <div class="doc-top">
        <img :src="d.avatarPath" :alt="d.fullName + '形象照'" />
        <div class="doc-id">
          <div class="doc-name">
            {{ d.fullName }}
            <span class="doc-badge">{{ d.title || '牙医' }}</span>
          </div>
          <div class="doc-edu">
            {{ d.education }} · {{ d.school }}<template v-if="d.graduateYear"> · {{ d.graduateYear }} 届</template>
          </div>
          <div class="doc-tags">
            <span v-for="t in tags(d.specialtyTags)" :key="t">{{ t }}</span>
          </div>
        </div>
      </div>

      <div class="doc-stats">
        <div><b>{{ n(d.totalAppointments) }}</b><span>累计挂号</span></div>
        <div><b>{{ d.monthAppointments }}</b><span>本月预约</span></div>
        <div><b>{{ d.patientCount }}</b><span>系统内患者</span></div>
        <div><b>{{ d.practiceYears }}</b><span>执业年限</span></div>
      </div>

      <p class="doc-intro">{{ d.intro }}</p>
      <div class="doc-bottom">
        <span>出诊：{{ d.clinicNames || '—' }}</span>
        <em>查看完整简历 →</em>
      </div>
    </article>
  </div>

  <div v-if="current" class="mask" @click.self="current = null">
    <div class="sheet">
      <button class="close" @click="current = null">×</button>
      <div class="sheet-head">
        <img :src="current.avatarPath" :alt="current.fullName + '形象照'" />
        <div>
          <h3>{{ current.fullName }} <span>{{ current.title || '牙医' }}</span></h3>
          <p>{{ current.education }} · {{ current.school }}<template v-if="current.graduateYear"> · {{ current.graduateYear }} 届</template></p>
          <p class="dim">{{ current.specialty }} · 执业 {{ current.practiceYears }} 年 · {{ current.clinicNames }}</p>
        </div>
      </div>

      <div class="sheet-stats">
        <div><b>{{ n(current.totalAppointments) }}</b><span>累计挂号</span></div>
        <div><b>{{ n(current.completedVisits) }}</b><span>已完成就诊</span></div>
        <div><b>{{ current.monthAppointments }}</b><span>本月预约</span></div>
        <div><b>{{ current.patientCount }}</b><span>系统内患者</span></div>
      </div>

      <h4>一句话介绍</h4>
      <p class="sheet-text">{{ current.intro }}</p>

      <h4>擅长方向</h4>
      <div class="doc-tags"><span v-for="t in tags(current.specialtyTags)" :key="t">{{ t }}</span></div>

      <h4>履历与荣誉</h4>
      <ul class="honors">
        <li v-for="h in honors(current.honors)" :key="h">{{ h }}</li>
      </ul>

      <p class="tip">这份简历同步展示在患者端小程序的预约页，医生可点开头像查看。</p>
    </div>
  </div>
</template>

<style scoped>
.roster {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(320px, 1fr));
  gap: 18px;
}

.doc {
  background: var(--card, #fff);
  border: 1px solid var(--line, #e1e8f0);
  border-radius: 14px;
  padding: 20px;
  cursor: pointer;
  transition: transform .18s ease, box-shadow .18s ease, border-color .18s ease;
  box-shadow: var(--shadow, 0 1px 2px rgba(11,35,64,.05));
}

.doc:hover {
  transform: translateY(-3px);
  border-color: var(--adc-blue-500, #2f7cc4);
  box-shadow: var(--shadow-hover, 0 12px 28px rgba(11,35,64,.1));
}

.doc-top { display: flex; gap: 14px; align-items: center; height: 116px; overflow: hidden; }
.doc-top img {
  width: 84px; height: 84px; flex: 0 0 84px;
  border-radius: 50%; object-fit: cover;
  border: 3px solid #fff;
  box-shadow: 0 0 0 1px var(--line, #e1e8f0);
}
.doc-id { min-width: 0; }
.doc-name { font-size: 19px; font-weight: 600; color: var(--adc-blue-900, #0b2340); }
.doc-badge {
  display: inline-block; margin-left: 6px; padding: 2px 9px;
  border-radius: 10px; font-size: 11px; font-weight: 400;
  background: #e8f2fc; color: var(--adc-blue-700, #1a5488);
  vertical-align: 3px;
}
.doc-edu {
  margin-top: 6px; font-size: 12px; color: var(--ink-3, #8493a6);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical;
  overflow: hidden; line-height: 1.5;
}
.doc-tags {
  display: flex; flex-wrap: nowrap; gap: 5px; margin-top: 8px;
  overflow: hidden; white-space: nowrap;
}
.doc-tags span {
  flex: 0 0 auto;
  font-size: 11px; padding: 3px 8px; border-radius: 5px;
  color: var(--adc-teal, #0e9f8a); background: #e9f8f5;
}

.doc-stats {
  display: grid; grid-template-columns: repeat(4, 1fr);
  margin: 18px 0 14px; padding: 12px 0;
  border-top: 1px solid var(--line, #e1e8f0);
  border-bottom: 1px solid var(--line, #e1e8f0);
}
.doc-stats div { text-align: center; border-right: 1px solid var(--line, #e1e8f0); }
.doc-stats div:last-child { border-right: 0; }
.doc-stats b { display: block; font-size: 18px; color: var(--adc-blue-900, #0b2340); }
.doc-stats span { display: block; margin-top: 2px; font-size: 10.5px; color: var(--ink-3, #8493a6); }
.doc-intro { margin: 0; min-height: 42px; font-size: 12.5px; line-height: 1.7; color: var(--ink-2, #4d5e73); }
.doc-bottom {
  display: flex; justify-content: space-between; align-items: center;
  margin-top: 14px; font-size: 11.5px; color: var(--ink-3, #8493a6);
}
.doc-bottom em { color: var(--adc-blue-500, #2f7cc4); font-style: normal; }

.mask {
  position: fixed; inset: 0; z-index: 50;
  background: rgba(8, 26, 48, .45);
  display: flex; align-items: center; justify-content: center;
  padding: 24px;
}
.sheet {
  position: relative; width: 620px; max-width: 100%; max-height: 90vh; overflow: auto;
  background: #fff; border-radius: 16px; padding: 28px 30px;
  box-shadow: 0 24px 70px rgba(8, 26, 48, .28);
}
.close {
  position: absolute; right: 16px; top: 12px;
  border: 0; background: transparent; font-size: 26px; line-height: 1;
  color: var(--ink-3, #8493a6); cursor: pointer;
}
.sheet-head { display: flex; gap: 18px; align-items: center; }
.sheet-head img { width: 108px; height: 108px; border-radius: 50%; object-fit: cover; }
.sheet-head h3 { margin: 0; font-size: 22px; color: var(--adc-blue-900, #0b2340); }
.sheet-head h3 span { font-size: 12px; font-weight: 400; color: var(--adc-blue-700, #1a5488); }
.sheet-head p { margin: 7px 0 0; font-size: 12.5px; color: var(--ink-2, #4d5e73); }
.sheet-head p.dim { color: var(--ink-3, #8493a6); }
.sheet-stats {
  display: grid; grid-template-columns: repeat(4, 1fr);
  margin: 20px 0; padding: 14px 0;
  background: #f6f9fd; border-radius: 10px;
}
.sheet-stats div { text-align: center; }
.sheet-stats b { display: block; font-size: 20px; color: var(--adc-blue-900, #0b2340); }
.sheet-stats span { display: block; font-size: 11px; color: var(--ink-3, #8493a6); }
.sheet h4 {
  margin: 20px 0 8px; font-size: 13px; font-weight: 600;
  color: var(--adc-blue-900, #0b2340);
}
.sheet-text { margin: 0; font-size: 13px; line-height: 1.8; color: var(--ink-2, #4d5e73); }
.honors { margin: 0; padding-left: 18px; font-size: 12.5px; line-height: 1.9; color: var(--ink-2, #4d5e73); }
.tip {
  margin: 22px 0 0; padding-top: 12px; border-top: 1px dashed var(--line, #e1e8f0);
  font-size: 11.5px; color: var(--ink-3, #8493a6);
}

@media (max-width: 720px) {
  .roster { grid-template-columns: 1fr; }
  .doc-stats, .sheet-stats { grid-template-columns: repeat(2, 1fr); row-gap: 10px; }
}
</style>
