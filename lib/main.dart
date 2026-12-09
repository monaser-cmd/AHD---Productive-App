import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const AhdApp());

abstract final class Palette {
  static const background = Color(0xFF090812);
  static const surface = Color(0xFF151322);
  static const surfaceRaised = Color(0xFF1D1930);
  static const line = Color(0xFF332B49);
  static const violet = Color(0xFF9B7BFF);
  static const violetBright = Color(0xFFC2AEFF);
  static const gold = Color(0xFFF0C477);
  static const text = Color(0xFFF4F0FF);
  static const muted = Color(0xFFA9A1BB);
  static const green = Color(0xFF79D6B0);
  static const red = Color(0xFFFF8294);
}

class AhdApp extends StatelessWidget {
  const AhdApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: Palette.violet,
      brightness: Brightness.dark,
      surface: Palette.surface,
    );
    return MaterialApp(
      title: 'عهد | AHD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Palette.background,
        colorScheme: scheme,
        fontFamily: 'Roboto',
        dividerColor: Palette.line,
        cardTheme: CardThemeData(
          color: Palette.surface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Palette.line, width: 0.8),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Palette.background,
          labelStyle: const TextStyle(color: Palette.muted),
          hintStyle: const TextStyle(color: Palette.muted),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Palette.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Palette.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Palette.violet, width: 1.4),
          ),
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: DashboardPage(),
      ),
    );
  }
}

class MonthlyGoal {
  MonthlyGoal({
    required this.id,
    required this.title,
    required this.category,
    required this.target,
    required this.current,
    required this.unit,
    this.note = '',
  });

  final String id;
  String title;
  String category;
  double target;
  double current;
  String unit;
  String note;

  double get progress => target <= 0 ? 0 : (current / target).clamp(0.0, 1.0).toDouble();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'target': target,
        'current': current,
        'unit': unit,
        'note': note,
      };

  factory MonthlyGoal.fromJson(Map<String, dynamic> json) {
    final target = _asDouble(json['target'], fallback: 1);
    return MonthlyGoal(
      id: json['id']?.toString() ?? _newId(),
      title: json['title']?.toString() ?? 'هدف بدون اسم',
      category: json['category']?.toString() ?? 'شخصي',
      target: target > 0 ? target : 1,
      current: _asDouble(json['current']),
      unit: json['unit']?.toString() ?? '',
      note: json['note']?.toString() ?? '',
    );
  }
}

class DailyAction {
  DailyAction({required this.id, required this.title});
  final String id;
  String title;

  Map<String, dynamic> toJson() => {'id': id, 'title': title};
  factory DailyAction.fromJson(Map<String, dynamic> json) => DailyAction(
        id: json['id']?.toString() ?? _newId(),
        title: json['title']?.toString() ?? '',
      );
}

double _asDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  return double.tryParse(_normalizeDigits(value?.toString() ?? '')) ?? fallback;
}

String _normalizeDigits(String value) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  var result = value;
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll(eastern[i], '$i').replaceAll(persian[i], '$i');
  }
  return result;
}

String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${DateTime.now().millisecondsSinceEpoch}';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static const _goalsPrefix = 'ahd_goals_';
  static const _actionsKey = 'ahd_daily_actions_v2';
  static const _checksPrefix = 'ahd_checks_';

  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late final String _todayKey = _dateKey(DateTime.now());
  final List<MonthlyGoal> _goals = [];
  final List<DailyAction> _actions = [];
  final Set<String> _completedActionIds = {};
  bool _loading = true;
  bool _switchingMonth = false;
  String? _storageError;

  String get _monthKey => '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
  String get _monthLabel => '${_monthName(_month.month)} ${_month.year}';
  int get _completedCount => _completedActionIds.length;
  double get _overallProgress => _goals.isEmpty
      ? 0
      : _goals.map((goal) => goal.progress).reduce((a, b) => a + b) / _goals.length;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _monthName(int month) => const [
        'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
        'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
      ][month - 1];

  String _goalsKey(DateTime month) =>
      '$_goalsPrefix${month.year}-${month.month.toString().padLeft(2, '0')}';

  Future<void> _loadInitialData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _readGoals(prefs.getString(_goalsKey(_month)));
      _readActions(prefs.getString(_actionsKey));
      _readChecks(prefs.getString('$_checksPrefix$_todayKey'));
    } catch (_) {
      _storageError = 'تعذر تحميل بعض البيانات المحفوظة.';
    }
    if (mounted) setState(() => _loading = false);
  }

  void _readGoals(String? raw) {
    _goals.clear();
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _goals.addAll(decoded.whereType<Map>().map(
              (item) => MonthlyGoal.fromJson(Map<String, dynamic>.from(item)),
            ));
      }
    } catch (_) {
      _storageError = 'تعذر قراءة أهداف هذا الشهر. يمكنك إضافة أهداف جديدة.';
    }
  }

  void _readActions(String? raw) {
    _actions.clear();
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _actions.addAll(decoded.whereType<Map>().map(
              (item) => DailyAction.fromJson(Map<String, dynamic>.from(item)),
            ));
      }
    } catch (_) {
      _storageError = 'تعذر قراءة قائمة المهام اليومية.';
    }
  }

  void _readChecks(String? raw) {
    _completedActionIds.clear();
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _completedActionIds.addAll(decoded.map((value) => value.toString()));
      }
    } catch (_) {
      _storageError = 'تعذر قراءة إنجازات اليوم.';
    }
  }

  Future<void> _saveGoals() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _goalsKey(_month),
      jsonEncode(_goals.map((goal) => goal.toJson()).toList()),
    );
  }

  Future<void> _saveActions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _actionsKey,
      jsonEncode(_actions.map((action) => action.toJson()).toList()),
    );
  }

  Future<void> _saveChecks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_checksPrefix$_todayKey',
      jsonEncode(_completedActionIds.toList()),
    );
  }

  Future<void> _changeMonth(int offset) async {
    if (_switchingMonth) return;
    final next = DateTime(_month.year, _month.month + offset);
    setState(() => _switchingMonth = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      _readGoals(prefs.getString(_goalsKey(next)));
      if (!mounted) return;
      setState(() {
        _month = next;
        _switchingMonth = false;
      });
    } catch (_) {
      if (mounted) setState(() => _switchingMonth = false);
      _showMessage('تعذر فتح الشهر المطلوب.');
    }
  }

  Future<void> _copyPreviousMonthGoals() async {
    if (_goals.isNotEmpty) return;
    final previous = DateTime(_month.year, _month.month - 1);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_goalsKey(previous));
    if (!mounted) return;
    if (raw == null || raw.isEmpty) {
      _showMessage('لا توجد أهداف محفوظة للشهر السابق.');
      return;
    }
    try {
      final decoded = jsonDecode(raw) as List;
      final copied = decoded
          .whereType<Map>()
          .map((item) => MonthlyGoal.fromJson(Map<String, dynamic>.from(item)))
          .map((goal) => MonthlyGoal(
                id: _newId(),
                title: goal.title,
                category: goal.category,
                target: goal.target,
                current: 0,
                unit: goal.unit,
                note: goal.note,
              ))
          .toList();
      setState(() => _goals.addAll(copied));
      await _saveGoals();
      _showMessage('تم نسخ الأهداف دون نقل إنجازات الشهر السابق.');
    } catch (_) {
      _showMessage('تعذر نسخ أهداف الشهر السابق.');
    }
  }

  Future<void> _showGoalEditor({MonthlyGoal? goal}) async {
    final formKey = GlobalKey<FormState>();
    final title = TextEditingController(text: goal?.title ?? '');
    final category = TextEditingController(text: goal?.category ?? 'شخصي');
    final target = TextEditingController(text: goal?.target.toString() ?? '');
    final current = TextEditingController(text: goal?.current.toString() ?? '0');
    final unit = TextEditingController(text: goal?.unit ?? '');
    final note = TextEditingController(text: goal?.note ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Palette.surfaceRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: Palette.line),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          MediaQuery.of(sheetContext).viewInsets.bottom + 22,
        ),
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Palette.line,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  goal == null ? 'هدف جديد' : 'تعديل الهدف',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                const Text('اكتب نتيجة قابلة للقياس وحدد وحدة واضحة.',
                    style: TextStyle(color: Palette.muted, fontSize: 13)),
                const SizedBox(height: 18),
                _editorField(title, 'اسم الهدف', requiredField: true, maxLength: 70),
                const SizedBox(height: 11),
                _editorField(category, 'المجال', maxLength: 35),
                const SizedBox(height: 11),
                LayoutBuilder(builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 360;
                  if (narrow) {
                    return Column(children: [
                      _editorField(target, 'المستهدف', numeric: true, requiredField: true),
                      const SizedBox(height: 10),
                      _editorField(current, 'المنجز حالياً', numeric: true),
                    ]);
                  }
                  return Row(children: [
                    Expanded(child: _editorField(target, 'المستهدف', numeric: true, requiredField: true)),
                    const SizedBox(width: 10),
                    Expanded(child: _editorField(current, 'المنجز حالياً', numeric: true)),
                  ]);
                }),
                const SizedBox(height: 11),
                _editorField(unit, 'وحدة القياس (صفحة، عميل، ساعة...)', maxLength: 24),
                const SizedBox(height: 11),
                _editorField(note, 'ملاحظة اختيارية', maxLength: 180, maxLines: 2),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Palette.violet,
                    foregroundColor: Palette.background,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    final targetValue = double.parse(_normalizeDigits(target.text.trim()));
                    final currentValue = double.tryParse(_normalizeDigits(current.text.trim())) ?? 0;
                    if (currentValue < 0) {
                      _showMessage('المنجز لا يمكن أن يكون رقماً سالباً.');
                      return;
                    }
                    final result = goal ?? MonthlyGoal(
                      id: _newId(),
                      title: '',
                      category: '',
                      target: 1,
                      current: 0,
                      unit: '',
                    );
                    result.title = title.text.trim();
                    result.category = category.text.trim().isEmpty ? 'شخصي' : category.text.trim();
                    result.target = targetValue;
                    result.current = currentValue;
                    result.unit = unit.text.trim();
                    result.note = note.text.trim();
                    if (goal == null) _goals.add(result);
                    Navigator.of(sheetContext).pop(true);
                  },
                  child: const Text('حفظ الهدف', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    title.dispose();
    category.dispose();
    target.dispose();
    current.dispose();
    unit.dispose();
    note.dispose();

    if (saved == true) {
      await _saveGoals();
      if (mounted) setState(() {});
    }
  }

  Widget _editorField(
    TextEditingController controller,
    String label, {
    bool numeric = false,
    bool requiredField = false,
    int maxLength = 100,
    int maxLines = 1,
  }) => TextFormField(
        controller: controller,
        maxLength: maxLength,
        maxLines: maxLines,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true, signed: false)
            : TextInputType.text,
        inputFormatters: numeric
            ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.]'))]
            : null,
        validator: (value) {
          final text = value?.trim() ?? '';
          if (requiredField && text.isEmpty) return 'هذا الحقل مطلوب';
          if (numeric && text.isNotEmpty) {
            final parsed = double.tryParse(_normalizeDigits(text));
            if (parsed == null || (requiredField && parsed <= 0)) {
              return requiredField ? 'أدخل رقماً أكبر من صفر' : 'أدخل رقماً صحيحاً';
            }
          }
          return null;
        },
        decoration: InputDecoration(labelText: label, counterText: ''),
      );

  Future<void> _adjustGoal(MonthlyGoal goal, double delta) async {
    setState(() => goal.current = (goal.current + delta).clamp(0.0, 999999999.0));
    await _saveGoals();
  }

  Future<void> _deleteGoal(MonthlyGoal goal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Palette.surfaceRaised,
        title: const Text('حذف الهدف؟'),
        content: Text('سيُحذف "${goal.title}" من ${_monthLabel} فقط.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.red, foregroundColor: Palette.background),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() => _goals.remove(goal));
      await _saveGoals();
    }
  }

  Future<void> _showActionEditor({DailyAction? action}) async {
    final controller = TextEditingController(text: action?.title ?? '');
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Palette.surfaceRaised,
        title: Text(action == null ? 'إضافة مهمة يومية' : 'تعديل المهمة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 70,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'مثال: إنهاء عرض السعر'),
          onSubmitted: (_) => Navigator.pop(dialogContext, true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (result == true && controller.text.trim().isNotEmpty) {
      setState(() {
        if (action == null) {
          _actions.add(DailyAction(id: _newId(), title: controller.text.trim()));
        } else {
          action.title = controller.text.trim();
        }
      });
      await _saveActions();
    }
    controller.dispose();
  }

  Future<void> _deleteAction(DailyAction action) async {
    setState(() {
      _actions.remove(action);
      _completedActionIds.remove(action.id);
    });
    await _saveActions();
    await _saveChecks();
  }

  Future<void> _toggleAction(DailyAction action, bool? value) async {
    setState(() {
      if (value == true) {
        _completedActionIds.add(action.id);
      } else {
        _completedActionIds.remove(action.id);
      }
    });
    await _saveChecks();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Palette.surfaceRaised,
      ));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: Palette.violet)));
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Palette.background,
        titleSpacing: 20,
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_awesome, color: Palette.gold, size: 21),
          SizedBox(width: 9),
          Text('عَهْد', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        ]),
        actions: [
          IconButton(
            tooltip: 'إضافة هدف',
            onPressed: () => _showGoalEditor(),
            icon: const Icon(Icons.add_circle_outline, color: Palette.violetBright),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showGoalEditor(),
        backgroundColor: Palette.violet,
        foregroundColor: Palette.background,
        icon: const Icon(Icons.add),
        label: const Text('هدف جديد', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                if (_storageError != null) ...[
                  _notice(_storageError!),
                  const SizedBox(height: 12),
                ],
                _hero(),
                const SizedBox(height: 17),
                _monthSelector(),
                const SizedBox(height: 24),
                _sectionHeading('أهداف الشهر', 'النتائج التي اخترت أن تلتزم بها'),
                const SizedBox(height: 11),
                if (_switchingMonth)
                  const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(child: CircularProgressIndicator(color: Palette.violet)),
                  )
                else if (_goals.isEmpty)
                  _emptyGoals()
                else
                  _goalsLayout(),
                const SizedBox(height: 25),
                _sectionHeading('قائمة اليوم', 'أضف مهامك بنفسك؛ لا توجد قائمة مفروضة عليك'),
                const SizedBox(height: 11),
                _dailyActionsCard(),
                const SizedBox(height: 18),
                _closingNote(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _notice(String message) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Palette.surfaceRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Palette.gold.withOpacity(.45)),
        ),
        child: Text(message, style: const TextStyle(color: Palette.gold, fontSize: 12)),
      );

  Widget _hero() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF29203F), Color(0xFF151222), Color(0xFF100E1B)],
          ),
          border: Border.all(color: Palette.violet.withOpacity(.38)),
          boxShadow: [BoxShadow(color: Palette.violet.withOpacity(.08), blurRadius: 28, offset: const Offset(0, 12))],
        ),
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 350;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.bolt, color: Palette.gold, size: 18),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text('DISCIPLINE OVER MOOD',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Palette.gold, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(.06), borderRadius: BorderRadius.circular(30)),
                  child: const Text('01 / EXECUTE', style: TextStyle(color: Palette.violetBright, fontSize: 9, fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 19),
              Text(
                'كلام أقل.\nتنفيذ أكثر.',
                style: TextStyle(color: Palette.text, fontSize: compact ? 29 : 34, height: 1.13, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const Text(
                'لا تقِس يومك بما نويت فعله؛ قِسه بما أنجزته.',
                style: TextStyle(color: Palette.muted, height: 1.5, fontSize: 12),
              ),
              const SizedBox(height: 21),
              Row(children: [
                Expanded(child: _heroMetric('متوسط الأهداف', '${(_overallProgress * 100).round()}%')),
                Container(width: 1, height: 37, color: Palette.line),
                Expanded(child: _heroMetric('إنجاز اليوم', '$_completedCount/${_actions.length}')),
                SizedBox(
                  width: compact ? 54 : 62,
                  height: compact ? 54 : 62,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: _overallProgress,
                        strokeWidth: 5,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Colors.white.withOpacity(.09),
                        valueColor: const AlwaysStoppedAnimation(Palette.gold),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('${(_overallProgress * 100).round()}%',
                          style: const TextStyle(color: Palette.text, fontWeight: FontWeight.w900, fontSize: 12)),
                    ),
                  ]),
                ),
              ]),
            ],
          );
        }),
      );

  Widget _heroMetric(String label, String value) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Palette.muted, fontSize: 10)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: const TextStyle(color: Palette.text, fontSize: 22, fontWeight: FontWeight.w900)),
          ),
        ]),
      );

  Widget _monthSelector() => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          child: Row(children: [
            IconButton(
              tooltip: 'الشهر السابق',
              onPressed: _switchingMonth ? null : () => _changeMonth(-1),
              icon: const Icon(Icons.chevron_right),
            ),
            Expanded(
              child: Column(children: [
                Text(_monthLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 3),
                const Text('مساحة مستقلة لكل شهر', style: TextStyle(color: Palette.muted, fontSize: 10)),
              ]),
            ),
            IconButton(
              tooltip: 'الشهر التالي',
              onPressed: _switchingMonth ? null : () => _changeMonth(1),
              icon: const Icon(Icons.chevron_left),
            ),
          ]),
        ),
      );

  Widget _sectionHeading(String title, String subtitle) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(width: 3, height: 31, decoration: BoxDecoration(color: Palette.violet, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Palette.text, fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Palette.muted, fontSize: 10)),
          ])),
        ],
      );

  Widget _goalsLayout() => LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(children: _goals.map((goal) => Padding(
            padding: const EdgeInsets.only(bottom: 10), child: _goalCard(goal),
          )).toList());
        }
        final cardWidth = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: _goals.map((goal) => SizedBox(
            width: cardWidth,
            child: _goalCard(goal),
          )).toList(),
        );
      });

  Widget _goalCard(MonthlyGoal goal) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: Palette.violet.withOpacity(.12), borderRadius: BorderRadius.circular(11)),
                  child: const Icon(Icons.flag_outlined, color: Palette.violetBright, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(goal.category, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Palette.violetBright, fontSize: 10, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(goal.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Palette.text, fontSize: 14, height: 1.3, fontWeight: FontWeight.w800)),
                ])),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: const Icon(Icons.more_horiz, color: Palette.muted),
                  onSelected: (value) {
                    if (value == 'edit') _showGoalEditor(goal: goal);
                    if (value == 'delete') _deleteGoal(goal);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('تعديل')),
                    PopupMenuItem(value: 'delete', child: Text('حذف')),
                  ],
                ),
              ]),
              if (goal.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(goal.note, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Palette.muted, fontSize: 10, height: 1.35)),
              ],
              const SizedBox(height: 13),
              Row(children: [
                Expanded(child: Text(
                  '${_formatNumber(goal.current)} / ${_formatNumber(goal.target)}${goal.unit.isEmpty ? '' : ' ${goal.unit}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Palette.text, fontSize: 12, fontWeight: FontWeight.w800),
                )),
                const SizedBox(width: 8),
                Text('${(goal.progress * 100).round()}%',
                    style: const TextStyle(color: Palette.gold, fontSize: 12, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: goal.progress,
                  minHeight: 6,
                  backgroundColor: Colors.white.withOpacity(.07),
                  valueColor: const AlwaysStoppedAnimation(Palette.violet),
                ),
              ),
              const SizedBox(height: 13),
              Row(children: [
                _smallIconButton(Icons.remove, 'تقليل الإنجاز', () => _adjustGoal(goal, -1)),
                const SizedBox(width: 7),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Palette.violet.withOpacity(.18),
                      foregroundColor: Palette.violetBright,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _adjustGoal(goal, 1),
                    icon: const Icon(Icons.add, size: 17),
                    label: const FittedBox(fit: BoxFit.scaleDown, child: Text('تسجيل إنجاز', maxLines: 1)),
                  ),
                ),
                const SizedBox(width: 7),
                _smallIconButton(Icons.edit_outlined, 'تعديل الهدف', () => _showGoalEditor(goal: goal)),
              ]),
            ],
          ),
        ),
      );

  Widget _smallIconButton(IconData icon, String tooltip, VoidCallback onPressed) => SizedBox(
        width: 40,
        height: 40,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withOpacity(.045),
            foregroundColor: Palette.muted,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: Icon(icon, size: 17),
        ),
      );

  Widget _emptyGoals() => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Palette.violet.withOpacity(.12),
                border: Border.all(color: Palette.violet.withOpacity(.35)),
              ),
              child: const Icon(Icons.flag_outlined, color: Palette.violetBright, size: 26),
            ),
            const SizedBox(height: 13),
            const Text('هذا الشهر يبدأ من هنا', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text(
              'لا توجد أهداف افتراضية أو أرقام وهمية. أضف هدفاً حقيقياً تقدر تتابع تقدمه.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Palette.muted, fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 16),
            Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => _showGoalEditor(),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('إنشاء أول هدف'),
              ),
              TextButton.icon(
                onPressed: _copyPreviousMonthGoals,
                icon: const Icon(Icons.copy_all_outlined, size: 17),
                label: const Text('نسخ أهداف الشهر السابق'),
              ),
            ]),
          ]),
        ),
      );

  Widget _dailyActionsCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text('$_completedCount من ${_actions.length} مكتملة',
                  style: const TextStyle(color: Palette.muted, fontSize: 11, fontWeight: FontWeight.w700))),
              TextButton.icon(
                onPressed: _showActionEditor,
                icon: const Icon(Icons.add, size: 17),
                label: const Text('إضافة مهمة'),
              ),
            ]),
            if (_actions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
                child: Column(children: [
                  const Icon(Icons.checklist_rounded, color: Palette.violetBright, size: 30),
                  const SizedBox(height: 8),
                  const Text('قائمتك اليومية فارغة', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('أضف ما تريد الالتزام به اليوم.',
                      style: TextStyle(color: Palette.muted, fontSize: 11)),
                  const SizedBox(height: 9),
                  OutlinedButton.icon(onPressed: _showActionEditor, icon: const Icon(Icons.add), label: const Text('أضف أول مهمة')),
                ]),
              )
            else
              ..._actions.map((action) {
                final checked = _completedActionIds.contains(action.id);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Checkbox(
                      value: checked,
                      activeColor: Palette.violet,
                      checkColor: Palette.background,
                      side: const BorderSide(color: Palette.muted),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                      onChanged: (value) => _toggleAction(action, value),
                    ),
                    Expanded(
                      child: Text(
                        action.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: checked ? Palette.muted : Palette.text,
                          fontSize: 12,
                          height: 1.35,
                          decoration: checked ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.more_vert, size: 18, color: Palette.muted),
                      onSelected: (value) {
                        if (value == 'edit') _showActionEditor(action: action);
                        if (value == 'delete') _deleteAction(action);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('تعديل')),
                        PopupMenuItem(value: 'delete', child: Text('حذف')),
                      ],
                    ),
                  ]),
                );
              }),
            if (_actions.isNotEmpty) ...[
              const Divider(height: 18),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () async {
                    setState(() => _completedActionIds.clear());
                    await _saveChecks();
                  },
                  icon: const Icon(Icons.restart_alt, size: 17),
                  label: const Text('إلغاء علامات إنجاز اليوم'),
                ),
              ),
            ],
          ]),
        ),
      );

  Widget _closingNote() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Palette.line),
        ),
        child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.auto_awesome, color: Palette.gold, size: 19),
          SizedBox(width: 10),
          Expanded(child: Text(
            'الانضباط ليس أن تنجز كل شيء؛ بل أن تعود إلى ما يهم، حتى بعد يوم لم يسر كما أردت.',
            style: TextStyle(color: Palette.muted, fontSize: 11, height: 1.55),
          )),
        ]),
      );

  String _formatNumber(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);
}
