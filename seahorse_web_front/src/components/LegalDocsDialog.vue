<script lang="ts">
export type SeahorseLegalTab = 'privacy' | 'terms' | 'member'
</script>

<script setup lang="ts">
import { computed, nextTick, ref, watch } from 'vue'

const props = withDefaults(
  defineProps<{
    modelValue: boolean
    initialTab?: SeahorseLegalTab
  }>(),
  {
    initialTab: 'privacy'
  }
)

const emit = defineEmits<{
  (e: 'update:modelValue', value: boolean): void
}>()

const visible = computed({
  get: () => props.modelValue,
  set: (val: boolean) => emit('update:modelValue', val)
})

const activeTab = ref<SeahorseLegalTab>(props.initialTab)
const scrollBodyRef = ref<HTMLElement | null>(null)

const scrollToTop = () => {
  nextTick(() => {
    if (scrollBodyRef.value) {
      scrollBodyRef.value.scrollTop = 0
    }
  })
}

watch(
  () => [props.modelValue, props.initialTab] as const,
  ([open, tab]) => {
    if (open) {
      activeTab.value = tab || 'privacy'
      scrollToTop()
    }
  }
)

watch(activeTab, () => {
  scrollToTop()
})
</script>

<template>
  <el-dialog
    v-model="visible"
    title="海马智慧门店 · 隐私政策与服务条款"
    width="min(760px, 92vw)"
    align-center
    append-to-body
    :close-on-click-modal="true"
    :close-on-press-escape="true"
    class="seahorse-legal-dialog"
  >
    <div class="legal-meta-bar">
      <span>更新与生效日期：2026 年 12 月 9 日</span>
      <span>·</span>
      <span>运营主体：fwpt.cn（海马智慧门店团队）</span>
      <span>·</span>
      <span>软件内置全文，随时查阅</span>
    </div>

    <el-tabs v-model="activeTab" class="legal-tabs">
      <el-tab-pane label="隐私政策" name="privacy" />
      <el-tab-pane label="SaaS 服务条款" name="terms" />
      <el-tab-pane label="会员服务章程" name="member" />
    </el-tabs>

    <div ref="scrollBodyRef" class="legal-scroll-body">
      <!-- Tab 1: 隐私政策 -->
      <article v-if="activeTab === 'privacy'" class="legal-article">
        <div class="legal-summary-box">
          <strong>核心隐私承诺：</strong>海马智慧门店（Seahorse Store OS）由 <strong>fwpt.cn</strong> 运营并提供技术支持。我们严格遵循最小必要原则与多租户隔离规范：门店经营与会员档案均经加密隔离存储，端侧摄像头扫码仅在本机实时解码零留存，绝不接入任何第三方商业广告或行为追踪 SDK。
        </div>

        <h3>一、我们收集与使用的信息范围（最小必要原则）</h3>
        <ul>
          <li>
            <strong>账号与 OneID 通行证信息：</strong>在您登录、注册商家租户或使用 FWPT OneID 统一通行证时，我们仅收集您主动提供的账号、手机号、邮箱、加密密码凭证及门店主体名称，用于身份认证、多门店切换与角色权限鉴权。
          </li>
          <li>
            <strong>门店收银、会员档案与经营数据：</strong>商家及授权员工在收银开单、会员开卡/储值/划卡、库存管理、预约排班与员工绩效核算中录入的订单、商品、会员手机号与消费记录，仅用于当前所属租户门店的日常数字化经营。
          </li>
          <li>
            <strong>端侧摄像头扫码与硬件外设（零留存）：</strong>当您在工作台或移动端主动开启摄像头识别会员码、商品条码、核销码或车牌时，视频帧与图像仅在设备本地内存中即时解码，绝不保存原始照片或上传摄像头画面至无关服务器；USB 扫码枪与小票打印机仅在本地响应您的收银指令。
          </li>
          <li>
            <strong>本地存储与桌面端配置：</strong>Web 端与桌面客户端使用浏览器本地存储（如 localStorage）保存登录态令牌、当前选定门店、收银界面偏好与桌面端自定义服务器连接地址，用于保持流畅操作体验，您可随时退出登录或清理本地缓存。
          </li>
        </ul>

        <h3>二、数据加密存储与多租户隔离机制</h3>
        <ul>
          <li>
            <strong>传输与存储加密：</strong>全链路采用 HTTPS 加密传输，用户登录密码采用不可逆加盐哈希存储，敏感业务与会员凭证实行权限最小化与字段级安全防护。
          </li>
          <li>
            <strong>严格多租户隔离：</strong>不同租户商家的门店档案、会员资料、营业报表、员工账号与规章制度均按租户与门店维度严格隔离，任何其他商家均无法跨租户访问、查询或导出您的数据。
          </li>
          <li>
            <strong>独立部署可控性：</strong>桌面端与私有化部署租户可自行连接专属后端节点，数据完整留存于您指定的服务器环境内。
          </li>
        </ul>

        <h3>三、第三方共享与 SDK 声明</h3>
        <p>
          海马智慧门店不集成任何第三方商业广告 SDK、用户画像 SDK 或跨站行为追踪脚本，绝不向任何无关第三方出售、出租或披露门店经营数据及顾客会员信息。仅当商家主动配置并触发短信通知或聚合支付渠道时，系统才会按最小必要原则将对应核验或结算指令传输至商家选定的合规服务通道。
        </p>

        <h3>四、您的权利、未成年人保护与 15 个工作日响应承诺</h3>
        <ul>
          <li>
            <strong>查阅、更正与导出：</strong>租户管理员及授权员工可在后台随时查阅、更正或导出门店商品、订单与会员明细；顾客会员可随时向开卡门店查询、修改个人资料或申请退卡注销。
          </li>
          <li>
            <strong>删除、撤回同意与账号注销：</strong>您可随时停止使用服务、在本地清理缓存或联系我们申请注销租户账号及依法删除关联个人信息；撤回同意不影响撤回前基于同意已依法完成的数据处理。
          </li>
          <li>
            <strong>未成年人保护：</strong>本系统主要面向具备完全民事行为能力的门店经营者、员工及成年消费者；未成年人应在监护人陪同与同意下使用会员服务。
          </li>
          <li>
            <strong>隐私合规联系与响应时效：</strong>如对本声明有任何疑问、投诉、查阅或注销诉求，请联系运营方 <strong>fwpt.cn</strong>（网站备案号：<strong>陕ICP备2026025219号-1</strong>，官方邮箱：<strong>admin@fwpt.cn</strong>）。我们将在收到您的有效请求后 <strong>15 个工作日</strong>内完成核查与回复。
          </li>
        </ul>
      </article>

      <!-- Tab 2: SaaS 服务条款 -->
      <article v-else-if="activeTab === 'terms'" class="legal-article">
        <div class="legal-summary-box">
          <strong>SaaS 服务核心条款：</strong>欢迎使用由 <strong>fwpt.cn</strong> 提供的海马智慧门店管理系统（Seahorse Store OS）。您注册租户、使用 OneID 登录或实际启用工作台功能，即表示您已阅读并同意遵守本服务条款。
        </div>

        <h3>一、OneID 统一通行证与租户试用说明</h3>
        <ul>
          <li>
            <strong>统一身份与快速开通：</strong>商家可通过 FWPT OneID 统一通行证快速登录并开通海马智慧门店 SaaS 工作台，支持单店与多门店连锁、员工角色权限分级与桌面端/Web 端协同使用。
          </li>
          <li>
            <strong>免费试用与透明计费：</strong>新注册租户可依据页面公示方案享受免费试用期（如体验版或旗舰版试用活动），用于充分评估收银、会员、预约、库存与报表能力。试用到期前系统将提前提醒，<strong>绝不进行任何未经授权的强制捆绑或静默自动扣费</strong>；到期后您仍可按约定导出历史经营数据。
          </li>
        </ul>

        <h3>二、商家数据所有权与保密义务</h3>
        <p>
          您在海马智慧门店中依法录入和产生的所有经营数据（包括但不限于门店资料、商品项目、收银账单、库存台账、会员档案与电子签章规章记录）<strong>均完整归属于您对应的租户商家所有</strong>。fwpt.cn 仅作为云端与软件技术服务商提供稳定运行、安全备份与多租户隔离保障，绝不擅自查看、篡改、出售或将您的商业数据用于与本服务无关的用途。
        </p>

        <h3>三、合法合规经营与账号安全规范</h3>
        <ul>
          <li>租户应确保自身具备合法经营资质，依法依规开展商品销售、预付卡储值与消费者服务，并严格遵守《消费者权益保护法》《个人信息保护法》等相关法律法规。</li>
          <li>租户管理员应妥善保管账号密码及员工权限配置，及时禁用离职员工账号；因账号泄露、弱口令或内部越权操作引起的风险由租户自行承担管理责任。</li>
          <li>严禁利用本系统从事洗钱、欺诈、非法集资、恶意攻击服务器、逆向破解或侵害第三方合法权益的任何行为。</li>
        </ul>

        <h3>四、系统高可用保障与免责说明</h3>
        <p>
          我们将持续提供安全更新、数据容灾备份与高可用运维保障，并在计划性维护前尽量提前公告。对于因不可抗力、基础通信运营商故障、第三方支付/硬件设备故障或租户自身误操作导致的临时服务中断或损失，我们将在合理范围内第一时间提供技术排查与恢复协助，在法律允许范围内不承担超出您当期实际支付 SaaS 服务费总额之外的间接赔偿责任。
        </p>

        <h3>五、条款修订与联系方式</h3>
        <p>
          本条款如发生实质性修订，我们将通过系统通知或公示渠道提前告知。运营主体：<strong>fwpt.cn（海马智慧门店团队）</strong> · 网站备案号：<strong>陕ICP备2026025219号-1</strong> · 官方客服、合规与商业合作邮箱：<strong>admin@fwpt.cn</strong>。
        </p>
      </article>

      <!-- Tab 3: 会员服务章程与隐私保障协议 -->
      <article v-else class="legal-article">
        <div class="legal-summary-box">
          <strong>会员权益与隐私保障摘要：</strong>感谢您开通门店会员服务。本协议明确说明会员开卡与储值消费的透明规则、权益履约归属以及您的个人隐私保护承诺，请您在勾选同意前仔细阅读。
        </div>

        <h3>一、开卡与储值消费透明规则</h3>
        <ul>
          <li>
            <strong>自愿开卡、规则明示：</strong>您可在充分了解门店展示的会员等级、首充方案、充赠比例、计次卡项目及适用范围后自愿选择开卡或办理储值，无任何隐性强制消费。
          </li>
          <li>
            <strong>账目透明可查：</strong>您的每一次充值本金、赠送金、计次核销、折扣明细与剩余余额均在系统中清晰留痕，您可在消费时向门店核对每笔流水与电子小票。
          </li>
        </ul>

        <h3>二、消费与储值权益归属对应开卡门店</h3>
        <p>
          您的会员身份、储值本金、赠送权益、次卡余量、优惠券及具体线下商品/服务履约，<strong>均直接归属并由您实际开卡及收款的对应门店（或其明确公示支持跨店通用的所属连锁品牌）独立提供和承担责任</strong>。海马智慧门店及 fwpt.cn 仅作为门店数字化收银与会员管理系统提供软件技术支持，不直接截留或支配您的门店消费款项。
        </p>

        <h3>三、会员隐私数据严格加密隔离</h3>
        <ul>
          <li>
            <strong>仅限开卡门店服务使用：</strong>您提交的手机号、称呼、生日（选填）、消费记录与服务偏好备注，仅用于您开卡门店为您办理身份识别、核销记账、预约提醒与售后跟进。
          </li>
          <li>
            <strong>加密隔离、绝不泄露：</strong>您的个人资料与消费记录在系统内采用加密与多租户隔离机制妥善保护，其他无关门店无权查阅，平台与门店均不得将您的手机号或消费数据向无关第三方出售、出租或非法泄露。
          </li>
        </ul>

        <h3>四、查询、退卡注销与门店客服申诉途径</h3>
        <ul>
          <li>
            <strong>查询、更正与退卡注销：</strong>您有权随时向开卡门店查询、更正您的会员档案与余额流水，或依据国家预付卡管理规定及门店公示的合理规则申请退卡结算与注销会员资料。
          </li>
          <li>
            <strong>客服与申诉途径：</strong>如在消费、余额核对或会员隐私方面遇到疑问，请优先联系开卡门店前台或店长现场核实处理；若需平台协助核查系统记录或反馈隐私合规问题，可邮件联系运营方 <strong>fwpt.cn</strong>（邮箱：<strong>admin@fwpt.cn</strong>，备案号：<strong>陕ICP备2026025219号-1</strong>），我们将在 <strong>15 个工作日</strong>内受理并协助跟进。
          </li>
        </ul>
      </article>
    </div>

    <template #footer>
      <div class="legal-dialog-footer">
        <span class="legal-foot-note">
          fwpt.cn · 海马智慧门店 · 陕ICP备2026025219号-1 · admin@fwpt.cn
        </span>
        <el-button type="primary" @click="visible = false">我已阅读并了解</el-button>
      </div>
    </template>
  </el-dialog>
</template>

<style scoped>
.legal-meta-bar {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  font-size: 12px;
  color: #64748b;
  margin-bottom: 10px;
}

.legal-tabs {
  margin-bottom: 6px;
}

.legal-tabs :deep(.el-tabs__header) {
  margin-bottom: 8px;
}

.legal-scroll-body {
  max-height: min(56vh, 480px);
  overflow-y: auto;
  padding: 6px 10px 10px 4px;
  border-top: 1px solid #e2e8f0;
  border-bottom: 1px solid #e2e8f0;
  user-select: text;
}

.legal-summary-box {
  background: #f0f9ff;
  border: 1px solid #bae6fd;
  border-radius: 10px;
  padding: 12px 14px;
  margin: 8px 0 14px;
  font-size: 13px;
  line-height: 1.75;
  color: #0c4a6e;
}

.legal-article h3 {
  font-size: 14.5px;
  font-weight: 700;
  color: #0f172a;
  margin: 16px 0 6px;
}

.legal-article p,
.legal-article li {
  font-size: 13.5px;
  line-height: 1.78;
  color: #334155;
}

.legal-article p {
  margin: 6px 0;
}

.legal-article ul {
  margin: 6px 0 10px;
  padding-left: 20px;
}

.legal-article li {
  margin: 5px 0;
}

.legal-dialog-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 10px;
}

.legal-foot-note {
  font-size: 12px;
  color: #64748b;
  user-select: text;
}
</style>
