import 'dart:convert';

/// All 80 standard COCO object categories shared by Android
/// `ssd_mobilenet_v1_1_metadata.tflite` and iOS `yolo11n.mlpackage`.
enum TargetClass {
  // 人物
  person('person', '人', '人物', ['行人', '人类', '人体', 'human', 'people']),

  // 动物
  bird('bird', '鸟', '动物', ['小鸟', '飞鸟']),
  cat('cat', '猫', '动物', ['猫咪', '小猫', '宠物', 'kitten']),
  dog('dog', '狗', '动物', ['小狗', '狗狗', '宠物', 'puppy']),
  horse('horse', '马', '动物', ['骏马']),
  sheep('sheep', '羊', '动物', ['绵羊', '山羊']),
  cow('cow', '牛', '动物', ['奶牛', '黄牛']),
  elephant('elephant', '大象', '动物', ['象']),
  bear('bear', '熊', '动物', ['黑熊', '棕熊']),
  zebra('zebra', '斑马', '动物', []),
  giraffe('giraffe', '长颈鹿', '动物', []),

  // 交通工具
  bicycle('bicycle', '自行车', '交通工具', ['单车', '脚踏车', 'bike']),
  car('car', '汽车', '交通工具', ['小车', '轿车', '车辆', 'auto']),
  motorcycle('motorcycle', '摩托车', '交通工具', ['摩托', '机车', '电摩', 'motorbike']),
  airplane('airplane', '飞机', '交通工具', ['客机', 'plane']),
  bus('bus', '公交车', '交通工具', ['巴士', '大巴']),
  train('train', '火车', '交通工具', ['列车', '高铁', '地铁']),
  truck('truck', '卡车', '交通工具', ['货车', '大货车']),
  boat('boat', '船', '交通工具', ['小船', '船只', 'ship']),

  // 道路与户外
  trafficLight('traffic light', '红绿灯', '道路与户外', ['信号灯', '交通灯']),
  fireHydrant('fire hydrant', '消防栓', '道路与户外', ['消火栓']),
  stopSign('stop sign', '停车标志', '道路与户外', ['停止牌', '路标']),
  parkingMeter('parking meter', '停车计时器', '道路与户外', ['咪表']),
  bench('bench', '长椅', '道路与户外', ['长凳', '公园椅']),

  // 随身物品
  backpack('backpack', '背包', '随身物品', ['书包', '双肩包', '包', 'bag']),
  umbrella('umbrella', '雨伞', '随身物品', ['伞', '阳伞']),
  handbag('handbag', '手提包', '随身物品', ['女包', '包包', '包', 'bag', 'purse']),
  tie('tie', '领带', '随身物品', ['necktie']),
  suitcase('suitcase', '行李箱', '随身物品', ['拉杆箱', '旅行箱', '箱子', 'luggage']),

  // 运动器材
  frisbee('frisbee', '飞盘', '运动器材', ['飞碟']),
  skis('skis', '双板滑雪板', '运动器材', ['滑雪板', '双板']),
  snowboard('snowboard', '单板滑雪板', '运动器材', ['滑雪板', '单板']),
  sportsBall('sports ball', '运动球', '运动器材', [
    '球',
    '足球',
    '篮球',
    '排球',
    '网球',
    'ball',
    'soccer',
    'basketball',
  ]),
  kite('kite', '风筝', '运动器材', []),
  baseballBat('baseball bat', '棒球棒', '运动器材', ['球棒']),
  baseballGlove('baseball glove', '棒球手套', '运动器材', ['手套']),
  skateboard('skateboard', '滑板', '运动器材', ['滑板车']),
  surfboard('surfboard', '冲浪板', '运动器材', []),
  tennisRacket('tennis racket', '网球拍', '运动器材', ['球拍', '拍子', 'racket']),

  // 瓶杯餐具
  bottle('bottle', '瓶子', '瓶杯餐具', ['水瓶', '矿泉水', '饮料瓶', '酒瓶']),
  wineGlass('wine glass', '高脚杯', '瓶杯餐具', ['红酒杯', '酒杯', '杯子']),
  cup('cup', '杯子', '瓶杯餐具', ['水杯', '茶杯', '马克杯', '咖啡杯', 'mug']),
  fork('fork', '叉子', '瓶杯餐具', ['餐叉']),
  knife('knife', '刀', '瓶杯餐具', ['餐刀', '小刀']),
  spoon('spoon', '勺子', '瓶杯餐具', ['汤勺', '调羹']),
  bowl('bowl', '碗', '瓶杯餐具', ['饭碗']),

  // 食物水果
  banana('banana', '香蕉', '食物水果', ['水果']),
  apple('apple', '苹果', '食物水果', ['水果']),
  sandwich('sandwich', '三明治', '食物水果', ['食物']),
  orange('orange', '橙子', '食物水果', ['橘子', '柑橘', '水果']),
  broccoli('broccoli', '西兰花', '食物水果', ['蔬菜']),
  carrot('carrot', '胡萝卜', '食物水果', ['蔬菜']),
  hotDog('hot dog', '热狗', '食物水果', ['食物']),
  pizza('pizza', '披萨', '食物水果', ['比萨', '食物']),
  donut('donut', '甜甜圈', '食物水果', ['甜品', 'doughnut']),
  cake('cake', '蛋糕', '食物水果', ['甜品']),

  // 家具陈设
  chair('chair', '椅子', '家具陈设', ['凳子', '座椅', '板凳']),
  couch('couch', '沙发', '家具陈设', ['sofa']),
  pottedPlant('potted plant', '盆栽', '家具陈设', ['绿植', '植物', '花盆', 'plant']),
  bed('bed', '床', '家具陈设', ['大床']),
  diningTable('dining table', '餐桌', '家具陈设', ['桌子', '书桌', '桌面', 'table']),
  toilet('toilet', '马桶', '家具陈设', ['坐便器']),

  // 电子设备
  tv('tv', '电视', '电子设备', ['显示器', '屏幕', '电视机', 'monitor', 'screen']),
  laptop('laptop', '笔记本', '电子设备', ['笔记本电脑', '电脑', 'computer']),
  mouse('mouse', '鼠标', '电子设备', ['电脑鼠标']),
  remote('remote', '遥控器', '电子设备', ['遥控']),
  keyboard('keyboard', '键盘', '电子设备', ['电脑键盘']),
  cellPhone('cell phone', '手机', '电子设备', ['电话', '智能机', 'phone', 'mobile']),

  // 厨卫家电
  microwave('microwave', '微波炉', '厨卫家电', ['家电']),
  oven('oven', '烤箱', '厨卫家电', ['家电']),
  toaster('toaster', '烤面包机', '厨卫家电', ['多士炉', '家电']),
  sink('sink', '水槽', '厨卫家电', ['洗手池', '水池']),
  refrigerator('refrigerator', '冰箱', '厨卫家电', ['电冰箱', 'fridge']),

  // 日常杂物与玩具
  book('book', '书', '日常杂物与玩具', ['书本', '图书', '书籍']),
  clock('clock', '时钟', '日常杂物与玩具', ['钟', '挂钟', '闹钟']),
  vase('vase', '花瓶', '日常杂物与玩具', []),
  scissors('scissors', '剪刀', '日常杂物与玩具', ['剪子']),
  teddyBear('teddy bear', '泰迪熊', '日常杂物与玩具', [
    '玩偶',
    '毛绒玩具',
    '小熊',
    '熊',
    'doll',
    'plush',
  ]),
  hairDrier('hair drier', '吹风机', '日常杂物与玩具', ['电吹风', 'hair dryer']),
  toothbrush('toothbrush', '牙刷', '日常杂物与玩具', []);

  const TargetClass(this.wire, this.label, this.category, this.aliases);
  final String wire;
  final String label;
  final String category;
  final List<String> aliases;

  static const List<TargetClass> quickPresets = <TargetClass>[
    person,
    dog,
    cat,
    sportsBall,
    car,
    bicycle,
    bottle,
    backpack,
    chair,
    teddyBear,
  ];

  static const List<String> categoryOrder = <String>[
    '人物',
    '动物',
    '交通工具',
    '运动器材',
    '随身物品',
    '瓶杯餐具',
    '家具陈设',
    '电子设备',
    '食物水果',
    '厨卫家电',
    '道路与户外',
    '日常杂物与玩具',
  ];

  bool matchesQuery(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (label.toLowerCase().contains(q) ||
        wire.toLowerCase().contains(q) ||
        category.toLowerCase().contains(q)) {
      return true;
    }
    for (final alias in aliases) {
      if (alias.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  int _matchRank(String q) {
    final labelLower = label.toLowerCase();
    final wireLower = wire.toLowerCase();
    if (labelLower == q || wireLower == q) return 0;
    if (aliases.any((a) => a.toLowerCase() == q)) return 1;
    if (labelLower.startsWith(q) || wireLower.startsWith(q)) return 2;
    if (aliases.any((a) => a.toLowerCase().startsWith(q))) return 3;
    if (labelLower.contains(q) || wireLower.contains(q)) return 4;
    if (aliases.any((a) => a.toLowerCase().contains(q))) return 5;
    return 6;
  }

  static List<TargetClass> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return values;
    final matches = values.where((t) => t.matchesQuery(q)).toList();
    matches.sort((a, b) => a._matchRank(q).compareTo(b._matchRank(q)));
    return matches;
  }

  static TargetClass fromWire(String? raw) {
    for (final value in TargetClass.values) {
      if (value.wire == raw) return value;
    }
    return TargetClass.person;
  }
}

enum DistanceControlMode {
  lidarMetric('lidar', 'LiDAR 测距停车'),
  visualScale('visual', '视觉框高保持'),
  continuous('continuous', '连续跟随');

  const DistanceControlMode(this.wire, this.label);
  final String wire;
  final String label;

  static DistanceControlMode fromWire(String? raw) {
    for (final value in DistanceControlMode.values) {
      if (value.wire == raw) return value;
    }
    return DistanceControlMode.visualScale;
  }
}

/// Normalised detection box in upright viewport coordinates, origin at top left.
class PersonBox {
  const PersonBox({
    required this.centreX,
    required this.centreY,
    required this.width,
    required this.height,
  });

  final double centreX;
  final double centreY;
  final double width;
  final double height;

  bool get isValid =>
      centreX.isFinite &&
      centreY.isFinite &&
      width.isFinite &&
      height.isFinite &&
      width > 0 &&
      height > 0 &&
      width <= 1 &&
      height <= 1 &&
      centreX >= 0 &&
      centreX <= 1 &&
      centreY >= 0 &&
      centreY <= 1;

  bool get awayFromEdges =>
      centreX - width / 2 > 0.015 &&
      centreX + width / 2 < 0.985 &&
      centreY - height / 2 > 0.015 &&
      centreY + height / 2 < 0.985;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PersonBox &&
          centreX == other.centreX &&
          centreY == other.centreY &&
          width == other.width &&
          height == other.height;

  @override
  int get hashCode => Object.hash(centreX, centreY, width, height);
}

class PersonDetection {
  const PersonDetection({
    required this.box,
    required this.confidence,
    this.distanceM,
  });

  final PersonBox box;
  final double confidence;
  final double? distanceM;
}

class FollowCommand {
  const FollowCommand({
    required this.left,
    required this.right,
    required this.action,
  });

  final double left;
  final double right;
  final String action;

  bool get isZero => left == 0 && right == 0;

  static const FollowCommand stopped = FollowCommand(
    left: 0,
    right: 0,
    action: 'stopped',
  );
}

/// Configurable follow options matching OpenBotNavKit FollowTestOptions,
/// extended with tiered [distanceMode] & [targetBoxHeight] for non-LiDAR devices.
/// Sonar protection is intentionally excluded.
class FollowOptions {
  const FollowOptions({
    this.confidenceFilter = false,
    this.requireSinglePerson = false,
    this.requireStableTarget = false,
    this.rejectEdgeBoxes = false,
    this.rejectTargetJump = false,
    this.strictDetectionTimeout = false,
    this.pulseTurns = false,
    this.pauseBeforeReversal = true,
    this.distanceMode = DistanceControlMode.visualScale,
    this.stopDistanceM = 1.0,
    this.targetBoxHeight = 0.55,
    this.heightDeadband = 0.15,
    this.mirrorSteering = false,
  });

  final bool confidenceFilter;
  final bool requireSinglePerson;
  final bool requireStableTarget;
  final bool rejectEdgeBoxes;
  final bool rejectTargetJump;
  final bool strictDetectionTimeout;
  final bool pulseTurns;
  final bool pauseBeforeReversal;
  final DistanceControlMode distanceMode;
  final double stopDistanceM;
  final double targetBoxHeight;
  final double heightDeadband;
  final bool mirrorSteering;

  bool get isValid =>
      stopDistanceM.isFinite &&
      stopDistanceM >= 0.5 &&
      stopDistanceM <= 2.0 &&
      targetBoxHeight.isFinite &&
      targetBoxHeight >= 0.20 &&
      targetBoxHeight <= 0.85 &&
      heightDeadband.isFinite &&
      heightDeadband >= 0.05 &&
      heightDeadband <= 0.40;

  List<String> get enabledNames => <String>[
    if (confidenceFilter) '置信度≥0.6',
    if (requireSinglePerson) '单目标',
    if (requireStableTarget) '3帧稳定',
    if (rejectEdgeBoxes) '四边',
    if (rejectTargetJump) '防跳变',
    if (strictDetectionTimeout) '0.35s超时',
    if (pulseTurns) '转向脉冲',
    if (pauseBeforeReversal) '反向等待',
    if (distanceMode == DistanceControlMode.lidarMetric) 'LiDAR停车',
    if (distanceMode == DistanceControlMode.visualScale) '框高保持',
  ];

  FollowOptions copyWith({
    bool? confidenceFilter,
    bool? requireSinglePerson,
    bool? requireStableTarget,
    bool? rejectEdgeBoxes,
    bool? rejectTargetJump,
    bool? strictDetectionTimeout,
    bool? pulseTurns,
    bool? pauseBeforeReversal,
    DistanceControlMode? distanceMode,
    double? stopDistanceM,
    double? targetBoxHeight,
    double? heightDeadband,
    bool? mirrorSteering,
  }) => FollowOptions(
    confidenceFilter: confidenceFilter ?? this.confidenceFilter,
    requireSinglePerson: requireSinglePerson ?? this.requireSinglePerson,
    requireStableTarget: requireStableTarget ?? this.requireStableTarget,
    rejectEdgeBoxes: rejectEdgeBoxes ?? this.rejectEdgeBoxes,
    rejectTargetJump: rejectTargetJump ?? this.rejectTargetJump,
    strictDetectionTimeout:
        strictDetectionTimeout ?? this.strictDetectionTimeout,
    pulseTurns: pulseTurns ?? this.pulseTurns,
    pauseBeforeReversal: pauseBeforeReversal ?? this.pauseBeforeReversal,
    distanceMode: distanceMode ?? this.distanceMode,
    stopDistanceM: (stopDistanceM ?? this.stopDistanceM).clamp(0.5, 2.0),
    targetBoxHeight: (targetBoxHeight ?? this.targetBoxHeight).clamp(0.20, 0.85),
    heightDeadband: (heightDeadband ?? this.heightDeadband).clamp(0.05, 0.40),
    mirrorSteering: mirrorSteering ?? this.mirrorSteering,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'confidenceFilter': confidenceFilter,
    'requireSinglePerson': requireSinglePerson,
    'requireStableTarget': requireStableTarget,
    'rejectEdgeBoxes': rejectEdgeBoxes,
    'rejectTargetJump': rejectTargetJump,
    'strictDetectionTimeout': strictDetectionTimeout,
    'pulseTurns': pulseTurns,
    'pauseBeforeReversal': pauseBeforeReversal,
    'distanceMode': distanceMode.wire,
    'stopDistanceM': stopDistanceM,
    'targetBoxHeight': targetBoxHeight,
    'heightDeadband': heightDeadband,
    'mirrorSteering': mirrorSteering,
  };

  String encode() => jsonEncode(toJson());

  static FollowOptions fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const FollowOptions();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const FollowOptions();
      return FollowOptions(
        confidenceFilter: decoded['confidenceFilter'] == true,
        requireSinglePerson: decoded['requireSinglePerson'] == true,
        requireStableTarget: decoded['requireStableTarget'] == true,
        rejectEdgeBoxes: decoded['rejectEdgeBoxes'] == true,
        rejectTargetJump: decoded['rejectTargetJump'] == true,
        strictDetectionTimeout: decoded['strictDetectionTimeout'] == true,
        pulseTurns: decoded['pulseTurns'] == true,
        pauseBeforeReversal: decoded['pauseBeforeReversal'] != false,
        distanceMode: DistanceControlMode.fromWire(
          decoded['distanceMode']?.toString(),
        ),
        stopDistanceM: ((decoded['stopDistanceM'] as num?)?.toDouble() ?? 1.0)
            .clamp(0.5, 2.0),
        targetBoxHeight:
            ((decoded['targetBoxHeight'] as num?)?.toDouble() ?? 0.55).clamp(
              0.20,
              0.85,
            ),
        heightDeadband: ((decoded['heightDeadband'] as num?)?.toDouble() ?? 0.15)
            .clamp(0.05, 0.40),
        mirrorSteering: decoded['mirrorSteering'] == true,
      );
    } catch (_) {
      return const FollowOptions();
    }
  }
}
