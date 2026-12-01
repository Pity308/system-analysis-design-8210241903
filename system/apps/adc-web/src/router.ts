import { createRouter, createWebHashHistory, type RouteRecordRaw } from 'vue-router'
import { session, restore, workspacesOf } from './stores/session'
import { auth } from './api/http'

/**
 * 路由即“工作台 → 业务域 → 窗体”的两级导航（报告 6.13 图 14）。
 * 用 hash 模式：员工端最终由 nginx 托管静态文件，hash 不需要服务端 history 回退配置，
 * 少一个上线时的坑。
 *
 * 守卫只做入口处的第一道闸：没票去登录页，票的角色进不了这个工作台就送回自己的首页。
 * 真正的权限判定在服务端，绕过这里改 hash 也调不通接口。
 */
const routes: RouteRecordRaw[] = [
  { path: '/login', component: () => import('./views/LoginView.vue'), meta: { public: true, title: '员工登录' } },

  // 官网首页（对患者公开）：右上角有员工登录与患者登录两个入口
  { path: '/portal', component: () => import('./views/PortalView.vue'), meta: { public: true, title: '安德鲁牙科连锁' } },

  // 官网自助预约（公开，不需要登录）
  { path: '/patient/book', component: () => import('./views/PatientBookingView.vue'), meta: { public: true, title: '在线预约' } },

  { path: '/', redirect: '/portal' },

  { path: '/role-select', component: () => import('./views/RoleSelectView.vue'), meta: { title: '选择身份' } },

  // 前台收银台
  { path: '/reception/patient', component: () => import('./views/PatientForm.vue'), meta: { ws: 'reception', title: '患者建档' } },
  { path: '/reception/appointment', component: () => import('./views/AppointmentForm.vue'), meta: { ws: 'reception', title: '预约登记' } },
  { path: '/reception/schedule', component: () => import('./views/ScheduleView.vue'), meta: { ws: 'reception', title: '时间表' } },
  { path: '/reception/dentist', component: () => import('./views/DentistRoster.vue'), meta: { ws: 'reception', title: '牙医名片' } },
  { path: '/reception/arrival', component: () => import('./views/ArrivalDesk.vue'), meta: { ws: 'reception', title: '到诊登记' } },
  { path: '/reception/visits', component: () => import('./views/VisitLedger.vue'), meta: { ws: 'reception', title: '就诊流水' } },
  { path: '/reception/statement', component: () => import('./views/StatementDesk.vue'), meta: { ws: 'reception', title: '结算与收款' } },

  // 牙医工作台
  { path: '/dentist/visit', component: () => import('./views/VisitDesk.vue'), meta: { ws: 'dentist', title: '到诊与治疗' } },
  { path: '/dentist/schedule', component: () => import('./views/MySchedule.vue'), meta: { ws: 'dentist', title: '我的预约' } },
  { path: '/dentist/records', component: () => import('./views/DentistRecords.vue'), meta: { ws: 'dentist', title: '患者就诊记录' } },

  // 总部工作台
  { path: '/hq/clinic', component: () => import('./views/ClinicAdmin.vue'), meta: { ws: 'hq', title: '诊所信息' } },
  { path: '/hq/qualification', component: () => import('./views/QualificationAdmin.vue'), meta: { ws: 'hq', title: '资质维护' } },
  { path: '/hq/dentist', component: () => import('./views/DentistRoster.vue'), meta: { ws: 'hq', title: '牙医名片' } },
  { path: '/hq/quarter', component: () => import('./views/QuarterReport.vue'), meta: { ws: 'hq', title: '季度业绩' } },
  { path: '/hq/operation', component: () => import('./views/OperationReport.vue'), meta: { ws: 'hq', title: '经营报表' } },
]

export const router = createRouter({
  history: createWebHashHistory(),
  routes,
})

/** 某角色进入系统的落地页。 */
export function homeOf(role?: string): string {
  const ws = workspacesOf(role)[0]
  switch (ws) {
    case 'dentist':
      return '/dentist/visit'
    case 'hq':
      return '/hq/quarter'
    case 'reception':
      return '/reception/patient'
    default:
      return '/login'
  }
}

router.beforeEach(async (to) => {
  if (to.meta.public) {
    // 只有「已登录还去登录页」才回自己的首页；官网与在线预约对已登录员工同样敞开，
    // 否则员工点一下「去看官网」就被弹回工作台，很突兀。
    if (to.path === '/login' && auth.token() && session.profile) {
      return homeOf(session.profile.roleCode)
    }
    return true
  }

  await restore()

  if (!auth.token() || !session.profile) {
    return { path: '/login', query: { next: to.fullPath } }
  }

  const ws = to.meta.ws as string | undefined
  if (ws && !workspacesOf(session.profile.roleCode).includes(ws as any)) {
    return homeOf(session.profile.roleCode)
  }

  session.workspace = (ws as any) || session.workspace
  return true
})
