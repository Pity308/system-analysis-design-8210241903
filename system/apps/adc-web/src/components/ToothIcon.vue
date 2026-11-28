<script setup lang="ts">
/**
 * 磨牙轮廓图标。
 *
 * 路径来自小程序图标生成脚本（docs/make-miniapp-icons.py）的同一套贝塞尔控制点：
 * 牙冠圆润、两根分叉且根尖收圆、根间有拱形缺口。统一用 currentColor，
 * 所以顶栏白底、登录页深底都能直接复用，不需要出两套图。
 */
withDefaults(
  defineProps<{
    size?: number
    /** line 只描边（浅色底用）；solid 实心（深色底用） */
    tone?: 'line' | 'solid'
  }>(),
  { size: 24, tone: 'line' },
)

const PATH =
  'M20 44C20 24 26 15 34 15C44 15 44 22 50 22C56 22 56 15 66 15' +
  'C74 15 80 24 80 44C80 55 76 60 73 66C74 79 73 87 69 89.5' +
  'C66.5 91.5 63.5 90.5 62.5 86.5C61.5 80 60 73.5 56.5 70.5' +
  'C52.5 66.5 47.5 66.5 43.5 70.5C40 73.5 38.5 80 37.5 86.5' +
  'C36.5 90.5 33.5 91.5 31 89.5C27 87 26 79 27 66C24 60 20 55 20 44Z'
</script>

<template>
  <svg
    :width="size"
    :height="size"
    viewBox="0 0 100 100"
    fill="none"
    aria-hidden="true"
    focusable="false"
    style="display: block"
  >
    <path
      :d="PATH"
      :fill="tone === 'solid' ? 'currentColor' : 'none'"
      stroke="currentColor"
      :stroke-width="tone === 'solid' ? 0 : 6"
      stroke-linejoin="round"
      stroke-linecap="round"
    />
    <!-- 牙冠上的一道高光，实心时让牙齿不至于糊成一块 -->
    <path
      v-if="tone === 'solid'"
      d="M31 33C33 26 38 22 44 22"
      stroke="rgba(255,255,255,.55)"
      stroke-width="5"
      stroke-linecap="round"
      fill="none"
    />
  </svg>
</template>
