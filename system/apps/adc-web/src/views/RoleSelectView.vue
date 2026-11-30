<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRouter } from 'vue-router'
import { api, type Dentist } from '../api'
import ToothIcon from '../components/ToothIcon.vue'
import { session, signOut, workspacesOf } from '../stores/session'

/**
 * 登录后的身份选择页。
 *
 * 课程演示：一个账号进来，先看清三种角色各自能做什么，再点卡片进入对应工作台。
 * 服务端权限并没有被绕过——无权进入的卡片会置灰，路由守卫仍然会拦。
 */

const router = useRouter()
const busy = ref(false)

type RoleKey = 'reception' | 'dentist' | 'hq'

const roles: Array<{
  key: RoleKey
  name: string
  en: string
  tagline: string
  image: string
  tint: string
  entry: string
  items: string[]
}> = [
  {
    key: 'reception',
    name: '前台接待员',
    en: 'RECEPTIONIST',
    tagline: '患者进门后的第一站',
    image: '/roles/receptionist.jpg',
    tint: 'blue',
    entry: '/reception/patient',
    items: ['患者建档与自动查重', '受理电话 / 到店 / 小程序预约', '到诊登记与状态改写', '结算收款与红冲留痕'],
  },
  {
    key: 'dentist',
    name: '牙医',
    en: 'DENTIST',
    tagline: '只看得到自己的当日就诊',
    image: '/roles/dentist.jpg',
    tint: 'teal',
    entry: '/dentist/visit',
    items: ['查看分配给自己的到诊', '按 FDI 牙位记录治疗', '录入项目与消耗单位', '系统按目录单价试算费用'],
  },
  {
    key: 'hq',
    name: '总部管理者',
    en: 'ADMINISTRATOR',
    tagline: '跨诊所的统一经营视图',
    image: '/roles/manager.jpg',
    tint: 'indigo',
    entry: '/hq/clinic',
    items: ['诊所档案与椅位配置', '资质有效期与到期预警', '季度业绩与经营报表', '审计日志与跨诊所视图'],
  },
]

const allowed = computed(() => workspacesOf(session.profile?.roleCode))
const who = computed(() => session.profile?.fullName || '演示账号')

async function choose(role: (typeof roles)[number]) {
  if (busy.value || !allowed.value.includes(role.key)) return
  busy.value = true
  session.workspace = role.key
  // 切到牙医视角时选一位真实牙医，避免「当前牙医：」空白
  if (role.key === 'dentist' && !session.dentistId) {
    const code = session.profile?.roleCode
    if (code === 'ADMIN' || code === 'DENTIST') {
      try {
        const list: Dentist[] = await api.dentists()
        const pick = list.find((d) => d.fullName.includes('陈')) || list[0]
        if (pick) {
          session.dentistId = pick.employeeId
          session.dentistName = pick.fullName
        }
      } catch {
        /* 取牙医目录失败也要能进页面，工作台里有下拉可以再选 */
      }
    }
  }
  router.push(role.entry)
}

function back() {
  signOut()
}
</script>

<template>
  <div class="pick-wrap">
    <header class="pick-head">
      <div class="pick-brand">
        <span class="mark"><ToothIcon :size="26" tone="solid" /></span>
        <span class="pick-brand-name">安德鲁牙科连锁</span>
      </div>
      <span class="who">当前账号：{{ who }}</span>
      <button class="out" @click="back">退出登录</button>
    </header>

    <div class="intro">
      <h1>选择您的工作身份</h1>
      <p>一个账号，三种视角。选定后进入对应工作台，之后也能随时在顶栏切换。</p>
    </div>

    <div class="cards">
      <article
        v-for="r in roles"
        :key="r.key"
        class="card"
        :class="[r.tint, { locked: !allowed.includes(r.key) }]"
        @click="choose(r)"
      >
        <div class="pic">
          <img :src="r.image" :alt="r.name + '角色形象'" />
        </div>
        <div class="body">
          <div class="name">{{ r.name }}</div>
          <div class="en">{{ r.en }}</div>
          <div class="rank"><i />{{ r.tagline }}</div>
          <div class="cap-title">这个身份能做什么</div>
          <ul>
            <li v-for="x in r.items" :key="x">{{ x }}</li>
          </ul>
          <button class="enter" :disabled="!allowed.includes(r.key)" @click.stop="choose(r)">
            {{ allowed.includes(r.key) ? '以此身份进入' : '该账号无权进入' }}
          </button>
        </div>
      </article>
    </div>

    <p class="foot">角色权限由服务端签发的票据决定；置灰的身份不会被放行，改网址也进不去。</p>
  </div>
</template>

<style scoped>
.pick-wrap {
  min-height: 100vh;
  padding: 0 40px 30px;
  background:
    radial-gradient(700px 340px at 12% -10%, rgba(47, 124, 196, 0.14), transparent 66%),
    radial-gradient(620px 320px at 92% 108%, rgba(14, 159, 138, 0.12), transparent 64%),
    var(--bg, #f4f7fb);
}

.pick-head {
  height: 68px;
  display: flex;
  align-items: center;
  gap: 16px;
  border-bottom: 1px solid var(--line, #e1e8f0);
}

.pick-brand {
  display: flex;
  align-items: center;
  gap: 10px;
}

.mark {
  width: 38px;
  height: 38px;
  border-radius: 11px;
  display: grid;
  place-items: center;
  color: #fff;
  background: var(--adc-blue-900, #0b2340);
}

.pick-brand-name {
  font-size: 15px;
  font-weight: 500;
  color: var(--adc-blue-900, #0b2340);
}

.who {
  margin-left: auto;
  font-size: 12px;
  color: var(--ink-2, #4d5e73);
}

.out {
  border: 1px solid var(--line, #e1e8f0);
  background: #fff;
  border-radius: 8px;
  padding: 6px 12px;
  font-size: 12px;
  color: var(--ink-2, #4d5e73);
  cursor: pointer;
}

.out:hover {
  border-color: var(--adc-blue-500, #2f7cc4);
  color: var(--adc-blue-700, #1a5488);
}

.intro {
  text-align: center;
  padding: 28px 0 24px;
}

.intro h1 {
  font-size: 26px;
  font-weight: 500;
  color: var(--adc-blue-900, #0b2340);
  margin: 0 0 8px;
}

.intro p {
  font-size: 13px;
  color: var(--ink-3, #8493a6);
  margin: 0;
}

.cards {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 24px;
  max-width: 1120px;
  margin: 0 auto;
}

.card {
  background: var(--card, #fff);
  border: 1px solid var(--line, #e1e8f0);
  border-radius: 16px;
  overflow: hidden;
  /* 全局 .card 带了 18px/20px 内边距，这里要清零，图片才能顶到卡片边缘 */
  padding: 0;
  margin-bottom: 0;
  cursor: pointer;
  transition: transform 0.2s var(--ease, ease), box-shadow 0.2s var(--ease, ease), border-color 0.2s;
  box-shadow: var(--shadow, 0 1px 2px rgba(11, 35, 64, .04));
}

.card:hover:not(.locked) {
  transform: translateY(-5px);
  box-shadow: var(--shadow-hover, 0 14px 34px rgba(11, 35, 64, .11));
  border-color: var(--adc-blue-500, #2f7cc4);
}

.card.locked {
  opacity: 0.55;
  cursor: not-allowed;
}

.pic {
  height: 232px;
  position: relative;
  overflow: hidden;
  background: #e8f2fc;
}

.card.blue .pic { background: #e8f2fc; }
.card.teal .pic { background: #e4f7f3; }
.card.indigo .pic { background: #eeedfe; }

.pic img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: center top;
}

.rank {
  display: flex;
  align-items: center;
  gap: 6px;
  margin-top: 10px;
  font-size: 12px;
  color: var(--ink-3, #8493a6);
}

.rank i {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  flex: 0 0 6px;
}

.card.blue .rank i { background: var(--adc-blue-500, #2f7cc4); }
.card.teal .rank i { background: var(--adc-teal, #0e9f8a); }
.card.indigo .rank i { background: #4a4f8f; }

.body {
  padding: 18px 20px 20px;
}

.name {
  font-size: 19px;
  font-weight: 500;
  color: var(--adc-blue-900, #0b2340);
}

.en {
  font-size: 10.5px;
  letter-spacing: 1.4px;
  color: var(--ink-3, #8493a6);
  margin-top: 2px;
}

.cap-title {
  font-size: 11.5px;
  color: var(--ink-3, #8493a6);
  margin: 14px 0 7px;
  padding-top: 12px;
  border-top: 1px dashed var(--line, #e1e8f0);
}

.body ul {
  margin: 0;
  padding-left: 16px;
  font-size: 12.5px;
  line-height: 1.85;
  color: var(--ink-2, #4d5e73);
}

.enter {
  width: 100%;
  height: 38px;
  margin-top: 16px;
  border: 0;
  border-radius: 9px;
  color: #fff;
  font-size: 13px;
  cursor: pointer;
}

.card.blue .enter { background: var(--adc-blue-700, #1a5488); }
.card.teal .enter { background: var(--adc-teal, #0e9f8a); }
.card.indigo .enter { background: #4a4f8f; }
.enter:disabled { background: #9fb0c6; cursor: not-allowed; }

.foot {
  text-align: center;
  margin: 22px 0 0;
  font-size: 11.5px;
  color: var(--ink-3, #8493a6);
}

@media (max-width: 900px) {
  .cards { grid-template-columns: 1fr; max-width: 420px; }
  .pick-wrap { padding: 0 20px 30px; }
}
</style>
