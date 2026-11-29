<script setup lang="ts">
/**
 * FDI 牙位标记法示意图：上下颌各 16 颗恒牙，2×16 的方格阵列。
 *
 * 纯装饰，不带交互，也不参与任何业务判断——系统里真正的牙位记录是就诊时
 * 按 FDI 编号逐颗勾选的（见治疗记录）。放这里是为了让界面一眼有牙科气息。
 */
const upper = ['18', '17', '16', '15', '14', '13', '12', '11', '21', '22', '23', '24', '25', '26', '27', '28']
const lower = ['48', '47', '46', '45', '44', '43', '42', '41', '31', '32', '33', '34', '35', '36', '37', '38']

/** light 用在白底侧栏；dark 用在登录页深色品牌区 */
withDefaults(defineProps<{ tone?: 'light' | 'dark' }>(), { tone: 'light' })
</script>

<template>
  <div class="tooth-chart" :class="'tone-' + tone" aria-hidden="true">
    <div class="tooth-row">
      <i v-for="n in upper" :key="n" :title="'上颌 ' + n" />
    </div>
    <div class="tooth-row">
      <i v-for="n in lower" :key="n" :title="'下颌 ' + n" />
    </div>
  </div>
</template>

<style scoped>
.tooth-chart {
  display: grid;
  gap: 5px;
  /* 宽卡片里也不会把 16 颗牙拉成胶囊，超过这个宽度就停住 */
  width: 100%;
  max-width: 400px;
}

.tooth-row {
  display: grid;
  /* 必须 minmax(0,1fr)：裸 1fr 的下限是 min-content，16 列会把整排撑出容器，
     在登录页那条 420px 的带子里会溢到边框外面去 */
  grid-template-columns: repeat(16, minmax(0, 1fr));
  gap: 3px;
}

/*
 * 每颗牙一个小格子：上圆下略窄，模拟牙冠与牙颈的轮廓，
 * 比纯方块更像一副牙列；前牙窄、磨牙宽，按牙位顺序排。
 */
.tooth-row i {
  display: block;
  min-width: 0;
  aspect-ratio: 1 / 1.28;
  border-radius: 44% 44% 26% 26% / 34% 34% 20% 20%;
  background: #eaf1f9;
  border: 1px solid #dde7f2;
  transition: background 0.18s ease, transform 0.18s ease;
}

.tooth-row i:nth-child(1),
.tooth-row i:nth-child(2),
.tooth-row i:nth-child(15),
.tooth-row i:nth-child(16) {
  aspect-ratio: 1 / 1.05;
  background: #e4f5f1;
  border-color: #d3ebe5;
}

.tooth-row i:nth-child(6),
.tooth-row i:nth-child(7),
.tooth-row i:nth-child(8),
.tooth-row i:nth-child(9),
.tooth-row i:nth-child(10),
.tooth-row i:nth-child(11) {
  aspect-ratio: 1 / 1.45;
}

.tooth-row i:hover {
  background: #cfe3f6;
  transform: translateY(-1px);
}

/* 深色底：方块改成半透明白，前牙/磨牙用一点青色区分 */
.tone-dark .tooth-row i {
  background: rgba(255, 255, 255, 0.13);
  border-color: rgba(255, 255, 255, 0.17);
}

.tone-dark .tooth-row i:nth-child(1),
.tone-dark .tooth-row i:nth-child(2),
.tone-dark .tooth-row i:nth-child(15),
.tone-dark .tooth-row i:nth-child(16) {
  background: rgba(122, 220, 199, 0.22);
  border-color: rgba(122, 220, 199, 0.3);
}

.tone-dark .tooth-row i:hover {
  background: rgba(255, 255, 255, 0.3);
}
</style>
