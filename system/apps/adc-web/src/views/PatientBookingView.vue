<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { api, ApiError, type Clinic, type Slot, type TreatmentItem } from '../api'

/**
 * 官网自助预约（公开，不需要登录）。
 *
 * 三步走：选诊所/项目/日期 → 选医生与时段 → 填姓名手机号提交。
 * 可约时段直接复用 /api/availability —— 资质匹配、排班覆盖、时段排他都在服务端算好，
 * 前端只负责把结果画出来，不自己判断“能不能约”。
 */
const router = useRouter()

const clinics = ref<Clinic[]>([])
/** 医生名片（履历、荣誉、接诊量），按 employeeId 索引；取不到就退化成只有姓名职称。 */
const cards = ref<Record<number, any>>({})
const items = ref<TreatmentItem[]>([])
const slots = ref<Slot[]>([])
const loading = ref(false)
const submitting = ref(false)
const err = ref('')
const done = ref<any>(null)

const form = reactive({
  clinicId: 0,
  itemIds: [] as number[],
  date: '',
  employeeId: 0,
  start: '',
  fullName: '',
  gender: '女',
  phone: '',
  // 演示示例：验证码固定 123456，进页面就填好。正式环境走短信下发时把默认值去掉。
  smsCode: '123456'
})

const phoneOk = computed(() => /^1[3-9]\d{9}$/.test(form.phone.trim()))

function ymd(d: Date) {
  const p = (n: number) => String(n).padStart(2, '0')
  return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate())
}
/** 用本地日期，不要用 toISOString()：它是 UTC，晚上 8 点后会退回前一天。 */
function today() {
  return ymd(new Date())
}
function maxDate() {
  const d = new Date()
  d.setMonth(d.getMonth() + 1)
  return ymd(d)
}

function addDays(from: string, n: number) {
  const d = new Date(from + 'T00:00:00')
  d.setDate(d.getDate() + n)
  return ymd(d)
}

/**
 * 找最早可约的那一天（按天往后找，找到就停）。
 *
 * 为什么需要：默认日期是今天，但门诊 18:00 就结束，19 点打开页面
 * 拿到的是空数组，整块"选择医生与时段"是白的，看起来像系统坏了。
 * 逐天查而不是 14 天并行：并行会在 2 核服务器上把响应拖到好几秒，
 * 实际通常只差一天，查一两次就能命中。
 */
async function firstAvailableDate(from: string, days = 14): Promise<string> {
  for (let i = 0; i < days; i++) {
    const d = addDays(from, i)
    try {
      const r = await api.availability({ date: d, clinicId: form.clinicId, treatmentItemIds: form.itemIds, minutes: 30 })
      if (r.length) return d
    } catch { /* 单日查询失败按没有位置处理，继续看下一天 */ }
  }
  return ''
}

/** honors 是多行文本，卡片上只取第一行，完整版在 tooltip 里。 */
function firstHonor(h: string) {
  return (h || '').split('\n').filter(Boolean)[0] || ''
}

onMounted(async () => {
  form.date = today()
  try {
    clinics.value = (await api.clinics()).filter((c) => c.status === '营业')
    form.clinicId = clinics.value[0]?.clinicId || 0
    items.value = (await api.treatmentItems()).filter((i) => i.active)
    // 医生名片：头像、学历、荣誉、累计接诊量。取不到不影响预约，只是卡片变简版
    try {
      const list = await api.publicDentists()
      const map: Record<number, any> = {}
      list.forEach((d: any) => { map[d.employeeId] = d })
      cards.value = map
    } catch { cards.value = {} }
    if (form.clinicId) {
      // 先查今天：营业时间内有位置就直接展示，不用多查
      await query()
      if (!slots.value.length) {
        // 今天没位置（已过营业时间/约满）：按天往后找，找到第一个有位置的再查一次
        loading.value = true
        const next = await firstAvailableDate(addDays(today(), 1))
        if (next) {
          form.date = next
          await query()
        } else {
          loading.value = false
        }
      }
    }
  } catch (e) {
    err.value = e instanceof ApiError ? e.message : String(e)
  }
})

const groups = computed(() => {
  const map = new Map<number, { employeeId: number; name: string; title: string; card: any; list: Slot[] }>()
  for (const s of slots.value) {
    if (!map.has(s.employeeId)) {
      map.set(s.employeeId, {
        employeeId: s.employeeId,
        name: s.dentistName,
        title: (s as any).title || '',
        card: cards.value[s.employeeId] || null,
        list: []
      })
    }
    map.get(s.employeeId)!.list.push(s)
  }
  return Array.from(map.values())
})

const picked = computed(() => slots.value.find((s) => s.employeeId === form.employeeId && s.start === form.start))

async function query() {
  if (!form.clinicId) return
  loading.value = true
  err.value = ''
  try {
    slots.value = await api.availability({
      date: form.date,
      clinicId: form.clinicId,
      treatmentItemIds: form.itemIds,
      minutes: 30
    })
    if (!slots.value.some((s) => s.employeeId === form.employeeId && s.start === form.start)) {
      form.employeeId = 0
      form.start = ''
    }
  } catch (e) {
    err.value = e instanceof ApiError ? e.message : String(e)
    slots.value = []
  } finally {
    loading.value = false
  }
}

function toggleItem(id: number) {
  const i = form.itemIds.indexOf(id)
  if (i >= 0) form.itemIds.splice(i, 1)
  else form.itemIds.push(id)
  query()
}

function pick(s: Slot) {
  form.employeeId = s.employeeId
  form.start = s.start
}

function hhmm(t: string) {
  return (t || '').slice(11, 16)
}

async function submit() {
  if (submitting.value) return
  err.value = ''
  if (!picked.value) { err.value = '请先选择医生与时段'; return }
  if (!form.fullName.trim()) { err.value = '请填写姓名'; return }
  if (!phoneOk.value) { err.value = '请填写 11 位手机号'; return }
  if (!/^\d{4,6}$/.test(form.smsCode.trim())) { err.value = '请填写短信验证码'; return }

  submitting.value = true
  try {
    const res: any = await api.publicBook({
      fullName: form.fullName.trim(),
      gender: form.gender,
      phone: form.phone.trim(),
      smsCode: form.smsCode.trim(),
      clinicId: form.clinicId,
      employeeId: form.employeeId,
      appointmentTime: form.start,
      expectedMinutes: 30,
      treatmentItemIds: form.itemIds
    })
    done.value = res?.appointment || res
  } catch (e) {
    err.value = e instanceof ApiError ? e.message : String(e)
  } finally {
    submitting.value = false
  }
}

function money(v: number) { return '¥' + Number(v).toFixed(0) }
</script>

<template>
  <div class="bk">
    <header class="bar">
      <div class="bar-in">
        <div class="logo" @click="router.push('/portal')">
          <span class="mark">A</span>
          <b>安德鲁牙科 · 在线预约</b>
        </div>
        <a class="back" @click="router.push('/portal')">返回官网</a>
      </div>
    </header>

    <main class="main">
      <!-- 成功页 -->
      <div v-if="done" class="ok">
        <div class="ok-ico">✓</div>
        <h2>预约成功</h2>
        <p class="ok-no">预约单号 <b>{{ done.appointmentNo }}</b></p>
        <div class="ok-card">
          <div><span>就诊时间</span><b>{{ (done.appointmentTime || '').replace('T', ' ').slice(0, 16) }}</b></div>
          <div><span>诊所</span><b>{{ done.clinicName }}</b></div>
          <div><span>医生</span><b>{{ done.dentistName }}</b></div>
        </div>
        <p class="ok-tip">请提前 10 分钟到店，携带身份证件。如需改期，请致电 020-8888 6688。</p>
        <button class="primary" @click="router.push('/portal')">返回官网</button>
      </div>

      <template v-else>
        <h1 class="title">在线预约</h1>
        <p class="sub">不需要注册，填完信息就能约。也可以微信扫码用小程序预约，或致电 020-8888 6688 由前台代约。</p>

        <div v-if="err" class="err">{{ err }}</div>

        <section class="step">
          <h3><i>1</i>选择诊所与项目</h3>
          <div class="clinics">
            <button
              v-for="c in clinics" :key="c.clinicId"
              class="clinic" :class="{ on: form.clinicId === c.clinicId }"
              @click="form.clinicId = c.clinicId; form.employeeId = 0; form.start = ''; query()"
            >
              <b>{{ c.clinicName }}</b>
              <span>{{ c.city }} · {{ c.address }}</span>
            </button>
          </div>

          <div class="items">
            <button
              v-for="i in items" :key="i.itemId"
              class="item" :class="{ on: form.itemIds.includes(i.itemId) }"
              @click="toggleItem(i.itemId)"
            >
              <b>{{ i.itemName }}</b><span>{{ money(i.unitPrice) }}</span>
            </button>
          </div>

          <div class="date">
            <label>就诊日期</label>
            <input type="date" v-model="form.date" :min="today()" :max="maxDate()" @change="query" />
            <span class="hint">
              可约 {{ today() }} 起至 {{ maxDate() }}；门诊 08:00–12:00、14:00–18:00，30 分钟一格<template v-if="form.date !== today() && form.date"> · 今天已无空位，已跳到 {{ form.date }}</template>
            </span>
          </div>
        </section>

        <section class="step">
          <h3><i>2</i>选择医生与时段</h3>
          <p v-if="loading" class="muted">正在查询可约时段…</p>
          <p v-else-if="!groups.length" class="muted">
            这一天没有可约时段（{{ form.date === today() ? '今天已过营业时间或已约满' : '可能不在排班内' }}）。
            可以换个日期，或去掉一个治疗项目——项目越多，能满足资质与时长要求的医生越少。
          </p>
          <div v-else class="docs">
            <div v-for="g in groups" :key="g.employeeId" class="doc">
              <div class="doc-head">
                <img class="doc-avatar" :src="g.card?.avatarPath || '/roles/dentist.jpg'" :alt="g.name" />
                <div class="doc-main">
                  <div class="doc-name">
                    <b>{{ g.name }}</b><span>{{ g.title }}</span>
                    <em>{{ g.list.length }} 个时段可约</em>
                  </div>
                  <div v-if="g.card" class="doc-meta">
                    累计接诊 <b>{{ g.card.totalAppointments }}</b> 人次 · 本月 {{ g.card.monthAppointments }} 人次
                    <template v-if="g.card.education"> · {{ g.card.education }}</template>
                    <template v-if="g.card.school">（{{ g.card.school }}）</template>
                  </div>
                  <div v-if="g.card?.specialtyTags" class="doc-tags">擅长：{{ g.card.specialtyTags }}</div>
                  <div v-if="g.card?.honors" class="doc-honor" :title="g.card.honors">荣誉：{{ firstHonor(g.card.honors) }}</div>
                </div>
              </div>
              <div class="slots">
                <button
                  v-for="s in g.list" :key="s.start"
                  class="slot" :class="{ on: form.employeeId === g.employeeId && form.start === s.start }"
                  @click="pick(s)"
                >{{ hhmm(s.start) }}</button>
              </div>
            </div>
          </div>
        </section>

        <section class="step">
          <h3><i>3</i>填写就诊人信息</h3>
          <div class="form">
            <label>姓名<input v-model="form.fullName" placeholder="与身份证一致" maxlength="30" /></label>
            <label>性别
              <select v-model="form.gender">
                <option value="女">女</option>
                <option value="男">男</option>
              </select>
            </label>
            <label>手机号<input v-model="form.phone" placeholder="11 位手机号" maxlength="11" /></label>
          </div>

          <div class="sms">
            <label class="sms-label">短信验证码
              <span class="sms-box">
                <input v-model="form.smsCode" maxlength="6" placeholder="6 位数字" />
                <span class="sms-fixed">示例 {{ form.smsCode || '123456' }}</span>
              </span>
            </label>
            <p class="sms-demo">
              课程演示：验证码固定为 <b>123456</b>，已自动填好；正式环境会发送到手机短信。
            </p>
          </div>

          <p class="hint">手机号用于建立就诊档案与到店核对；已有档案会自动复用，不会重复建档。</p>
        </section>

        <div class="submit-bar">
          <div class="picked" v-if="picked">
            {{ form.date }} {{ hhmm(form.start) }} · {{ picked.dentistName }} · {{ picked.clinicName }}
          </div>
          <div class="picked muted" v-else>还没选时段</div>
          <button class="primary" :disabled="submitting" @click="submit">
            {{ submitting ? '提交中…' : '确认预约' }}
          </button>
        </div>
      </template>
    </main>
  </div>
</template>

<style scoped>
.bk { min-height: 100vh; background: #f6f9fd; color: #1a2738; }
.bar { position: sticky; top: 0; z-index: 20; background: #fff; border-bottom: 1px solid #e8eef6; }
.bar-in { max-width: 960px; margin: 0 auto; height: 62px; display: flex; align-items: center; padding: 0 22px; }
.logo { display: flex; align-items: center; gap: 10px; cursor: pointer; }
.mark {
  width: 30px; height: 30px; border-radius: 8px; display: grid; place-items: center;
  background: linear-gradient(140deg, #2f7cc4, #0e9f8a); color: #fff; font-weight: 700;
}
.logo b { font-size: 14.5px; }
.back { margin-left: auto; font-size: 13px; color: #2f7cc4; cursor: pointer; }

.main { max-width: 960px; margin: 0 auto; padding: 34px 22px 80px; }
.title { margin: 0; font-size: 26px; color: #0b2340; }
.sub { margin: 10px 0 26px; font-size: 13.5px; line-height: 1.9; color: #7a8899; }
.err {
  margin-bottom: 18px; padding: 12px 16px; border-radius: 10px;
  background: #fdecea; color: #b03a2e; font-size: 13px;
}

.step {
  background: #fff; border: 1px solid #e8eef6; border-radius: 16px;
  padding: 22px 24px 24px; margin-bottom: 18px;
}
.step h3 { display: flex; align-items: center; gap: 10px; margin: 0 0 16px; font-size: 15.5px; color: #0b2340; }
.step h3 i {
  width: 22px; height: 22px; border-radius: 50%; font-style: normal;
  font-size: 12px; display: grid; place-items: center;
  background: #e8f2fc; color: #1a5488;
}

.clinics { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px; }
.clinic {
  text-align: left; padding: 14px 16px; border-radius: 12px; cursor: pointer;
  border: 1px solid #e4ebf3; background: #fbfdff;
}
.clinic.on { border-color: #2f7cc4; background: #f2f8fe; }
.clinic b { display: block; font-size: 13.5px; color: #0b2340; }
.clinic span { display: block; margin-top: 6px; font-size: 11.5px; color: #8493a6; }

.items { display: flex; flex-wrap: wrap; gap: 10px; margin: 18px 0 4px; }
.item {
  padding: 8px 14px; border-radius: 20px; cursor: pointer;
  border: 1px solid #e4ebf3; background: #fff; font-size: 12.5px;
}
.item b { font-weight: 500; }
.item span { margin-left: 6px; color: #c47b16; }
.item.on { border-color: #0e9f8a; background: #eefaf7; color: #0b6b5c; }

.date { display: flex; align-items: center; gap: 14px; margin-top: 18px; flex-wrap: wrap; }
.date label { font-size: 13px; color: #4d5e73; }
.date input { padding: 8px 12px; border: 1px solid #cfdcea; border-radius: 8px; font-size: 13px; }
.hint { font-size: 12px; color: #98a5b5; }
.scope { margin: 12px 0 0; line-height: 1.7; }

.docs { display: grid; gap: 14px; }
.doc { border: 1px solid #e8eef6; border-radius: 12px; padding: 16px 18px; }
.doc-head { display: flex; align-items: flex-start; gap: 14px; margin-bottom: 12px; }
.doc-avatar {
  width: 56px; height: 56px; border-radius: 50%; object-fit: cover;
  flex: 0 0 auto; border: 2px solid #e8f2fc; background: #f3f7fc;
}
.doc-main { flex: 1; min-width: 0; }
.doc-name { display: flex; align-items: center; gap: 8px; }
.doc-name b { font-size: 15px; color: #0b2340; }
.doc-name span { font-size: 11.5px; color: #1a5488; background: #e8f2fc; padding: 2px 8px; border-radius: 8px; }
.doc-name em { margin-left: auto; font-style: normal; font-size: 11.5px; color: #98a5b5; }
.doc-meta { margin-top: 5px; font-size: 11.5px; color: #5b6b7f; }
.doc-meta b { color: #1a5488; }
.doc-tags, .doc-honor {
  margin-top: 4px; font-size: 11.5px; color: #8493a6;
  white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}
.slots { display: flex; flex-wrap: wrap; gap: 8px; }
.slot {
  padding: 7px 13px; border-radius: 8px; cursor: pointer; font-size: 12.5px;
  border: 1px solid #cfdcea; background: #fff; color: #1a5488;
  font-variant-numeric: tabular-nums;
}
.slot.on { background: #2f7cc4; border-color: #2f7cc4; color: #fff; }
.muted { font-size: 13px; color: #98a5b5; }

.form { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
.form label { display: flex; flex-direction: column; gap: 7px; font-size: 12.5px; color: #4d5e73; }
.sms { margin-top: 14px; }
.sms-label { display: flex; flex-direction: column; gap: 7px; font-size: 12.5px; color: #4d5e73; }
.sms-box { display: flex; gap: 10px; }
.sms-box input {
  flex: 1; padding: 9px 12px; border: 1px solid #cfdcea; border-radius: 8px; font-size: 13px;
}
.sms-fixed {
  flex: 0 0 auto; display: flex; align-items: center; padding: 0 14px;
  border-radius: 8px; border: 1px dashed #bcd7ef; background: #f2f8fe;
  color: #1a5488; font-size: 12.5px; letter-spacing: 1px;
}
.sms-demo { margin: 10px 0 0; font-size: 12.5px; color: #0b6b5c; }
.sms-demo b { letter-spacing: 2px; font-size: 14px; }
.sms-err { margin: 8px 0 0; font-size: 12px; color: #b03a2e; }

.form input, .form select {
  padding: 9px 12px; border: 1px solid #cfdcea; border-radius: 8px; font-size: 13px; background: #fff;
}

.submit-bar {
  position: sticky; bottom: 0; margin-top: 8px; padding: 16px 20px;
  background: #fff; border: 1px solid #e8eef6; border-radius: 14px;
  display: flex; align-items: center; gap: 16px;
  box-shadow: 0 -6px 20px rgba(11,35,64,.06);
}
.picked { font-size: 13px; color: #1a2738; }
.primary {
  margin-left: auto; padding: 11px 26px; border: 0; border-radius: 9px; cursor: pointer;
  background: linear-gradient(120deg, #2f7cc4, #0e9f8a); color: #fff; font-size: 14px;
}
.primary:disabled { opacity: .6; cursor: default; }

.ok { max-width: 520px; margin: 40px auto; text-align: center; }
.ok-ico {
  width: 58px; height: 58px; margin: 0 auto 18px; border-radius: 50%;
  display: grid; place-items: center; font-size: 28px; color: #fff;
  background: linear-gradient(140deg, #2f7cc4, #0e9f8a);
}
.ok h2 { margin: 0 0 10px; font-size: 24px; color: #0b2340; }
.ok-no { margin: 0 0 22px; font-size: 13.5px; color: #7a8899; }
.ok-card {
  background: #fff; border: 1px solid #e8eef6; border-radius: 14px; padding: 18px 22px;
  text-align: left;
}
.ok-card div { display: flex; justify-content: space-between; padding: 8px 0; font-size: 13px; }
.ok-card span { color: #8493a6; }
.ok-card b { color: #0b2340; }
.ok-tip { margin: 20px 0; font-size: 12.5px; color: #98a5b5; line-height: 1.8; }

@media (max-width: 780px) {
  .clinics, .form { grid-template-columns: 1fr; }
  .submit-bar { flex-direction: column; align-items: stretch; }
  .primary { margin-left: 0; }
}
</style>
