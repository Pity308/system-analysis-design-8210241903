<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { api, type DentistCard, type TreatmentItem } from '../api'

/**
 * 官网首页（对患者）。
 *
 * 三条通道在这里汇合：员工走右上角「员工登录」进工作台；患者走「患者登录」
 * 看三种预约方式（网站 / 小程序 / 电话）；不登录也能看完所有公开信息。
 * 页面本身不持有任何患者数据，医生与价目都来自 /api/public/* 与价目表接口。
 */
const router = useRouter()

const slides = [
  { img: '/portal/kid.jpg', title: '让孩子第一次看牙，就不害怕', sub: '儿童齿科 · 耐心沟通，先玩再看' },
  { img: '/portal/treatment.jpg', title: '每一次操作，都在放大视野下完成', sub: '显微治疗 · 精准、微创、可复现' },
  { img: '/portal/reception.jpg', title: '进门先坐下，剩下的交给我们', sub: '三店同标 · 不排队、不催单' },
  { img: '/portal/digital.jpg', title: '先看到效果，再决定怎么做', sub: '数字化口扫 · 方案可视化' },
]

const idx = ref(0)
let timer: number | undefined

function go(i: number) {
  idx.value = (i + slides.length) % slides.length
  restart()
}
function restart() {
  if (timer) window.clearTimeout(timer)
  timer = window.setTimeout(() => go(idx.value + 1), 5000)
}

const patientModal = ref(false)
const faqOpen = ref<number | null>(0)

const doctors = ref<DentistCard[]>([])
const items = ref<TreatmentItem[]>([])
const clinics = ref<any[]>([])

const faqs = [
  { q: '第一次去需要准备什么？', a: '带身份证件即可。首次就诊会先做口腔检查与必要影像，医生会先讲清楚问题与方案，再决定今天做不做。' },
  { q: '网上预约需要注册吗？', a: '不需要。填姓名、性别和手机号就能约；手机号用来建档案和到店核对，预约成功会生成预约单号。' },
  { q: '可以指定医生吗？', a: '可以。网站和小程序都能看到每位医生的擅长与可约时段，按时段选择就是指定这位医生接诊。' },
  { q: '临时有事怎么取消？', a: '小程序里距开始 24 小时以上可自助取消；不足 24 小时请致电前台，由前台帮你改约，避免占用别人的号。' },
  { q: '费用怎么收？会不会有隐形消费？', a: '所有项目在官网和小程序公开标价，治疗前医生会给出方案与预估费用；最终以到店结算单为准，多退少补，不做未经同意的加项。' },
  { q: '医保、商保能用吗？', a: '支持广州市医保刷卡（种植、正畸等自费项目除外），商保直付需提前告知，前台会协助准备材料。' },
]

const processSteps = [
  { n: '01', t: '选项目与时段', d: '在网站或小程序选择治疗项目、日期与医生，系统只显示资质匹配、排班覆盖的时段。' },
  { n: '02', t: '留下联系方式', d: '填写姓名、性别与手机号，生成预约单号；有档案的患者直接复用，不重复建档。' },
  { n: '03', t: '到店就诊', d: '提前 10 分钟到店核对身份，医生面诊并确认方案，需要处理的当天就能安排。' },
  { n: '04', t: '结算与复诊', d: '治疗结束在前台结算，费用明细可在小程序「账单」随时查看，按医嘱复诊。' },
]

const stats = computed(() => [
  { v: '12.6万', u: '累计接诊人次' },
  { v: '98.6%', u: '患者满意度' },
  { v: '99.2%', u: '种植五年存留率' },
  { v: String(openClinics.value.length || 1), u: '直营门诊' },
])

const today = new Date()
const year = today.getFullYear()

onMounted(async () => {
  restart()
  try {
    doctors.value = await api.publicDentists()
  } catch { /* 官网不因一块数据失败而白屏 */ }
  try {
    const all = await api.treatmentItems()
    items.value = all.filter((i) => i.active).slice(0, 8)
  } catch { /* 同上 */ }
  try {
    clinics.value = await api.clinics()
  } catch { /* 同上 */ }
})

onBeforeUnmount(() => { if (timer) window.clearTimeout(timer) })

function scrollTo(id: string) {
  document.getElementById(id)?.scrollIntoView({ behavior: 'smooth', block: 'start' })
}

function money(v: number) {
  return '¥' + Number(v).toFixed(0)
}

const openClinics = computed(() => clinics.value.filter((c) => c.status === '营业'))
/** 门店分布按城市去重，别再写死“天河、越秀、番禺”——种子数据实际有 12 家。 */
const cityText = computed(() => Array.from(new Set(openClinics.value.map((c) => c.city))).join('、'))
</script>

<template>
  <div class="site">
    <!-- 顶栏 -->
    <header class="hdr">
      <div class="hdr-in">
        <div class="logo" @click="scrollTo('top')">
          <span class="mark">A</span>
          <span class="logo-txt">
            <b>安德鲁牙科连锁</b>
            <i>ADC DENTAL</i>
          </span>
        </div>
        <nav class="nav">
          <a @click="scrollTo('about')">诊所简介</a>
          <a @click="scrollTo('doctors')">医生团队</a>
          <a @click="scrollTo('price')">价格公示</a>
          <a @click="scrollTo('process')">预约流程</a>
          <a @click="scrollTo('faq')">常见问题</a>
        </nav>
        <div class="actions">
          <button class="btn ghost" @click="router.push('/login')">员工登录</button>
          <button class="btn solid" @click="patientModal = true">患者登录</button>
        </div>
      </div>
    </header>

    <!-- 轮播 -->
    <section id="top" class="hero">
      <div class="track" :style="{ transform: `translateX(-${idx * 100}%)` }">
        <div v-for="s in slides" :key="s.img" class="slide">
          <img :src="s.img" :alt="s.title" />
          <div class="veil"></div>
          <div class="slide-txt">
            <h1>{{ s.title }}</h1>
            <p>{{ s.sub }}</p>
            <button class="btn solid lg" @click="patientModal = true">在线预约</button>
          </div>
        </div>
      </div>
      <button class="arrow left" @click="go(idx - 1)">‹</button>
      <button class="arrow right" @click="go(idx + 1)">›</button>
      <div class="dots">
        <span v-for="(s, i) in slides" :key="s.img" :class="{ on: i === idx }" @click="go(i)"></span>
      </div>
    </section>

    <!-- 简介 + 成就 -->
    <section id="about" class="sec">
      <div class="sec-in two">
        <div>
          <h2>一家把「不做」也讲清楚的牙科</h2>
          <p class="lead">
            安德鲁牙科连锁 2014 年在广州开出第一家门诊，目前设有
            {{ openClinics.length || 1 }} 家直营门诊<template v-if="openClinics.length === 1">（{{ cityText || '广州' }}·天河店）</template>。
            我们做种植、修复、牙体牙髓与儿童齿科，不接美容院的“快速美白”，也不做没必要的拔牙。
          </p>
          <p class="lead">
            每位患者初诊都会先做完整检查，医生把问题、几种方案和各自的花费讲明白，
            再由你决定做什么、什么时候做。所有项目与价格在这里和门店同步公开。
          </p>
          <div class="badges">
            <span>✓ 价格公示</span>
            <span>✓ 一人一诊室</span>
            <span>✓ 器械独立灭菌</span>
          </div>

        </div>
        <div class="stats">
          <div v-for="s in stats" :key="s.u" class="stat">
            <b>{{ s.v }}</b>
            <span>{{ s.u }}</span>
          </div>
        </div>
      </div>
    </section>

    <!-- 医生 -->
    <section id="doctors" class="sec alt">
      <div class="sec-in">
        <h2>医生团队</h2>
        <p class="lead narrow">点开每位医生可以看到完整履历与擅长方向；预约时按时段选择，就是指定这位医生接诊。</p>
        <div class="docs">
          <article v-for="d in doctors" :key="d.employeeId" class="doc">
            <img :src="d.avatarPath" :alt="d.fullName" />
            <div class="doc-body">
              <h3>{{ d.fullName }}<em>{{ d.title }}</em></h3>
              <p class="doc-edu">{{ d.education }} · {{ d.school }}</p>
              <p class="doc-meta">执业 {{ d.practiceYears }} 年 · 累计接诊 {{ d.totalAppointments }} 例</p>
              <p class="doc-tags">{{ d.specialtyTags }}</p>
              <p class="doc-intro">{{ d.intro }}</p>
            </div>
          </article>
          <p v-if="!doctors.length" class="empty">医生资料加载中…</p>
        </div>
      </div>
    </section>

    <!-- 价格 -->
    <section id="price" class="sec">
      <div class="sec-in">
        <h2>价格公示</h2>
        <p class="lead narrow">下面是常做项目的标准单价，实际以医生面诊后的方案与到店结算单为准，不加未经同意的项目。</p>
        <div class="prices">
          <div v-for="i in items" :key="i.itemId" class="price">
            <div class="price-top">
              <span class="p-name">{{ i.itemName }}</span>
              <span class="p-val">{{ money(i.unitPrice) }}</span>
            </div>
            <p class="p-desc">{{ (i as any).description }}</p>
          </div>
        </div>
      </div>
    </section>

    <!-- 流程 -->
    <section id="process" class="sec alt">
      <div class="sec-in">
        <h2>预约流程</h2>
        <div class="steps">
          <div v-for="s in processSteps" :key="s.n" class="step">
            <span class="s-n">{{ s.n }}</span>
            <h3>{{ s.t }}</h3>
            <p>{{ s.d }}</p>
          </div>
        </div>
        <div class="cta">
          <button class="btn solid lg" @click="patientModal = true">立即预约</button>
          <span>不会用手机？直接打 <b>020-8888 6688</b>，前台帮你约。</span>
        </div>
      </div>
    </section>

    <!-- 常见问题 -->
    <section id="faq" class="sec">
      <div class="sec-in narrow-in">
        <h2>常见问题</h2>
        <div class="faq">
          <div v-for="(f, i) in faqs" :key="f.q" class="q" :class="{ open: faqOpen === i }">
            <div class="q-head" @click="faqOpen = faqOpen === i ? null : i">
              <span>{{ f.q }}</span><i>{{ faqOpen === i ? '−' : '+' }}</i>
            </div>
            <p v-show="faqOpen === i" class="q-body">{{ f.a }}</p>
          </div>
        </div>
      </div>
    </section>

    <!-- 页脚 -->
    <footer class="ftr">
      <div class="ftr-in">
        <div>
          <b>安德鲁牙科连锁 · ADC DENTAL</b>
          <p>广州天河店 · 天河区体育东路 88 号 · 020-8888 6688</p>
        </div>
        <div class="ftr-right">
          <p>预约电话 <b>020-8888 6688</b></p>
          <p>营业时间 09:00–21:00（节假日不休）</p>
          <p class="cp">© {{ year }} ADC Dental. 课程演示项目，非真实医疗机构。</p>
        </div>
      </div>
    </footer>

    <!-- 患者登录弹窗 -->
    <div v-if="patientModal" class="mask" @click.self="patientModal = false">
      <div class="modal">
        <button class="close" @click="patientModal = false">×</button>
        <h3>患者通道</h3>
        <p class="m-lead">三种方式都能约，选你顺手的那个。</p>
        <div class="ways">
          <div class="way" @click="router.push('/patient/book')">
            <div class="w-ico">🖥️</div>
            <h4>网站预约</h4>
            <p>不用注册，填姓名和手机号就能选时段，立即出预约单号。</p>
            <span class="w-go">去预约 →</span>
          </div>
          <div class="way">
            <div class="w-ico">📱</div>
            <h4>小程序预约</h4>
            <p>微信扫码进入小程序，可查看历史预约与账单，24 小时前可自助取消。</p>
            <img class="qr" src="/portal/miniapp-qr.png" alt="小程序码" />
          </div>
          <div class="way">
            <div class="w-ico">☎️</div>
            <h4>电话预约</h4>
            <p>不会用手机也没关系，打这个号码由前台代约，报姓名和手机号即可。</p>
            <a class="tel" href="tel:02088886688">020-8888 6688</a>
          </div>
        </div>
        <p class="m-tip">电话预约时间 09:00–21:00；已预约的患者如需改期，请提前一天联系前台。</p>
      </div>
    </div>
  </div>
</template>

<style scoped>
.site { min-height: 100vh; background: #fff; color: #1a2738; }
.hdr {
  position: sticky; top: 0; z-index: 30;
  background: rgba(255,255,255,.94);
  backdrop-filter: blur(10px);
  border-bottom: 1px solid #e8eef6;
}
.hdr-in {
  max-width: 1180px; margin: 0 auto; height: 68px;
  display: flex; align-items: center; gap: 28px; padding: 0 24px;
}
.logo { display: flex; align-items: center; gap: 10px; cursor: pointer; }
.mark {
  width: 34px; height: 34px; border-radius: 9px;
  background: linear-gradient(140deg, #2f7cc4, #0e9f8a);
  color: #fff; font-weight: 700; font-size: 18px;
  display: grid; place-items: center;
}
.logo-txt b { display: block; font-size: 15px; letter-spacing: .5px; }
.logo-txt i { display: block; font-size: 9.5px; color: #8493a6; letter-spacing: 2px; font-style: normal; }
.nav { display: flex; gap: 22px; margin-left: 12px; }
.nav a { font-size: 13.5px; color: #4d5e73; cursor: pointer; }
.nav a:hover { color: #2f7cc4; }
.actions { margin-left: auto; display: flex; gap: 10px; }
.btn {
  border-radius: 8px; font-size: 13.5px; padding: 9px 16px; cursor: pointer;
  border: 1px solid transparent; transition: .18s;
}
.btn.ghost { background: #fff; border-color: #cfdcea; color: #1a5488; }
.btn.ghost:hover { border-color: #2f7cc4; color: #2f7cc4; }
.btn.solid { background: linear-gradient(120deg, #2f7cc4, #0e9f8a); color: #fff; }
.btn.solid:hover { filter: brightness(1.06); }
.btn.lg { padding: 12px 26px; font-size: 14.5px; border-radius: 10px; }

.hero { position: relative; overflow: hidden; height: 520px; background: #123a63; }
.track { display: flex; height: 100%; transition: transform .7s cubic-bezier(.4,0,.2,1); }
.slide { position: relative; flex: 0 0 100%; height: 100%; }
.slide img { width: 100%; height: 100%; object-fit: cover; display: block; }
.veil {
  position: absolute; inset: 0;
  background: linear-gradient(90deg, rgba(9,32,56,.62) 0%, rgba(9,32,56,.28) 46%, rgba(9,32,56,.05) 72%);
}
.slide-txt { position: absolute; left: 8%; top: 50%; transform: translateY(-50%); color: #fff; max-width: 520px; }
.slide-txt h1 { font-size: 38px; line-height: 1.3; margin: 0 0 12px; letter-spacing: .5px; }
.slide-txt p { font-size: 15px; opacity: .88; margin: 0 0 24px; }
.arrow {
  position: absolute; top: 50%; transform: translateY(-50%);
  width: 42px; height: 42px; border-radius: 50%;
  border: 0; cursor: pointer; font-size: 24px; line-height: 1;
  background: rgba(255,255,255,.7); color: #123a63;
}
.arrow:hover { background: #fff; }
.arrow.left { left: 22px; } .arrow.right { right: 22px; }
.dots { position: absolute; left: 50%; bottom: 20px; transform: translateX(-50%); display: flex; gap: 8px; }
.dots span {
  width: 26px; height: 4px; border-radius: 2px; background: rgba(255,255,255,.45); cursor: pointer;
}
.dots span.on { background: #fff; }

.sec { padding: 76px 0; }
.sec.alt { background: #f6f9fd; }
.sec-in { max-width: 1120px; margin: 0 auto; padding: 0 24px; }
.sec-in.two { display: grid; grid-template-columns: 1.05fr .95fr; gap: 56px; align-items: center; }
.narrow-in { max-width: 860px; }
.sec h2 { font-size: 28px; margin: 0 0 18px; color: #0b2340; }
.lead { font-size: 15px; line-height: 1.9; color: #4d5e73; margin: 0 0 14px; }
.lead.narrow { max-width: 720px; }
.badges { display: flex; gap: 18px; margin-top: 20px; font-size: 13px; color: #0e9f8a; }
.scope { margin: 14px 0 0; font-size: 12.5px; color: #98a5b5; }

.stats { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
.stat {
  background: #fff; border: 1px solid #e8eef6; border-radius: 14px;
  padding: 24px 20px; text-align: center;
  box-shadow: 0 6px 18px rgba(11,35,64,.05);
}
.stat b { display: block; font-size: 30px; color: #123a63; letter-spacing: .5px; }
.stat span { display: block; margin-top: 6px; font-size: 12.5px; color: #8493a6; }

.docs { display: grid; grid-template-columns: repeat(3, 1fr); gap: 22px; margin-top: 30px; }
.doc {
  background: #fff; border: 1px solid #e8eef6; border-radius: 16px;
  padding: 22px; box-shadow: 0 6px 18px rgba(11,35,64,.05);
}
.doc img { width: 76px; height: 76px; border-radius: 50%; object-fit: cover; display: block; }
.doc-body h3 { margin: 14px 0 0; font-size: 18px; color: #0b2340; }
.doc-body h3 em {
  font-style: normal; font-size: 11.5px; color: #1a5488;
  background: #e8f2fc; border-radius: 10px; padding: 2px 8px; margin-left: 8px; vertical-align: 2px;
}
.doc-edu { font-size: 12px; color: #8493a6; margin: 8px 0 0; }
.doc-meta { font-size: 12px; color: #8493a6; margin: 4px 0 0; }
.doc-tags { font-size: 12px; color: #0e9f8a; margin: 8px 0 0; line-height: 1.6; }
.doc-intro { font-size: 12.5px; color: #5b6b7f; line-height: 1.75; margin: 10px 0 0; }
.empty { color: #98a5b5; font-size: 13px; }

.prices { display: grid; grid-template-columns: repeat(2, 1fr); gap: 16px; margin-top: 26px; }
.price { border: 1px solid #e8eef6; border-radius: 14px; padding: 20px 22px; background: #fff; }
.price-top { display: flex; justify-content: space-between; align-items: baseline; gap: 14px; }
.p-name { font-size: 15.5px; font-weight: 600; color: #0b2340; }
.p-val { font-size: 18px; color: #c47b16; font-variant-numeric: tabular-nums; }
.p-desc { margin: 10px 0 0; font-size: 12.5px; line-height: 1.75; color: #7a8899; }

.steps { display: grid; grid-template-columns: repeat(4, 1fr); gap: 20px; margin-top: 28px; }
.step { background: #fff; border-radius: 14px; padding: 24px 20px; border: 1px solid #e8eef6; }
.s-n { font-size: 12px; font-weight: 700; color: #2f7cc4; letter-spacing: 2px; }
.step h3 { margin: 10px 0 8px; font-size: 15.5px; color: #0b2340; }
.step p { margin: 0; font-size: 12.5px; line-height: 1.8; color: #7a8899; }
.cta { margin-top: 34px; display: flex; align-items: center; gap: 18px; }
.cta span { font-size: 13.5px; color: #4d5e73; }
.cta b { color: #c47b16; }

.faq { margin-top: 24px; border-top: 1px solid #e8eef6; }
.q { border-bottom: 1px solid #e8eef6; }
.q-head {
  display: flex; justify-content: space-between; align-items: center;
  padding: 18px 4px; cursor: pointer; font-size: 14.5px; color: #1a2738;
}
.q-head i { font-style: normal; font-size: 18px; color: #98a5b5; }
.q.open .q-head { color: #123a63; font-weight: 600; }
.q-body { margin: 0; padding: 0 4px 20px; font-size: 13.5px; line-height: 1.9; color: #5b6b7f; }

.ftr { background: #0b2340; color: #c8d6e6; padding: 40px 0; }
.ftr-in {
  max-width: 1120px; margin: 0 auto; padding: 0 24px;
  display: flex; justify-content: space-between; gap: 30px; flex-wrap: wrap;
  font-size: 12.5px; line-height: 1.9;
}
.ftr b { color: #fff; }
.ftr-right { text-align: right; }
.cp { color: #7d90a8; margin-top: 10px; }

.mask {
  position: fixed; inset: 0; z-index: 60; background: rgba(8,26,48,.5);
  display: grid; place-items: center; padding: 24px;
}
.modal {
  position: relative; width: 880px; max-width: 100%; max-height: 90vh; overflow: auto;
  background: #fff; border-radius: 18px; padding: 34px 36px 30px;
}
.close {
  position: absolute; right: 18px; top: 14px; border: 0; background: transparent;
  font-size: 26px; color: #98a5b5; cursor: pointer;
}
.modal h3 { margin: 0; font-size: 24px; color: #0b2340; }
.m-lead { margin: 8px 0 24px; font-size: 13.5px; color: #7a8899; }
.ways { display: grid; grid-template-columns: repeat(3, 1fr); gap: 18px; }
.way {
  border: 1px solid #e8eef6; border-radius: 14px; padding: 22px 20px;
  background: #fbfdff; transition: .18s; cursor: pointer;
}
.way:hover { border-color: #2f7cc4; box-shadow: 0 10px 26px rgba(11,35,64,.08); }
.w-ico { font-size: 26px; }
.way h4 { margin: 10px 0 8px; font-size: 16px; color: #0b2340; }
.way p { margin: 0; font-size: 12.5px; line-height: 1.8; color: #7a8899; }
.w-go { display: inline-block; margin-top: 14px; font-size: 13px; color: #2f7cc4; }
.qr { display: block; width: 132px; height: 132px; margin: 12px auto 0; }
.tel {
  display: inline-block; margin-top: 14px; font-size: 17px; font-weight: 700;
  color: #c47b16; text-decoration: none; letter-spacing: .5px;
}
.m-tip { margin: 24px 0 0; font-size: 12px; color: #98a5b5; }

@media (max-width: 980px) {
  .nav { display: none; }
  .sec-in.two, .docs, .prices, .steps, .ways { grid-template-columns: 1fr; }
  .hero { height: 400px; }
  .slide-txt h1 { font-size: 26px; }
  .ftr-right { text-align: left; }
}
</style>
