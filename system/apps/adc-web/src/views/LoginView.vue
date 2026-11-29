<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { api, ApiError, type StaffProfile } from '../api'
import { auth } from '../api/http'
import ToothChart from '../components/ToothChart.vue'
import ToothIcon from '../components/ToothIcon.vue'
import { applyProfile, session } from '../stores/session'

const router = useRouter()
const route = useRoute()

const form = reactive({ username: '', password: '' })
const err = ref('')
const loading = ref(false)
const dbOk = ref<boolean | null>(null)

/**
 * 统一演示账号：课程演示用，写在这里比写在 PDF 里好找。上线前必须删掉这一块。
 *
 * 数据库里仍然只有一个真实账号（总部管理员 zhengwei），这里把入口收敛成 demo；
 * 登录后用顶栏的「演示身份」在三个视角之间切换，不用退出重登。
 * 服务端票据里的角色依然是 ADMIN，所有请求按 ADMIN 的准入规则执行。
 */
const DEMO_USERNAME = 'demo'
const REAL_DEMO_USERNAME = 'zhengwei'
const DEMO_PASSWORD = '123456'

onMounted(async () => {
  try {
    const h = await api.health()
    dbOk.value = h.status === 'UP'
  } catch {
    dbOk.value = false
  }
})

function fill() {
  form.username = DEMO_USERNAME
  form.password = DEMO_PASSWORD
}

function roleHome(p: StaffProfile) {
  switch (p.roleCode) {
    case 'DENTIST':
      return '/dentist/visit'
    case 'ADMIN':
      return '/hq/quarter'
    default:
      return '/reception/patient'
  }
}

async function submit() {
  if (loading.value) return
  err.value = ''
  if (!form.username.trim() || !form.password) {
    err.value = '请输入用户名与口令'
    return
  }
  loading.value = true
  try {
    const isDemo = form.username.trim() === DEMO_USERNAME
    const res = await api.login(isDemo ? REAL_DEMO_USERNAME : form.username.trim(), form.password)
    auth.save(res.token)
    applyProfile(res.profile)
    session.demoMode = isDemo
    localStorage.setItem('adc_demo_mode', isDemo ? '1' : '')
    const next = (route.query.next as string) || ''
    // 只接受站内的普通路径，避免 next 被塞成外站地址
    const safeNext = next.startsWith('/') && !next.startsWith('//') ? next : ''
    // 演示账号落在前台，方便顺着建档 → 预约 → 到诊 → 结算讲一遍
    router.replace(safeNext || (isDemo ? '/reception/patient' : roleHome(res.profile)))
  } catch (e) {
    err.value = e instanceof ApiError ? e.message : String(e)
    form.password = ''
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <div class="login-wrap">
    <section class="login-left">
      <div class="mark"><ToothIcon :size="42" tone="solid" /></div>
      <h1>安德鲁牙科连锁</h1>
      <p class="sub">ANDREW DENTAL CHAIN · 信息管理系统</p>

      <ul class="points">
        <li><b>前台收银台</b>建档、预约、到诊、收费，一条价值链走完</li>
        <li><b>牙医工作台</b>只看得到自己的当日就诊与治疗记录</li>
        <li><b>总部管理台</b>资质、诊所、季度业绩与经营报表</li>
      </ul>

      <div class="tooth-band">
        <ToothChart tone="dark" />
        <p>FDI 牙位标记法 · 11–48 覆盖全口 32 颗恒牙</p>
      </div>

      <p class="foot">系统分析与设计 · 课程设计实现</p>
    </section>

    <section class="login-right">
      <div class="form-card">
        <h2>员工登录</h2>
        <p class="tip">
          <i class="dot" :style="{ background: dbOk === false ? '#b93b45' : '#12876f' }"></i>
          {{ dbOk === false ? '后端未连接' : dbOk === null ? '正在检查服务…' : '服务正常' }}
        </p>

        <div v-if="err" class="err">{{ err }}</div>

        <form @submit.prevent="submit">
          <label>用户名</label>
          <input v-model="form.username" autocomplete="username" placeholder="例如 demo" />

          <label>口令</label>
          <input
            v-model="form.password"
            type="password"
            autocomplete="current-password"
            placeholder="请输入登录口令"
          />

          <button class="submit" type="submit" :disabled="loading">
            {{ loading ? '登录中…' : '登录' }}
          </button>
        </form>

        <div class="demo" @click="fill">
          <div class="demo-title">统一演示账号 · 一个账号走完整条业务链</div>
          <div class="demo-row">
            <code>demo</code>
            <span>演示账号</span>
            <em>前台 / 牙医 / 总部</em>
          </div>
        </div>

        <p class="note">
          演示账号登录后，可用顶栏的「演示身份」在三个视角间切换，不必退出重登。
          患者请用微信小程序，此入口仅供员工。
        </p>

        <p class="demo-pwd">演示口令 <strong>123456</strong>（点击上方账号自动填入）</p>
      </div>
    </section>
  </div>
</template>

<style scoped>
.login-wrap {
  display: grid;
  grid-template-columns: 1fr 1fr;
  min-height: 100vh;
  background: var(--bg);
}

.login-left {
  background:
    radial-gradient(620px 420px at 18% 8%, rgba(74, 164, 230, 0.26), transparent 64%),
    radial-gradient(520px 420px at 92% 88%, rgba(14, 159, 138, 0.20), transparent 62%),
    linear-gradient(150deg, #0b2340 0%, #123a63 52%, #1a5488 100%);
  color: #fff;
  padding: 64px 56px;
  display: flex;
  flex-direction: column;
  position: relative;
  overflow: hidden;
}

/* 右上角两圈极淡的同心圆，给纯色背景一点呼吸感 */
.login-left::before {
  content: "";
  position: absolute;
  width: 380px;
  height: 380px;
  border-radius: 50%;
  border: 1px solid rgba(255, 255, 255, 0.09);
  right: -130px;
  top: -110px;
  box-shadow: 0 0 0 58px rgba(255, 255, 255, 0.022), 0 0 0 116px rgba(255, 255, 255, 0.016);
}

.login-left > * {
  position: relative;
  z-index: 1;
}

.mark {
  width: 72px;
  height: 72px;
  border-radius: 20px;
  background: linear-gradient(145deg, rgba(255, 255, 255, 0.24), rgba(255, 255, 255, 0.07));
  border: 1px solid rgba(255, 255, 255, 0.32);
  backdrop-filter: blur(6px);
  display: grid;
  place-items: center;
  font-weight: 700;
  letter-spacing: 1px;
  margin-bottom: 28px;
  box-shadow: 0 8px 28px rgba(0, 0, 0, 0.18), inset 0 1px 0 rgba(255, 255, 255, 0.3);
}

.login-left h1 {
  font-size: 34px;
  letter-spacing: 1px;
}

.sub {
  margin: 8px 0 40px;
  color: rgba(255, 255, 255, 0.62);
  font-size: 13.5px;
  letter-spacing: 1.6px;
}

.points {
  list-style: none;
  padding: 0;
  margin: 0;
  display: grid;
  gap: 20px;
}

.points li {
  padding-left: 16px;
  border-left: 2px solid rgba(255, 255, 255, 0.28);
  color: rgba(255, 255, 255, 0.86);
  font-size: 15px;
  line-height: 1.7;
}

.points b {
  display: block;
  color: #fff;
  font-size: 16px;
  margin-bottom: 2px;
}

/* 左侧中下部的牙位图：让深色区不再是三行文字加一片空 */
.tooth-band {
  margin-top: 38px;
  padding: 20px 22px 18px;
  border-radius: 12px;
  background: rgba(255, 255, 255, 0.055);
  border: 1px solid rgba(255, 255, 255, 0.09);
  max-width: 500px;
}

/* 牙位图整体放大：16 列每颗从约 21px 到约 26px，牙冠形状更看得清 */
.tooth-band :deep(.tooth-chart) {
  max-width: 470px;
}

.tooth-band p {
  margin: 11px 0 0;
  font-size: 12.5px;
  color: rgba(255, 255, 255, 0.52);
  letter-spacing: 0.3px;
}

.foot {
  margin-top: auto;
  padding-top: 28px;
  color: rgba(255, 255, 255, 0.45);
  font-size: 13px;
}

.login-right {
  display: grid;
  place-items: center;
  padding: 40px 24px;
}

.form-card {
  width: 100%;
  max-width: 430px;
  background: var(--card);
  border: 1px solid var(--line);
  border-radius: 18px;
  padding: 36px 34px 28px;
  box-shadow: var(--shadow-pop);
  position: relative;
}

/* 卡片顶部一条品牌渐变，与系统顶栏呼应 */
.form-card::before {
  content: "";
  position: absolute;
  left: 32px;
  right: 32px;
  top: 0;
  height: 3px;
  border-radius: 0 0 3px 3px;
  background: linear-gradient(90deg, var(--adc-blue-700), var(--adc-teal));
}

.form-card h2 {
  font-size: 25px;
  letter-spacing: 0.3px;
}

.tip {
  margin: 8px 0 20px;
  font-size: 13px;
  color: var(--ink-3);
  display: flex;
  align-items: center;
  gap: 7px;
}

.dot {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  display: inline-block;
}

.err {
  background: #fdecec;
  border: 1px solid #f3c6c6;
  color: var(--adc-red);
  font-size: 12.5px;
  padding: 9px 11px;
  border-radius: 8px;
  margin-bottom: 14px;
}

form label {
  display: block;
  font-size: 13.5px;
  color: var(--ink-2);
  margin: 14px 0 6px;
}

form input {
  width: 100%;
  height: 46px;
  padding: 0 14px;
  border: 1px solid var(--line);
  border-radius: 9px;
  background: #fbfcfe;
  font-size: 14.5px;
  color: var(--ink);
  outline: none;
  transition: all 0.18s var(--ease);
}

form input:hover {
  border-color: #c5d4e5;
}

form input:focus {
  border-color: var(--adc-blue-500);
  background: #fff;
  box-shadow: 0 0 0 4px rgba(47, 124, 196, 0.12);
}

.submit {
  width: 100%;
  height: 48px;
  margin-top: 22px;
  border: 0;
  border-radius: 9px;
  background: linear-gradient(135deg, var(--adc-blue-700), var(--adc-blue-800));
  color: #fff;
  font-size: 15px;
  font-weight: 650;
  letter-spacing: 0.5px;
  cursor: pointer;
  box-shadow: 0 5px 16px rgba(18, 58, 99, 0.26);
  transition: all 0.2s var(--ease);
}

.submit:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow: 0 8px 22px rgba(18, 58, 99, 0.32);
  background: linear-gradient(135deg, var(--adc-blue-500), var(--adc-blue-700));
}

.submit:disabled {
  background: #9fb0c6;
  box-shadow: none;
  cursor: default;
  transform: none;
}

.demo {
  margin-top: 22px;
  border-top: 1px dashed var(--line);
  padding-top: 16px;
}

.demo-title {
  font-size: 12.5px;
  color: var(--ink-3);
  margin-bottom: 8px;
}

.demo-row {
  display: grid;
  grid-template-columns: 104px 84px 1fr;
  align-items: center;
  gap: 8px;
  padding: 8px 9px;
  border-radius: 8px;
  cursor: pointer;
  font-size: 13px;
  color: var(--ink-2);
  border: 1px solid transparent;
  transition: all 0.18s var(--ease);
}

.demo-row:hover {
  background: var(--adc-blue-100);
  border-color: #cfe1f4;
  transform: translateX(2px);
}

.demo-row code {
  font-size: 12.5px;
  color: var(--adc-blue-700);
}

.demo-row em {
  font-style: normal;
  color: var(--ink-3);
  font-size: 12.5px;
}

.note {
  margin: 18px 0 0;
  font-size: 12px;
  color: var(--ink-3);
  line-height: 1.7;
}

.demo-pwd {
  margin: 12px 0 0;
  padding: 9px 12px;
  border: 1px dashed var(--line, #d6dee8);
  border-radius: 8px;
  font-size: 13px;
  color: var(--ink-2, #43536b);
  background: var(--bg-soft, #f7f9fc);
  text-align: center;
}
.demo-pwd strong {
  color: var(--brand, #173f6b);
  font-size: 14px;
  letter-spacing: 0.5px;
}

@media (max-width: 900px) {
  .login-wrap {
    grid-template-columns: 1fr;
  }
  .login-left {
    display: none;
  }
}
</style>
