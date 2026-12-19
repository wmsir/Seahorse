import type { AppLocale } from './index'

export type SeahorseLegalTab = 'privacy' | 'terms' | 'member'
export type LegalDocLocale = 'zh-CN' | 'zh-TW' | 'en'

export interface LegalTextRun {
  text: string
  strong?: boolean
}

export interface LegalSection {
  heading: string
  paragraphs?: LegalTextRun[][]
  bullets?: LegalTextRun[][]
}

export interface LegalDocument {
  summary: LegalTextRun[]
  sections: LegalSection[]
}

const LEGAL_DOCS: Record<LegalDocLocale, Record<SeahorseLegalTab, LegalDocument>> = {
  'zh-CN': {
    privacy: {
      summary: [
        { text: '核心隐私承诺：', strong: true },
        { text: '海马智慧门店（Seahorse Store OS）由 ' },
        { text: 'fwpt.cn', strong: true },
        {
          text: ' 运营并提供技术支持。我们严格遵循最小必要原则与多租户隔离规范：门店经营与会员档案均经加密隔离存储，端侧摄像头扫码仅在本机实时解码零留存，绝不接入任何第三方商业广告或行为追踪 SDK。'
        }
      ],
      sections: [
        {
          heading: '一、我们收集与使用的信息范围（最小必要原则）',
          bullets: [
            [
              { text: '账号与 OneID 通行证信息：', strong: true },
              {
                text: '在您登录、注册商家租户或使用 FWPT OneID 统一通行证时，我们仅收集您主动提供的账号、手机号、邮箱、加密密码凭证及门店主体名称，用于身份认证、多门店切换与角色权限鉴权。'
              }
            ],
            [
              { text: '门店收银、会员档案与经营数据：', strong: true },
              {
                text: '商家及授权员工在收银开单、会员开卡/储值/划卡、库存管理、预约排班与员工绩效核算中录入的订单、商品、会员手机号与消费记录，仅用于当前所属租户门店的日常数字化经营。'
              }
            ],
            [
              { text: '端侧摄像头扫码与硬件外设（零留存）：', strong: true },
              {
                text: '当您在工作台或移动端主动开启摄像头识别会员码、商品条码、核销码或车牌时，视频帧与图像仅在设备本地内存中即时解码，绝不保存原始照片或上传摄像头画面至无关服务器；USB 扫码枪与小票打印机仅在本地响应您的收银指令。'
              }
            ],
            [
              { text: '本地存储与桌面端配置：', strong: true },
              {
                text: 'Web 端与桌面客户端使用本地存储保存登录态令牌、当前选定门店、收银界面偏好与桌面端自定义服务器连接地址，用于保持流畅操作体验，您可随时退出登录或清理本地缓存。'
              }
            ]
          ]
        },
        {
          heading: '二、数据加密存储与多租户隔离机制',
          bullets: [
            [
              { text: '传输与存储加密：', strong: true },
              {
                text: '全链路采用 HTTPS 加密传输，用户登录密码采用不可逆加盐哈希存储，敏感业务与会员凭证实行权限最小化与字段级安全防护。'
              }
            ],
            [
              { text: '严格多租户隔离：', strong: true },
              {
                text: '不同租户商家的门店档案、会员资料、营业报表、员工账号与规章制度均按租户与门店维度严格隔离，任何其他商家均无法跨租户访问、查询或导出您的数据。'
              }
            ],
            [
              { text: '独立部署可控性：', strong: true },
              {
                text: '桌面端与私有化部署租户可自行连接专属后端节点，数据完整留存于您指定的服务器环境内。'
              }
            ]
          ]
        },
        {
          heading: '三、第三方共享与 SDK 声明',
          paragraphs: [
            [
              {
                text: '海马智慧门店不集成任何第三方商业广告 SDK、用户画像 SDK 或跨站行为追踪脚本，绝不向任何无关第三方出售、出租或披露门店经营数据及顾客会员信息。仅当商家主动配置并触发短信通知或聚合支付渠道时，系统才会按最小必要原则将对应核验或结算指令传输至商家选定的合规服务通道。'
              }
            ]
          ]
        },
        {
          heading: '四、您的权利、未成年人保护与 15 个工作日响应承诺',
          bullets: [
            [
              { text: '查阅、更正与导出：', strong: true },
              {
                text: '租户管理员及授权员工可在后台随时查阅、更正或导出门店商品、订单与会员明细；顾客会员可随时向开卡门店查询、修改个人资料或申请退卡注销。'
              }
            ],
            [
              { text: '删除、撤回同意与账号注销：', strong: true },
              {
                text: '您可随时停止使用服务、在本地清理缓存或联系我们申请注销租户账号及依法删除关联个人信息；撤回同意不影响撤回前基于同意已依法完成的数据处理。'
              }
            ],
            [
              { text: '未成年人保护：', strong: true },
              {
                text: '本系统主要面向具备完全民事行为能力的门店经营者、员工及成年消费者；未成年人应在监护人陪同与同意下使用会员服务。'
              }
            ],
            [
              { text: '隐私合规联系与响应时效：', strong: true },
              { text: '如对本声明有任何疑问、投诉、查阅或注销诉求，请联系运营方 ' },
              { text: 'fwpt.cn', strong: true },
              { text: '（网站备案号：' },
              { text: '陕ICP备2026025219号-1', strong: true },
              { text: '，官方邮箱：' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '）。我们将在收到您的有效请求后 ' },
              { text: '15 个工作日', strong: true },
              { text: '内完成核查与回复。' }
            ]
          ]
        }
      ]
    },
    terms: {
      summary: [
        { text: 'SaaS 服务核心条款：', strong: true },
        { text: '欢迎使用由 ' },
        { text: 'fwpt.cn', strong: true },
        {
          text: ' 提供的海马智慧门店管理系统（Seahorse Store OS）。您注册租户、使用 OneID 登录或实际启用工作台功能，即表示您已阅读并同意遵守本服务条款。'
        }
      ],
      sections: [
        {
          heading: '一、OneID 统一通行证与租户试用说明',
          bullets: [
            [
              { text: '统一身份与快速开通：', strong: true },
              {
                text: '商家可通过 FWPT OneID 统一通行证快速登录并开通海马智慧门店 SaaS 工作台，支持单店与多门店连锁、员工角色权限分级与桌面端/Web 端协同使用。'
              }
            ],
            [
              { text: '免费试用与透明计费：', strong: true },
              {
                text: '新注册租户可依据页面公示方案享受免费试用期（如体验版或旗舰版试用活动），用于充分评估收银、会员、预约、库存与报表能力。试用到期前系统将提前提醒，'
              },
              { text: '绝不进行任何未经授权的强制捆绑或静默自动扣费', strong: true },
              { text: '；到期后您仍可按约定导出历史经营数据。' }
            ]
          ]
        },
        {
          heading: '二、商家数据所有权与保密义务',
          paragraphs: [
            [
              {
                text: '您在海马智慧门店中依法录入和产生的所有经营数据（包括但不限于门店资料、商品项目、收银账单、库存台账、会员档案与电子签章规章记录）'
              },
              { text: '均完整归属于您对应的租户商家所有', strong: true },
              {
                text: '。fwpt.cn 仅作为云端与软件技术服务商提供稳定运行、安全备份与多租户隔离保障，绝不擅自查看、篡改、出售或将您的商业数据用于与本服务无关的用途。'
              }
            ]
          ]
        },
        {
          heading: '三、合法合规经营与账号安全规范',
          bullets: [
            [
              {
                text: '租户应确保自身具备合法经营资质，依法依规开展商品销售、预付卡储值与消费者服务，并严格遵守《消费者权益保护法》《个人信息保护法》等相关法律法规。'
              }
            ],
            [
              {
                text: '租户管理员应妥善保管账号密码及员工权限配置，及时禁用离职员工账号；因账号泄露、弱口令或内部越权操作引起的风险由租户自行承担管理责任。'
              }
            ],
            [
              {
                text: '严禁利用本系统从事洗钱、欺诈、非法集资、恶意攻击服务器、逆向破解或侵害第三方合法权益的任何行为。'
              }
            ]
          ]
        },
        {
          heading: '四、系统高可用保障与免责说明',
          paragraphs: [
            [
              {
                text: '我们将持续提供安全更新、数据容灾备份与高可用运维保障，并在计划性维护前尽量提前公告。对于因不可抗力、基础通信运营商故障、第三方支付/硬件设备故障或租户自身误操作导致的临时服务中断或损失，我们将在合理范围内第一时间提供技术排查与恢复协助，在法律允许范围内不承担超出您当期实际支付 SaaS 服务费总额之外的间接赔偿责任。'
              }
            ]
          ]
        },
        {
          heading: '五、条款修订与联系方式',
          paragraphs: [
            [
              { text: '本条款如发生实质性修订，我们将通过系统通知或公示渠道提前告知。运营主体：' },
              { text: 'fwpt.cn（海马智慧门店团队）', strong: true },
              { text: ' · 网站备案号：' },
              { text: '陕ICP备2026025219号-1', strong: true },
              { text: ' · 官方客服、合规与商业合作邮箱：' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '。' }
            ]
          ]
        }
      ]
    },
    member: {
      summary: [
        { text: '会员权益与隐私保障摘要：', strong: true },
        {
          text: '感谢您开通门店会员服务。本协议明确说明会员开卡与储值消费的透明规则、权益履约归属以及您的个人隐私保护承诺，请您在勾选同意前仔细阅读。'
        }
      ],
      sections: [
        {
          heading: '一、开卡与储值消费透明规则',
          bullets: [
            [
              { text: '自愿开卡、规则明示：', strong: true },
              {
                text: '您可在充分了解门店展示的会员等级、首充方案、充赠比例、计次卡项目及适用范围后自愿选择开卡或办理储值，无任何隐性强制消费。'
              }
            ],
            [
              { text: '账目透明可查：', strong: true },
              {
                text: '您的每一次充值本金、赠送金、计次核销、折扣明细与剩余余额均在系统中清晰留痕，您可在消费时向门店核对每笔流水与电子小票。'
              }
            ]
          ]
        },
        {
          heading: '二、消费与储值权益归属对应开卡门店',
          paragraphs: [
            [
              { text: '您的会员身份、储值本金、赠送权益、次卡余量、优惠券及具体线下商品/服务履约，' },
              {
                text: '均直接归属并由您实际开卡及收款的对应门店（或其明确公示支持跨店通用的所属连锁品牌）独立提供和承担责任',
                strong: true
              },
              {
                text: '。海马智慧门店及 fwpt.cn 仅作为门店数字化收银与会员管理系统提供软件技术支持，不直接截留或支配您的门店消费款项。'
              }
            ]
          ]
        },
        {
          heading: '三、会员隐私数据严格加密隔离',
          bullets: [
            [
              { text: '仅限开卡门店服务使用：', strong: true },
              {
                text: '您提交的手机号、称呼、生日（选填）、消费记录与服务偏好备注，仅用于您开卡门店为您办理身份识别、核销记账、预约提醒与售后跟进。'
              }
            ],
            [
              { text: '加密隔离、绝不泄露：', strong: true },
              {
                text: '您的个人资料与消费记录在系统内采用加密与多租户隔离机制妥善保护，其他无关门店无权查阅，平台与门店均不得将您的手机号或消费数据向无关第三方出售、出租或非法泄露。'
              }
            ]
          ]
        },
        {
          heading: '四、查询、退卡注销与门店客服申诉途径',
          bullets: [
            [
              { text: '查询、更正与退卡注销：', strong: true },
              {
                text: '您有权随时向开卡门店查询、更正您的会员档案与余额流水，或依据国家预付卡管理规定及门店公示的合理规则申请退卡结算与注销会员资料。'
              }
            ],
            [
              { text: '客服与申诉途径：', strong: true },
              {
                text: '如在消费、余额核对或会员隐私方面遇到疑问，请优先联系开卡门店前台或店长现场核实处理；若需平台协助核查系统记录或反馈隐私合规问题，可邮件联系运营方 '
              },
              { text: 'fwpt.cn', strong: true },
              { text: '（邮箱：' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '，备案号：' },
              { text: '陕ICP备2026025219号-1', strong: true },
              { text: '），我们将在 ' },
              { text: '15 个工作日', strong: true },
              { text: '内受理并协助跟进。' }
            ]
          ]
        }
      ]
    }
  },
  'zh-TW': {
    privacy: {
      summary: [
        { text: '核心隱私承諾：', strong: true },
        { text: '海馬智慧門市（Seahorse Store OS）由 ' },
        { text: 'fwpt.cn', strong: true },
        {
          text: ' 營運並提供技術支援。我們嚴格遵循最小必要原則與多租戶隔離規範：門市營運與會員檔案均經加密隔離儲存，端側攝影機掃碼僅於本機即時解碼且零留存，絕不接入任何第三方商業廣告或行為追蹤 SDK。'
        }
      ],
      sections: [
        {
          heading: '一、我們收集與使用的資訊範圍（最小必要原則）',
          bullets: [
            [
              { text: '帳號與 OneID 通行證資訊：', strong: true },
              {
                text: '在您登入、註冊商家租戶或使用 FWPT OneID 統一通行證時，我們僅收集您主動提供的帳號、手機號、電子郵件、加密密碼憑證及門市主體名稱，用於身分驗證、多門市切換與角色權限控管。'
              }
            ],
            [
              { text: '門市收銀、會員檔案與營運資料：', strong: true },
              {
                text: '商家及授權員工於收銀開單、會員開卡／儲值／核銷、庫存管理、預約排班與員工績效核算中登錄的訂單、商品、會員手機號與消費紀錄，僅供當前所屬租戶門市的日常數位化營運使用。'
              }
            ],
            [
              { text: '端側攝影機掃碼與硬體外設（零留存）：', strong: true },
              {
                text: '當您在工作台或行動端主動開啟攝影機辨識會員碼、商品條碼、核銷碼或車牌時，視訊影格與影像僅在裝置本機記憶體中即時解碼，絕不保存原始照片或上傳攝影機畫面至無關伺服器；USB 掃碼槍與收據印表機僅於本機回應您的收銀指令。'
              }
            ],
            [
              { text: '本機儲存與桌面端設定：', strong: true },
              {
                text: 'Web 端與桌面用戶端使用本機儲存空間保存登入權杖、目前選取門市、收銀介面偏好與桌面端自訂伺服器連線位址，以維持流暢操作體驗；您可隨時登出或清除本機快取。'
              }
            ]
          ]
        },
        {
          heading: '二、資料加密儲存與多租戶隔離機制',
          bullets: [
            [
              { text: '傳輸與儲存加密：', strong: true },
              {
                text: '全鏈路採用 HTTPS 加密傳輸，使用者登入密碼採用不可逆加鹽雜湊儲存，敏感業務與會員憑證實施權限最小化與欄位級安全防護。'
              }
            ],
            [
              { text: '嚴格多租戶隔離：', strong: true },
              {
                text: '不同租戶商家的門市檔案、會員資料、營業報表、員工帳號與規章制度均依租戶與門市維度嚴格隔離，任何其他商家皆無法跨租戶存取、查詢或匯出您的資料。'
              }
            ],
            [
              { text: '獨立部署可控性：', strong: true },
              {
                text: '桌面端與私有化部署租戶可自行連線專屬後端節點，資料完整留存於您指定的伺服器環境中。'
              }
            ]
          ]
        },
        {
          heading: '三、第三方共享與 SDK 聲明',
          paragraphs: [
            [
              {
                text: '海馬智慧門市不整合任何第三方商業廣告 SDK、使用者畫像 SDK 或跨站行為追蹤腳本，絕不向任何無關第三方出售、出租或揭露門市營運資料及顧客會員資訊。僅於商家主動設定並觸發簡訊通知或聚合支付管道時，系統才會依最小必要原則將對應驗證或結算指令傳送至商家選定的合規服務通道。'
              }
            ]
          ]
        },
        {
          heading: '四、您的權利、未成年人保護與 15 個工作天回應承諾',
          bullets: [
            [
              { text: '查閱、更正與匯出：', strong: true },
              {
                text: '租戶管理員及授權員工可隨時於後台查閱、更正或匯出門市商品、訂單與會員明細；顧客會員可隨時向開卡門市查詢、修改個人資料或申請退卡註銷。'
              }
            ],
            [
              { text: '刪除、撤回同意與帳號註銷：', strong: true },
              {
                text: '您可隨時停止使用服務、於本機清除快取或聯繫我們申請註銷租戶帳號並依法刪除關聯個人資料；撤回同意不影響撤回前基於同意已依法完成的資料處理。'
              }
            ],
            [
              { text: '未成年人保護：', strong: true },
              {
                text: '本系統主要面向具備完全行為能力的門市經營者、員工及成年消費者；未成年人應於監護人陪同與同意下使用會員服務。'
              }
            ],
            [
              { text: '隱私合規聯繫與回應時效：', strong: true },
              { text: '如對本聲明有任何疑問、申訴、查閱或註銷需求，請聯繫營運方 ' },
              { text: 'fwpt.cn', strong: true },
              { text: '（網站備案號：' },
              { text: '陝ICP備2026025219號-1', strong: true },
              { text: '，官方信箱：' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '）。我們將於收到您的有效請求後 ' },
              { text: '15 個工作天', strong: true },
              { text: '內完成核查與回覆。' }
            ]
          ]
        }
      ]
    },
    terms: {
      summary: [
        { text: 'SaaS 服務核心條款：', strong: true },
        { text: '歡迎使用由 ' },
        { text: 'fwpt.cn', strong: true },
        {
          text: ' 提供的海馬智慧門市管理系統（Seahorse Store OS）。您註冊租戶、使用 OneID 登入或實際啟用工作台功能，即表示您已閱讀並同意遵守本服務條款。'
        }
      ],
      sections: [
        {
          heading: '一、OneID 統一通行證與租戶試用說明',
          bullets: [
            [
              { text: '統一身分與快速開通：', strong: true },
              {
                text: '商家可透過 FWPT OneID 統一通行證快速登入並開通海馬智慧門市 SaaS 工作台，支援單店與多門市連鎖、員工角色權限分級及桌面端／Web 端協同使用。'
              }
            ],
            [
              { text: '免費試用與透明計費：', strong: true },
              {
                text: '新註冊租戶可依頁面公示方案享有免費試用期（如體驗版或旗艦版試用活動），以充分評估收銀、會員、預約、庫存與報表功能。試用到期前系統將提前提醒，'
              },
              { text: '絕不進行任何未經授權的強制綁定或靜默自動扣款', strong: true },
              { text: '；到期後您仍可依約匯出歷史營運資料。' }
            ]
          ]
        },
        {
          heading: '二、商家資料所有權與保密義務',
          paragraphs: [
            [
              {
                text: '您在海馬智慧門市中依法登錄與產生的所有營運資料（包含但不限於門市資料、商品項目、收銀帳單、庫存台帳、會員檔案與電子簽章規章紀錄）'
              },
              { text: '均完整歸屬於您對應的租戶商家所有', strong: true },
              {
                text: '。fwpt.cn 僅作為雲端與軟體技術服務商提供穩定運行、安全備份與多租戶隔離保障，絕不擅自檢視、竄改、出售或將您的商業資料用於與本服務無關之用途。'
              }
            ]
          ]
        },
        {
          heading: '三、合法合規經營與帳號安全規範',
          bullets: [
            [
              {
                text: '租戶應確保自身具備合法營業資格，依法依規辦理商品銷售、預付卡儲值與消費者服務，並嚴格遵守消費者權益與個人資料保護相關法規。'
              }
            ],
            [
              {
                text: '租戶管理員應妥善保管帳號密碼及員工權限設定，及時停用離職員工帳號；因帳號外洩、弱密碼或內部越權操作引起的風險由租戶自行承擔管理責任。'
              }
            ],
            [
              {
                text: '嚴禁利用本系統從事洗錢、詐欺、非法集資、惡意攻擊伺服器、逆向破解或侵害第三方合法權益之任何行為。'
              }
            ]
          ]
        },
        {
          heading: '四、系統高可用保障與免責說明',
          paragraphs: [
            [
              {
                text: '我們將持續提供安全更新、資料容災備份與高可用維運保障，並於計畫性維護前盡量提前公告。對於因不可抗力、基礎電信業者故障、第三方支付／硬體設備異常或租戶自身誤操作導致的臨時服務中斷或損失，我們將在合理範圍內第一時間提供技術排查與復原協助，於法律允許範圍內不承擔超出您當期實際支付 SaaS 服務費總額之外的間接賠償責任。'
              }
            ]
          ]
        },
        {
          heading: '五、條款修訂與聯絡方式',
          paragraphs: [
            [
              { text: '本條款如發生實質性修訂，我們將透過系統通知或公示管道提前告知。營運主體：' },
              { text: 'fwpt.cn（海馬智慧門市團隊）', strong: true },
              { text: ' · 網站備案號：' },
              { text: '陝ICP備2026025219號-1', strong: true },
              { text: ' · 官方客服、合規與商業合作信箱：' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '。' }
            ]
          ]
        }
      ]
    },
    member: {
      summary: [
        { text: '會員權益與隱私保障摘要：', strong: true },
        {
          text: '感謝您開通門市會員服務。本協議明確說明會員開卡與儲值消費的透明規則、權益履約歸屬以及您的個人隱私保護承諾，請於勾選同意前仔細閱讀。'
        }
      ],
      sections: [
        {
          heading: '一、開卡與儲值消費透明規則',
          bullets: [
            [
              { text: '自願開卡、規則明示：', strong: true },
              {
                text: '您可於充分瞭解門市展示的會員等級、首充方案、儲贈比例、計次卡項目及適用範圍後自願選擇開卡或辦理儲值，絕無任何隱性強制消費。'
              }
            ],
            [
              { text: '帳目透明可查：', strong: true },
              {
                text: '您的每一次儲值本金、贈送金、計次核銷、折扣明細與剩餘餘額均於系統中清晰留痕，您可於消費時向門市核對每筆明細與電子收據。'
              }
            ]
          ]
        },
        {
          heading: '二、消費與儲值權益歸屬對應開卡門市',
          paragraphs: [
            [
              { text: '您的會員身分、儲值本金、贈送權益、次卡餘額、優惠券及具體線下商品／服務履約，' },
              {
                text: '均直接歸屬並由您實際開卡及收款的對應門市（或其明確公示支援跨店通用的所屬連鎖品牌）獨立提供並承擔責任',
                strong: true
              },
              {
                text: '。海馬智慧門市及 fwpt.cn 僅作為門市數位化收銀與會員管理系統提供軟體技術支援，不直接截留或支配您的門市消費款項。'
              }
            ]
          ]
        },
        {
          heading: '三、會員隱私資料嚴格加密隔離',
          bullets: [
            [
              { text: '僅限開卡門市服務使用：', strong: true },
              {
                text: '您提交的手機號、稱呼、生日（選填）、消費紀錄與服務偏好備註，僅用於開卡門市為您辦理身分識別、核銷記帳、預約提醒與售後跟進。'
              }
            ],
            [
              { text: '加密隔離、絕不外洩：', strong: true },
              {
                text: '您的個人資料與消費紀錄於系統內採用加密與多租戶隔離機制妥善保護，其他無關門市無權查閱，平台與門市均不得將您的手機號或消費資料向無關第三方出售、出租或非法揭露。'
              }
            ]
          ]
        },
        {
          heading: '四、查詢、退卡註銷與門市客服申訴途徑',
          bullets: [
            [
              { text: '查詢、更正與退卡註銷：', strong: true },
              {
                text: '您有權隨時向開卡門市查詢、更正您的會員檔案與餘額流水，或依據預付卡相關管理規範及門市公示之合理規則申請退卡結算與註銷會員資料。'
              }
            ],
            [
              { text: '客服與申訴途徑：', strong: true },
              {
                text: '如於消費、餘額核對或會員隱私方面遇到疑問，請優先聯繫開卡門市櫃檯或店長現場核實處理；若需平台協助核查系統紀錄或回饋隱私合規問題，可來信聯繫營運方 '
              },
              { text: 'fwpt.cn', strong: true },
              { text: '（信箱：' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '，備案號：' },
              { text: '陝ICP備2026025219號-1', strong: true },
              { text: '），我們將於 ' },
              { text: '15 個工作天', strong: true },
              { text: '內受理並協助跟進。' }
            ]
          ]
        }
      ]
    }
  },
  en: {
    privacy: {
      summary: [
        { text: 'Core Privacy Commitment: ', strong: true },
        { text: 'Seahorse Smart Store (Seahorse Store OS) is operated and supported by ' },
        { text: 'fwpt.cn', strong: true },
        {
          text: '. We strictly follow data minimization and multi-tenant isolation standards: store operations and member records are encrypted and isolated by tenant, on-device camera barcode scanning is decoded strictly in local memory with zero retention, and no third-party advertising or behavioral tracking SDKs are ever embedded.'
        }
      ],
      sections: [
        {
          heading: '1. Scope of Data Collected & Used (Data Minimization)',
          bullets: [
            [
              { text: 'Account & OneID Credentials: ', strong: true },
              {
                text: 'When you sign in, register a merchant tenant, or use FWPT OneID, we collect only the account name, phone number, email address, salted password credentials, and store entity name that you actively provide for authentication, multi-store switching, and role-based access control.'
              }
            ],
            [
              { text: 'POS, Member Profiles & Store Operations Data: ', strong: true },
              {
                text: 'Orders, products, member phone numbers, stored-value balances, inventory records, bookings, schedules, and staff commission data entered by merchants and authorized staff are used solely for daily digital operations of the owning tenant store.'
              }
            ],
            [
              { text: 'On-Device Camera Scanning & Peripherals (Zero Retention): ', strong: true },
              {
                text: 'When you actively enable the camera on desktop or mobile to scan member codes, product barcodes, redemption vouchers, or license plates, video frames are decoded exclusively in local device memory without saving raw images or uploading camera feeds to unrelated servers. USB barcode scanners and receipt printers respond locally to your checkout actions.'
              }
            ],
            [
              { text: 'Local Storage & Desktop Preferences: ', strong: true },
              {
                text: 'The web and desktop clients use local storage to preserve your active session token, selected store, cashier interface preferences, and custom server connection URL so the workspace stays responsive. You may sign out or clear local cache at any time.'
              }
            ]
          ]
        },
        {
          heading: '2. Encrypted Storage & Multi-Tenant Isolation',
          bullets: [
            [
              { text: 'Encryption in Transit & at Rest: ', strong: true },
              {
                text: 'All network traffic is protected via HTTPS encryption, login passwords are stored with irreversible salted hashes, and sensitive business and member records are safeguarded with least-privilege access controls and field-level protection.'
              }
            ],
            [
              { text: 'Strict Multi-Tenant Isolation: ', strong: true },
              {
                text: 'Store profiles, member data, financial reports, staff accounts, and store policies are strictly isolated by tenant and store scope. No other merchant can access, query, or export your data across tenant boundaries.'
              }
            ],
            [
              { text: 'Self-Hosted & Private Deployment Control: ', strong: true },
              {
                text: 'Desktop and privately deployed tenants may connect to their own dedicated backend nodes so all operational data remains entirely within the server environment you designate.'
              }
            ]
          ]
        },
        {
          heading: '3. Third-Party Sharing & SDK Disclosure',
          paragraphs: [
            [
              {
                text: 'Seahorse Smart Store integrates zero third-party commercial advertising SDKs, user-profiling SDKs, or cross-site tracking scripts, and never sells, rents, or discloses store operational data or customer member profiles to unrelated third parties. Only when a merchant explicitly configures and triggers SMS notifications or payment gateways does the system transmit the minimum required verification or settlement payload to the merchant-selected compliant provider.'
              }
            ]
          ]
        },
        {
          heading: '4. Your Rights, Minor Protection & 15-Business-Day Response SLA',
          bullets: [
            [
              { text: 'Access, Correction & Export: ', strong: true },
              {
                text: 'Tenant administrators and authorized staff may view, edit, or export store catalogs, orders, and member statements at any time. Customers may request profile lookup, updates, card refund settlement, or account closure directly from their issuing store.'
              }
            ],
            [
              { text: 'Deletion, Consent Withdrawal & Account Closure: ', strong: true },
              {
                text: 'You may discontinue use, clear local cache, or contact us at any time to close your tenant account and delete associated personal data in accordance with applicable law. Withdrawing consent does not affect lawful processing completed prior to withdrawal.'
              }
            ],
            [
              { text: 'Minor Protection: ', strong: true },
              {
                text: 'This service is intended for store operators, authorized staff, and adult consumers with full legal capacity. Minors should use member services only with guardian supervision and consent.'
              }
            ],
            [
              { text: 'Privacy Contact & Response Timeframe: ', strong: true },
              { text: 'For any privacy inquiries, complaints, data access, or account deletion requests, please contact the operator ' },
              { text: 'fwpt.cn', strong: true },
              { text: ' (ICP Filing No.: ' },
              { text: 'Shaanxi ICP 2026025219-1', strong: true },
              { text: ', Official Email: ' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '). We will verify and respond to valid requests within ' },
              { text: '15 business days', strong: true },
              { text: '.' }
            ]
          ]
        }
      ]
    },
    terms: {
      summary: [
        { text: 'Core SaaS Terms of Service: ', strong: true },
        { text: 'Welcome to Seahorse Smart Store (Seahorse Store OS), provided by ' },
        { text: 'fwpt.cn', strong: true },
        {
          text: '. By registering a tenant, signing in with OneID, or enabling workspace features, you acknowledge that you have read and agree to be bound by these Terms of Service.'
        }
      ],
      sections: [
        {
          heading: '1. OneID SSO & Tenant Trial Terms',
          bullets: [
            [
              { text: 'Unified Identity & Rapid Provisioning: ', strong: true },
              {
                text: 'Merchants can sign in with FWPT OneID to launch the Seahorse Smart Store SaaS workspace, supporting single-store and multi-branch chains, role-based staff permissions, and seamless desktop/web collaboration.'
              }
            ],
            [
              { text: 'Free Trial & Transparent Billing: ', strong: true },
              {
                text: 'Newly registered tenants receive a free trial according to the published plan (such as trial or flagship evaluation offers) to thoroughly evaluate POS, membership, booking, inventory, and reporting workflows. Advance reminders are sent before trial expiration with '
              },
              { text: 'no unauthorized forced bundling or silent auto-billing', strong: true },
              { text: '; you may still export historical business records upon expiration.' }
            ]
          ]
        },
        {
          heading: '2. Merchant Data Ownership & Confidentiality',
          paragraphs: [
            [
              {
                text: 'All operational data lawfully entered or generated within Seahorse Smart Store—including store profiles, product catalogs, POS receipts, inventory ledgers, member profiles, and signed store policies—'
              },
              { text: 'belongs exclusively to your tenant merchant', strong: true },
              {
                text: '. As a cloud and software provider, fwpt.cn delivers reliable operation, secure backups, and multi-tenant isolation, and will never inspect, alter, sell, or repurpose your business data for unrelated activities.'
              }
            ]
          ]
        },
        {
          heading: '3. Legal Compliance & Account Security',
          bullets: [
            [
              {
                text: 'Tenants must hold valid business qualifications, conduct retail sales, prepaid card issuance, and consumer services lawfully, and comply with all applicable consumer protection and personal data protection laws.'
              }
            ],
            [
              {
                text: 'Tenant administrators must safeguard credentials and staff role assignments and promptly disable accounts of departing staff. Risks resulting from leaked credentials, weak passwords, or internal privilege misuse are managed by the tenant.'
              }
            ],
            [
              {
                text: 'Using this platform for money laundering, fraud, illegal fundraising, cyberattacks, reverse engineering, or infringing third-party rights is strictly prohibited.'
              }
            ]
          ]
        },
        {
          heading: '4. High Availability SLA & Disclaimer',
          paragraphs: [
            [
              {
                text: 'We provide continuous security updates, disaster-recovery backups, and high-availability operations, with advance notice whenever planned maintenance is scheduled. For temporary service interruptions or losses caused by force majeure, carrier outages, third-party payment or hardware failures, or tenant misconfiguration, we will provide prompt technical troubleshooting and recovery assistance within reasonable scope. To the fullest extent permitted by law, indirect liability shall not exceed the total SaaS subscription fees actually paid by you for the current billing term.'
              }
            ]
          ]
        },
        {
          heading: '5. Policy Updates & Contact',
          paragraphs: [
            [
              { text: 'Material updates to these terms will be announced in advance via in-app notices or official channels. Operator: ' },
              { text: 'fwpt.cn (Seahorse Smart Store Team)', strong: true },
              { text: ' · ICP Filing No.: ' },
              { text: 'Shaanxi ICP 2026025219-1', strong: true },
              { text: ' · Official Support, Compliance & Business Email: ' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: '.' }
            ]
          ]
        }
      ]
    },
    member: {
      summary: [
        { text: 'Member Benefits & Privacy Summary: ', strong: true },
        {
          text: 'Thank you for joining the store membership program. This agreement clearly outlines transparent card and stored-value rules, issuing-store fulfillment responsibility, and our commitment to protecting your personal privacy. Please review carefully before agreeing.'
        }
      ],
      sections: [
        {
          heading: '1. Transparent Card & Stored-Value Rules',
          bullets: [
            [
              { text: 'Voluntary Enrollment & Clear Terms: ', strong: true },
              {
                text: 'You may voluntarily enroll or top up after reviewing the store-displayed membership tiers, initial recharge plans, bonus ratios, session-card items, and eligible scope, with zero hidden or mandatory charges.'
              }
            ],
            [
              { text: 'Transparent Ledger & Receipts: ', strong: true },
              {
                text: 'Every principal top-up, bonus credit, session redemption, discount breakdown, and remaining balance is clearly recorded in the system so you can verify every transaction and digital receipt at the store.'
              }
            ]
          ]
        },
        {
          heading: '2. Usage & Balance Tied to Issuing Store',
          paragraphs: [
            [
              { text: 'Your membership status, stored-value principal, bonus perks, remaining card sessions, coupons, and offline goods or service fulfillment ' },
              {
                text: 'are independently provided and solely backed by the issuing and payment-collecting store (or its explicitly designated multi-branch chain brand)',
                strong: true
              },
              {
                text: '. Seahorse Smart Store and fwpt.cn serve solely as the digital POS and membership software provider and do not hold, intercept, or control your payments to the store.'
              }
            ]
          ]
        },
        {
          heading: '3. Strict Encryption & Isolation of Member Privacy Data',
          bullets: [
            [
              { text: 'Valid at Issuing Store Only: ', strong: true },
              {
                text: 'Your phone number, display name, optional birthday, transaction history, and service preference notes are used exclusively by your issuing store for identity verification, balance accounting, booking reminders, and after-sales service.'
              }
            ],
            [
              { text: 'Encrypted Isolation, Zero Leaks: ', strong: true },
              {
                text: 'Your personal details and spending records are protected through encryption and multi-tenant isolation. Unrelated stores cannot view your records, and neither the platform nor the store may sell, rent, or unlawfully disclose your phone number or consumption data to unrelated third parties.'
              }
            ]
          ]
        },
        {
          heading: '4. Inquiries, Card Cancellation & Store Support Escalation',
          bullets: [
            [
              { text: 'Access, Correction & Cancellation: ', strong: true },
              {
                text: 'You may inquire about or update your member profile and balance ledger at your issuing store at any time, or request card settlement and profile deletion in accordance with applicable prepaid-card regulations and reasonable store rules.'
              }
            ],
            [
              { text: 'Support & Appeal Channels: ', strong: true },
              {
                text: 'For questions regarding charges, balance verification, or member privacy, please first contact your issuing store front desk or manager for on-site verification. If you require platform assistance to review system records or report privacy compliance concerns, please email operator '
              },
              { text: 'fwpt.cn', strong: true },
              { text: ' (Email: ' },
              { text: 'admin@fwpt.cn', strong: true },
              { text: ', ICP Filing No.: ' },
              { text: 'Shaanxi ICP 2026025219-1', strong: true },
              { text: '). We will acknowledge and follow up within ' },
              { text: '15 business days', strong: true },
              { text: '.' }
            ]
          ]
        }
      ]
    }
  }
}

export function resolveLegalDocLocale(locale: AppLocale): LegalDocLocale {
  if (locale === 'zh-CN') return 'zh-CN'
  if (locale === 'zh-TW') return 'zh-TW'
  return 'en'
}

export function getLegalDocument(locale: AppLocale, tab: SeahorseLegalTab): LegalDocument {
  const docLocale = resolveLegalDocLocale(locale)
  return LEGAL_DOCS[docLocale][tab]
}
