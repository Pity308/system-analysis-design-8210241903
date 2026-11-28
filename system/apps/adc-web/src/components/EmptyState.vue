<script setup lang="ts">
import ToothIcon from './ToothIcon.vue'

/**
 * 统一空态：一颗浅色牙齿线稿 + 一句为什么空 + 一句下一步做什么。
 *
 * 原来各页都是一行灰字（"当日没有就诊记录"），看起来像加载失败。
 * 换成这个之后，空是"还没到那一步"，不是"坏了"。
 */
withDefaults(
  defineProps<{
    title: string
    sub?: string
    icon?: number
  }>(),
  { icon: 44 },
)
</script>

<template>
  <div class="empty-state">
    <ToothIcon :size="icon" class="es-icon" />
    <div class="es-title">{{ title }}</div>
    <div v-if="sub" class="es-sub">{{ sub }}</div>
    <slot />
  </div>
</template>
