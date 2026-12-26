import Foundation

/// 应用内文案。固定文字使用常量，含变量的整句由对应的方法生成。
enum AppStrings {
    enum Tab {
        static let plan = "我的计划"
        static let library = "动作库"
        static let tracking = "轨迹"
        static let profile = "个人资料"
    }

    enum Common {
        static let done = "完成"
        static let cancel = "取消"
        static let close = "关闭"
        static let send = "发送"
        static let optional = "可选"
        static let reportDiscomfort = "报告不适"

        static func userMessage(_ text: String) -> String { "你。\(text)" }
        static func coachMessage(_ text: String) -> String { "教练。\(text)" }
        static func reps(_ count: Int) -> String { "\(count) 次" }
    }

    enum Library {
        static let all = "全部"
        static let search = "搜索动作"
        static let equipment = "器械"
        static let demo = "查看示范"
        static let cues = "动作要点"
        static let demoPlaceholder = "示范占位"

        static let filters = [all, Exercise.dumbbell, Exercise.barbell, Exercise.bodyweight]

        static func details(equipment: String, focus: String) -> String { "\(equipment) · \(focus)" }
    }

    enum Exercise {
        static let dumbbell = "哑铃"
        static let barbell = "杠铃"
        static let bodyweight = "自重"
        static let lowerBody = "下肢力量"
        static let unilateral = "单侧力量"
        static let upperBody = "上肢力量"
        static let jumpAndLand = "起跳与落地"
        static let mobility = "活动度"
        static let power = "快速发力"
        static let takeoff = "起跳技术"
        static let squat = "高脚杯深蹲"
        static let splitSquat = "哑铃分腿蹲"
        static let press = "地雷杠上推"
        static let landing = "落地练习"
        static let ankle = "踝关节活动"
        static let clean = "杠铃高翻"
        static let squatCues = ["哑铃贴近胸前", "缓慢下蹲，脚掌保持接触地面"]
        static let splitSquatCues = ["前后错开双脚", "保持平衡，控制下落"]
        static let pressCues = ["确认杠铃底端固定", "向上推起后控制回落"]
        static let landingCues = ["落地时屈髋屈膝", "落地后先稳住身体"]
        static let ankleCues = ["脚跟贴地", "在舒适范围内活动"]
        static let cleanCues = ["回放时观察髋膝伸展", "对照接杠时的肘部位置"]
    }

    enum Profile {
        static let defaultName = "训练者"
        static let basics = "基本信息"
        static let nickname = "昵称"
        static let experience = "训练经验"
        static let conditions = "训练条件"
        static let days = "可训练日"
        static let equipment = "常用器械"
        static let jumpBaseline = "弹跳基线"
        static let edit = "编辑资料"
    }

    enum Example {
        static let experience = "1 年"
        static let availableDays = "周二、周四、周六"
        static let equipment = "哑铃、杠铃"
        static let jumpHeight = "42 cm"
        static let goal = "我想提高弹跳。周二、周四和周六有空，健身房只有哑铃和杠铃。"
        static let strength = "基础力量"
        static let jump = "专项起跳"
        static let strengthDuration = "3 个月"
        static let powerDuration = "2 个月"
        static let jumpDuration = "4 个月"
        static let workout = "训练日示例"
        static let restDay = "休息日示例"
        static let clean = "高翻训练示例"
        static let reset = "重置演示"
        static let options = "计划演示选项"
        static let saturdaySession = "下一次 · 周六 下肢力量"
        static let sundaySession = "下一次 · 周日 快速发力"
        static let jumpGoal = "提升弹跳"
        static let strengthStage = "基础力量阶段"
        static let sessionSummary = "预计 35 分钟 · 3 个动作"
        static let warmupSets = "2 × 8"
        static let mainSets = "3 × 5"
        static let landingSets = "3 × 3"
        static let jumpQuestion = "你最近的原地纵跳有多高？"
        static let draftReply = "我准备了一份弹跳训练草案。你可以先看看阶段和每周安排。"
        static let planDuration = "预计 9 个月"
    }

    enum Day {
        static let monday = "周一"
        static let tuesday = "周二"
        static let wednesday = "周三"
        static let thursday = "周四"
        static let friday = "周五"
        static let saturday = "周六"
        static let sunday = "周日"

        static let weekdays = [monday, tuesday, wednesday, thursday, friday, saturday, sunday]
    }

    enum Plan {
        static let prompt = "你想练什么？"
        static let hint = "聊聊你的目标和训练条件"
        static let tryJump = "试试弹跳计划示例"
        static let tryRecording = "试试高翻录像"
        static let goalPlaceholder = "说说你的训练目标"
        static let preview = "查看计划草案"
        static let completed = "今日训练已完成"
        static let restDay = "今天休息"
        static let paused = "训练已暂停 · 等待复评"
        static let viewDiscomfort = "查看不适记录"
        static let start = "开始训练"
        static let reschedule = "调整训练日期"
        static let viewChanges = "查看改期"
        static let calendar = "训练日历"
        static let previousWeek = "上一周"
        static let nextWeek = "下一周"
        static let rest = "休息"
        static let today = "今天"
        static let messagePlaceholder = "输入消息"
        static let create = "制定计划"
        static let phases = "训练阶段"
        static let review = "阶段结束后复评 · 根据训练记录调整后续安排"
        static let firstWeek = "第一周"
        static let discuss = "继续讨论"
        static let activate = "启用计划"
        static let draft = "计划草案"
        static let date = "训练日期"
        static let unchanged = "本周训练内容照常"
        static let confirmReschedule = "确认改期"

        static func todayLabel(_ day: String) -> String { "\(today) · \(day)" }
        static func week(_ number: Int) -> String { "第 \(number) 周" }
    }

    enum Discomfort {
        static let paused = "当前训练已暂停"
        static let exampleReport = "蹲到一半，右膝前侧刺痛。"
        static let exampleQuestion = "走路时也会痛吗？"
        static let exampleReply = "只有下蹲时痛。"
        static let exampleAssessment = "示例评估"
        static let current = "本次"
        static let pauseLowerBody = "暂停下肢训练"
        static let followUp = "后续"
        static let awaitingReview = "等待复评"
        static let demoNote = "固定演示内容。输入仅显示在对话中。"
        static let returnToPlan = "返回我的计划"
        static let detailsPlaceholder = "补充情况"
        static let title = "不适评估"
    }

    enum Replacement {
        static let once = "仅本次"
        static let current = "当前动作"
        static let details = "查看动作详情"
        static let preview = "动作替换预览"
        static let original = "原动作"
        static let alternative = "替代动作"
        static let sets = "组次"
        static let exampleSets = "3 × 5 → 每侧 3 × 5"
        static let scope = "影响范围"
        static let future = "后续相同动作"
        static let confirm = "确认替换"
        static let preferencePlaceholder = "说说你的动作偏好"
        static let title = "调整动作"

        static func request(_ exercise: String) -> String { "我不喜欢\(exercise)，能换一个吗？" }
    }

    enum Workout {
        static let finish = "结束训练"
        static let title = "训练中"
        static let demo = "看示范"
        static let confirmed = "全部组次已确认"
        static let review = "回看本组视频"
        static let record = "录制本组视频"
        static let recorded = "已录制"
        static let actualReps = "实际完成"
        static let effort = "本组费力程度"
        static let easy = "轻松"
        static let moderate = "适中"
        static let hard = "吃力"
        static let stability = "动作感觉"
        static let stable = "稳定"
        static let average = "一般"
        static let unstable = "不稳"
        static let current = "当前组"
        static let pending = "待开始"

        static let effortOptions = [easy, moderate, hard]
        static let stabilityOptions = [stable, average, unstable]

        static func confirm(_ set: Int) -> String { "确认第 \(set) 组" }
        static func setTitle(_ set: Int) -> String { "第 \(set) 组" }
        static func progress(_ current: Int, total: Int) -> String { "\(current) / \(total)" }
        static func progressLabel(_ confirmed: Int, total: Int) -> String {
            "已确认 \(confirmed) 组，共 \(total) 组"
        }
        static func target(set: Int, reps: Int) -> String {
            "\(setTitle(set))  ·  目标 \(Common.reps(reps))"
        }
        static func summary(reps: Int, effort: String, stability: String) -> String {
            "\(Common.reps(reps)) · \(effort) · \(stability)"
        }
    }

    enum Camera {
        static let permissionDenied = "请在系统设置中允许相机访问，或返回导入视频。"
        static let unsupported = "此设备暂时无法录制视频。"
        static let startFailed = "相机无法启动。"
        static let saveFailed = "本次视频未能保存，请返回后重试。"
        static let poseGuide = "侧面拍摄，尽量让全身入镜"
        static let barbellGuide = "固定手机，从侧面拍摄完整的杠铃运动"
        static let stop = "停止录制"
        static let start = "开始录制"

        static func recording(limit: Int) -> String { "录制中 · 最长 \(limit) 秒" }
    }

    enum Video {
        static let loading = "正在读取视频…"
        static let pause = "暂停"
        static let play = "播放"
        static let normalRate = "1×"
        static let halfRate = "0.5×"
        static let switchToHalf = "切换至半速"
        static let switchToNormal = "切换至原速"
        static let progress = "视频进度"
    }

    enum SetVideo {
        static let openCamera = "打开相机"
        static let retake = "重录本组"
        static let simulatorHint = "模拟器可导入视频或查看关节线示例"
        static let importing = "正在导入…"
        static let importVideo = "从相册导入视频"
        static let showExample = "看关节线示例"
        static let cleanReview = "高翻回看 · 对照髋膝伸展和接杠时的肘位。黄色是手腕轨迹。"
        static let back = "返回本组"
        static let guide = "以侧面全身入镜，回看时可慢放并显示姿态线。"
        static let unreadable = "无法读取选中的视频。"
        static let tooLong = "请选择 30 秒以内的视频。"
        static let importFailed = "视频导入失败，请重试。"
        static let invalidDuration = "此视频长度无法回看，请录制或导入 30 秒以内的视频。"

        static func title(_ set: Int) -> String { "第 \(set) 组视频" }
        static func prompt(_ set: Int) -> String { "录下第 \(set) 组" }
    }

    enum Pose {
        static let lines = "关节线"
        static let estimate = "画面估算"
        static let analyzing = "正在本机识别关节点…"
        static let legend = "红线为身体关节，黄线为手腕轨迹"
        static let noJoints = "未识别到清晰的关节点。可正常回放原视频。"
        static let analysisFailed = "无法读取或分析这段视频。"
        static let example = "关节线示例"
        static let progress = "示例动作进度"
        static let exampleGuide = "拖动进度查看示意线条。录制或导入后会识别真实画面。"

        static func kneeAngle(_ degrees: Int) -> String { "膝角 \(degrees)°" }
        static func elbowAngle(_ degrees: Int) -> String { "肘角 \(degrees)°" }
    }

    enum Tracking {
        static let title = "杠铃轨迹"
        static let capture = "杠铃追踪"
        static let heading = "杠铃位置与速度"
        static let guide = "固定手机，从侧面拍摄杠铃片和完整动作。"
        static let record = "录制杠铃视频"
        static let importVideo = "导入训练视频"
        static let importing = "导入中…"
        static let limits = "支持最长 60 秒视频 · 在设备本地分析"
        static let history = "轨迹记录"
        static let emptyHistory = "保存分析结果后，可在这里回看视频和速度。"
        static let saving = "保存中…"
        static let save = "保存轨迹记录"
        static let update = "更新轨迹记录"
        static let reselect = "重新框选杠铃"
        static let cancel = "取消分析"
        static let start = "开始追踪"
        static let selectTarget = "选择追踪目标"
        static let analysis = "轨迹分析"
        static let selection = "框选杠铃片的位置"
        static let automaticSelection = "自动找到圆形候选，请核对或重新框选"
        static let selectGuide = "在画面中拖动框选杠铃片或杠铃端。"
        static let reselectGuide = "拖动可重新框选，确认框住的是杠铃。"
        static let firstFrame = "起始画面"
        static let chooseFrame = "选择起始画面"
        static let calibrate = "换算为米/秒"
        static let targetHeight = "框选目标的实际高度"
        static let diameterPlaceholder = "45"
        static let centimeters = "cm"
        static let calibrationGuide = "完整圈选杠铃片后填写其实际直径，例如 45 cm。侧面固定拍摄，结果为画面平面的速度估算。"
        static let invalidHeight = "请输入大于 0 且不超过 300 的厘米数。"
        static let invalidVideo = "请选择有效且不超过 60 秒的训练视频。"
        static let invalidTarget = "请框选画面中清晰可见的杠铃片或杠铃端。"
        static let decodingFailed = "视频读取失败，请重试或换一段视频。"
        static let noMovementSamples = "无法持续识别此目标，请重新选择清晰的杠铃片。"
        static let saveFailed = "保存失败，请重试。"

        static func duration(_ seconds: Double) -> String { String(format: "%.1f 秒", seconds) }
        static func frameTime(_ seconds: Double) -> String { String(format: "%.2f 秒", seconds) }
        static func progress(_ fraction: Double) -> String { "正在跟踪杠铃… \(Int(fraction * 100))%" }
        static func saved(at date: Date) -> String {
            "已保存 · \(date.formatted(date: .omitted, time: .shortened))"
        }
    }

    enum Capture {
        static let close = "关闭录制"
        static let settings = "训练参数"
        static let keepVisible = "将杠铃保持在画面内"
        static let guide = "固定手机侧拍，也可以点一下杠铃片来辅助识别。"
        static let weight = "重量"
        static let editSettings = "编辑负重、目标次数和杠铃片直径"
        static let saving = "正在保存…"
        static let savingVideo = "正在保存视频"
        static let recordingLocked = "录制中 · 杠铃已锁定"
        static let recovering = "录制中 · 正在恢复追踪"
        static let starting = "正在启动相机"
        static let unavailable = "相机不可用"
        static let locked = "已识别到杠铃 · 可以开始录制"
        static let checking = "正在确认目标"
        static let lost = "目标丢失 · 重新寻找杠铃"
        static let searching = "正在寻找杠铃片"
        static let weightLabel = "杠铃重量 kg"
        static let diameterLabel = "杠铃片实际直径 cm"
        static let diameterGuide = "默认按 45 cm 标准片换算速度，可按实际尺寸修改。"

        static func elapsed(_ seconds: Int) -> String {
            String(format: "%02d:%02d", seconds / 60, seconds % 60)
        }
        static func weightKG(_ weight: Double) -> String {
            "\(weight.formatted(.number.precision(.fractionLength(0...1)))) kg"
        }
        static func diameterCM(_ diameter: Double) -> String {
            "Φ \(diameter.formatted(.number.precision(.fractionLength(0...1)))) cm"
        }
        static func targetReps(_ count: Int) -> String { "目标次数 \(count)" }
        static func progress(_ count: Int, target: Int) -> String { "\(count) / \(target) 次" }
        static func lastMeanVelocity(_ unit: String) -> String { "最近一次平均上升速度 · \(unit)" }
    }

    enum Results {
        static let progress = "轨迹回放进度"
        static let restoreSpeed = "恢复原速"
        static let halfSpeed = "半速回放"
        static let path = "轨迹线"
        static let currentVertical = "当前垂直速度"
        static let peakUpward = "峰值上升速度"
        static let planar = "当前平面速度"
        static let stationary = "静止"
        static let time = "时间"
        static let speed = "速度"
        static let position = "当前位置"
        static let direction = "正值表示向上，负值表示向下。"

        static func stoppedEarly(at time: Double) -> String {
            "追踪在 \(time.formatted(.number.precision(.fractionLength(1)))) 秒时结束，之后的画面没有可靠速度。"
        }
        static func chartTitle(_ unit: String) -> String { "垂直速度 · \(unit)" }
        static func axisTime(_ seconds: Double) -> String { String(format: "%.0fs", seconds) }
        static func measurement(_ value: String, unit: String) -> String { "\(value) \(unit)" }
        static func metricLabel(_ title: String, value: String, unit: String) -> String {
            "\(title) \(measurement(value, unit: unit))"
        }
    }

    enum Velocity {
        static let metersPerSecond = "m/s"
        static let pixelsPerSecond = "px/s"
        static let missing = "—"

        static func format(_ value: Double?, unit: String) -> String {
            guard let value else { return missing }
            return String(format: unit == metersPerSecond ? "%.2f" : "%.0f", value)
        }
    }

    enum NumberInput {
        static func text(_ value: Double) -> String { String(format: "%g", value) }
        static func parse(_ text: String) -> Double? {
            Double(text.replacingOccurrences(of: ",", with: "."))
        }
    }
}

// MARK: - SF Symbols

enum AppSymbol {
    static let arrowCounterclockwise = "arrow.counterclockwise"
    static let arrowUp = "arrow.up"
    static let boltFill = "bolt.fill"
    static let calendar = "calendar"
    static let lineChart = "chart.xyaxis.line"
    static let checkmark = "checkmark"
    static let checkmarkCircle = "checkmark.circle"
    static let checkmarkCircleFill = "checkmark.circle.fill"
    static let chevronLeft = "chevron.left"
    static let chevronRight = "chevron.right"
    static let docText = "doc.text"
    static let dumbbell = "dumbbell"
    static let dumbbellFill = "dumbbell.fill"
    static let ellipsisCircle = "ellipsis.circle"
    static let exclamationmarkCircle = "exclamationmark.circle"
    static let exclamationmarkTriangle = "exclamationmark.triangle"
    static let figureCooldown = "figure.cooldown"
    static let figureFlexibility = "figure.flexibility"
    static let functionalStrength = "figure.strengthtraining.functional"
    static let strength = "figure.strengthtraining.traditional"
    static let infoCircle = "info.circle"
    static let search = "magnifyingglass"
    static let moon = "moon"
    static let pauseCircle = "pause.circle"
    static let pauseFill = "pause.fill"
    static let pencil = "pencil"
    static let person = "person"
    static let personCropCircle = "person.crop.circle"
    static let photoOnRectangle = "photo.on.rectangle"
    static let playCircle = "play.circle"
    static let playFill = "play.fill"
    static let playRectangle = "play.rectangle"
    static let recordCircle = "record.circle"
    static let rectangleStack = "rectangle.stack"
    static let scope = "scope"
    static let sliders = "slider.horizontal.3"
    static let stopFill = "stop.fill"
    static let tag = "tag"
    static let textBubble = "text.bubble"
    static let trayAndArrowDown = "tray.and.arrow.down"
    static let video = "video"
    static let videoBadgePlus = "video.badge.plus"
    static let videoFill = "video.fill"
    static let close = "xmark"

    static func phase(_ number: Int) -> String { "\(number).circle" }
}

// MARK: - 内部标识（涉及已保存的记录和自动化测试，请保持稳定）

enum AppIdentifier {
    static let detectionStatus = "杠铃检测状态"
    static let sessionQueue = "training.camera.session"
    static let poseQueue = "training.camera.pose"
    static let recordsFolder = "BarbellRecords"
    static let recordFile = "record.json"
    static let movieExtension = "mov"

    static func videoFile(extension ext: String) -> String { "video.\(ext)" }
}
