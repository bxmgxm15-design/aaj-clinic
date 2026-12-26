import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models.dart';
import '../store.dart';

class PatientCardScreen extends StatefulWidget {
  final ClinicStore store;
  final String patientId;
  const PatientCardScreen({super.key, required this.store, required this.patientId});

  @override
  State<PatientCardScreen> createState() => _PatientCardScreenState();
}

class _PatientCardScreenState extends State<PatientCardScreen> {
  bool multiSelect = false;
  final Set<int> selectedTeeth = {};

  Map<String, dynamic>? get _patient {
    final i = widget.store.patients.indexWhere((e) => e['id'] == widget.patientId);
    return i == -1 ? null : widget.store.patients[i];
  }

  List<String> _toothStatuses(Map<String, dynamic> toothData, List<dynamic> hist, int tooth) {
    final list = <String>[];
    final fromHist = hist
        .where((e) => (e is Map) && (e['tooth']?.toString() == tooth.toString()))
        .map((e) => (e['status'] ?? '').toString())
        .where((s) => s.isNotEmpty && s != 'healthy')
        .toList();
    if (fromHist.isNotEmpty) return fromHist;
    final raw = toothData['statuses'];
    if (raw is List) {
      for (final x in raw) {
        final s = x.toString();
        if (s.isNotEmpty && s != 'healthy') list.add(s);
      }
    }
    if (list.isEmpty) {
      final st = (toothData['status'] ?? '').toString();
      if (st.isNotEmpty && st != 'healthy') list.add(st);
    }
    return list;
  }

  void _syncToothFromHistory(Map<String, dynamic> p, int tooth) {
    final teeth = Map<String, dynamic>.from((p['teeth'] ?? {}) as Map);
    final hist = List<dynamic>.from((p['history'] ?? []) as List);
    final items = hist
        .where((e) => (e is Map) && (e['tooth']?.toString() == tooth.toString()))
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (items.isEmpty) {
      teeth.remove(tooth.toString());
    } else {
      final statuses = items
          .map((e) => (e['status'] ?? 'healthy').toString())
          .where((s) => s.isNotEmpty)
          .toList();
      final latest = items.first;
      teeth[tooth.toString()] = {
        'status': (latest['status'] ?? 'healthy').toString(),
        'statuses': statuses,
        'note': (latest['note'] ?? '').toString(),
        'date': (latest['date'] ?? '').toString(),
      };
    }
    p['teeth'] = teeth;
  }

  num _sumSelectedPrices(Set<String> keys) {
    num total = 0;
    for (final k in keys) {
      total += (widget.store.procPrices[k] ?? 0);
    }
    return total;
  }

  void _openToothEditor(List<int> targetTeeth) {
    final p = _patient;
    if (p == null || targetTeeth.isEmpty) return;
    final sortedTeeth = [...targetTeeth]..sort();
    final isBatch = sortedTeeth.length > 1;
    final allProcs = widget.store.allProcedures;
    final teethMap = Map<String, dynamic>.from((p['teeth'] ?? {}) as Map);
    final histAll = List<dynamic>.from((p['history'] ?? []) as List);
    final existingEntries = isBatch
        ? <Map<String, dynamic>>[]
        : histAll
            .where((e) => (e is Map) && (e['tooth']?.toString() == sortedTeeth.first.toString()))
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

    final selectedKeys = <String>{};
    final costCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool addIncome = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isBatch
                      ? 'تطبيق إجراءات على ${sortedTeeth.length} أسنان (${sortedTeeth.map((t) => '#$t').join('، ')})'
                      : 'السن #${sortedTeeth.first} — إضافة إجراء أو أكثر',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.obsidian),
                ),
                if (existingEntries.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('الإجراءات المسجّلة سابقاً على هذا السن:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: existingEntries.map((e) {
                      final sk = (e['status'] ?? '').toString();
                      final meta = allProcs.firstWhere((x) => x.key == sk, orElse: () => kBuiltInProcedures.first);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: meta.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: meta.stroke, width: 1),
                        ),
                        child: Text(
                          '${widget.store.procLabel(sk)} • ${e['date'] ?? ''}',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: meta.stroke),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  isBatch
                      ? 'اختر الإجراء (أو الإجراءات) لتطبيقه على جميع الأسنان المحددة:'
                      : 'اختر إجراءً واحداً أو عدة إجراءات:',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.obsidian),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: allProcs.map((proc) {
                    final active = selectedKeys.contains(proc.key);
                    return FilterChip(
                      label: Text(proc.label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? const Color(0xFFE7CE98) : AppColors.obsidian)),
                      selected: active,
                      selectedColor: AppColors.obsidian,
                      checkmarkColor: const Color(0xFFE7CE98),
                      backgroundColor: AppColors.ivory,
                      side: BorderSide(color: active ? AppColors.obsidian : AppColors.border),
                      onSelected: (val) {
                        setM(() {
                          if (val) {
                            selectedKeys.add(proc.key);
                          } else {
                            selectedKeys.remove(proc.key);
                          }
                          final totalSum = _sumSelectedPrices(selectedKeys) * sortedTeeth.length;
                          costCtrl.text = totalSum > 0 ? totalSum.toString() : '';
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: isBatch
                        ? 'التكلفة الإجمالية للـ ${sortedTeeth.length} أسنان (ل.س جديدة)'
                        : selectedKeys.length > 1
                            ? 'التكلفة الإجمالية للـ ${selectedKeys.length} إجراءات (ل.س جديدة)'
                            : 'التكلفة (ل.س جديدة)',
                    filled: true,
                    fillColor: AppColors.ivory,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: InputDecoration(
                    labelText: 'ملاحظة علاجية',
                    filled: true,
                    fillColor: AppColors.ivory,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                CheckboxListTile(
                  value: addIncome,
                  onChanged: (v) => setM(() => addIncome = v ?? true),
                  title: const Text('تسجيل المبلغ كمدفوع / وارد فوراً', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  contentPadding: EdgeInsets.zero,
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.obsidian,
                    foregroundColor: const Color(0xFFE7CE98),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: selectedKeys.isEmpty
                      ? null
                      : () async {
                          final totalCost = num.tryParse(costCtrl.text) ?? 0;
                          final date = DateTime.now().toIso8601String().substring(0, 10);
                          final note = noteCtrl.text.trim();
                          final keys = selectedKeys.toList();
                          final hist = List<dynamic>.from((p['history'] ?? []) as List);

                          final totalOps = sortedTeeth.length * keys.length;
                          final defaultPerToothSum = _sumSelectedPrices(selectedKeys);
                          final defaultGrandSum = defaultPerToothSum * sortedTeeth.length;
                          num assignedSum = 0;
                          int opIdx = 0;

                          for (final tooth in sortedTeeth) {
                            for (final k in keys) {
                              opIdx++;
                              num itemCost;
                              if (totalOps == 1) {
                                itemCost = totalCost;
                              } else if (opIdx == totalOps) {
                                itemCost = totalCost - assignedSum;
                              } else if (defaultGrandSum > 0) {
                                itemCost = ((totalCost * (widget.store.procPrices[k] ?? 0)) / defaultGrandSum).round();
                              } else {
                                itemCost = (totalCost / totalOps).round();
                              }
                              if (itemCost < 0) itemCost = 0;
                              assignedSum += itemCost;
                              hist.insert(0, {
                                'tooth': tooth,
                                'status': k,
                                'cost': itemCost,
                                'note': note,
                                'date': date,
                              });
                            }
                            final allForTooth = _toothStatuses(
                              Map<String, dynamic>.from((teethMap[tooth.toString()] ?? {}) as Map),
                              hist,
                              tooth,
                            );
                            teethMap[tooth.toString()] = {
                              'status': keys.last,
                              'statuses': allForTooth,
                              'note': note,
                              'date': date,
                            };
                          }

                          p['history'] = hist;
                          p['teeth'] = teethMap;
                          p['totalDue'] = ((p['totalDue'] ?? 0) as num) + totalCost;

                          if (totalCost > 0 && addIncome) {
                            p['paidAmount'] = ((p['paidAmount'] ?? 0) as num) + totalCost;
                            final label = keys.map((k) => widget.store.procLabel(k)).join(' + ');
                            final teethText = sortedTeeth.map((t) => '#$t').join('، ');
                            await widget.store.addTx('in', totalCost, '$label (أسنان: $teethText)', date, '${p['name']}');
                          }
                          await widget.store.savePatient(p);
                          if (mounted) {
                            setState(() {
                              selectedTeeth.clear();
                              multiSelect = false;
                            });
                            Navigator.pop(ctx);
                          }
                        },
                  child: Text(
                    selectedKeys.isEmpty
                        ? 'اختر إجراءً واحداً على الأقل'
                        : isBatch
                            ? 'حفظ على ${sortedTeeth.length} أسنان (${sortedTeeth.length * selectedKeys.length} عملية)'
                            : selectedKeys.length == 1
                                ? 'حفظ الإجراء'
                                : 'حفظ ${selectedKeys.length} إجراءات على السن #${sortedTeeth.first}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openEditHistory(Map<String, dynamic> p, int idx) {
    final hist = List<dynamic>.from((p['history'] ?? []) as List);
    final h = Map<String, dynamic>.from(hist[idx] as Map);
    final allProcs = widget.store.allProcedures;
    String status = (h['status'] ?? 'healthy').toString();
    final costCtrl = TextEditingController(text: (h['cost'] ?? 0).toString());
    final noteCtrl = TextEditingController(text: (h['note'] ?? '').toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل الإجراء والتسعيرة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: allProcs.any((e) => e.key == status) ? status : allProcs.first.key,
              items: allProcs.map((e) => DropdownMenuItem(value: e.key, child: Text(e.label))).toList(),
              onChanged: (v) {
                if (v != null) status = v;
              },
            ),
            TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'التكلفة (ل.س جديدة)')),
            TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'ملاحظة')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              final oldCost = (h['cost'] ?? 0) as num;
              final newCost = num.tryParse(costCtrl.text) ?? 0;
              final toothNum = int.tryParse((h['tooth'] ?? '').toString()) ?? 0;
              h['status'] = status;
              h['cost'] = newCost;
              h['note'] = noteCtrl.text.trim();
              hist[idx] = h;
              p['history'] = hist;
              if (toothNum > 0) _syncToothFromHistory(p, toothNum);
              final newDue = ((p['totalDue'] ?? 0) as num) - oldCost + newCost;
              p['totalDue'] = newDue < 0 ? 0 : newDue;
              await widget.store.savePatient(p);
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _openPaymentDialog(Map<String, dynamic> p) {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تسجيل دفعة — ${p['name']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المبلغ (ل.س جديدة)')),
            TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              final amt = num.tryParse(amtCtrl.text) ?? 0;
              if (amt > 0) await widget.store.recordPayment(p['id'], amt, noteCtrl.text.trim());
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ الدفعة'),
          ),
        ],
      ),
    );
  }

  Widget _buildArch(List<int> nums, Map<String, dynamic> teeth, List<dynamic> hist) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: nums.map((n) {
        final tData = teeth[n.toString()] is Map ? Map<String, dynamic>.from(teeth[n.toString()] as Map) : <String, dynamic>{};
        final sts = _toothStatuses(tData, hist, n);
        final stKey = sts.isNotEmpty ? sts.first : (tData['status'] ?? 'healthy').toString();
        final meta = widget.store.allProcedures.firstWhere(
          (e) => e.key == stKey,
          orElse: () => kBuiltInProcedures.first,
        );
        final isSel = selectedTeeth.contains(n);
        return InkWell(
          onTap: () {
            if (multiSelect) {
              setState(() {
                if (isSel) {
                  selectedTeeth.remove(n);
                } else {
                  selectedTeeth.add(n);
                }
              });
            } else {
              _openToothEditor([n]);
            }
          },
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 38,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSel ? AppColors.obsidian : meta.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSel ? AppColors.gold : meta.stroke,
                    width: isSel ? 2.2 : 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(isSel ? '✓' : '🦷', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: isSel ? const Color(0xFFE7CE98) : null)),
                    Text('$n', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: isSel ? const Color(0xFFE7CE98) : meta.stroke)),
                  ],
                ),
              ),
              if (sts.length > 1 && !isSel)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.obsidian,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: const Color(0xFFE7CE98), width: 1),
                    ),
                    child: Text(
                      '${sts.length}',
                      style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w900, color: Color(0xFFE7CE98)),
                    ),
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (_, __) {
        final p = _patient;
        if (p == null) {
          return Scaffold(appBar: AppBar(title: const Text('بطاقة المريض')), body: const Center(child: Text('المريض غير موجود')));
        }
        final tot = (p['totalDue'] ?? 0) as num;
        final paid = (p['paidAmount'] ?? 0) as num;
        final rem = (tot - paid) > 0 ? (tot - paid) : 0;
        final teeth = Map<String, dynamic>.from((p['teeth'] ?? {}) as Map);
        final hist = List<dynamic>.from((p['history'] ?? []) as List);

        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.obsidian,
            foregroundColor: const Color(0xFFE7CE98),
            title: Text(p['name'].toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            actions: [
              IconButton(
                icon: const Icon(Icons.chat),
                onPressed: () => launchUrl(Uri.parse(waUrl(p['phone'].toString(), 'مرحباً ${p['name']}')), mode: LaunchMode.externalApplication),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  _kpi('المستحق', '${fmtNum(tot)} ل.س', AppColors.obsidian),
                  const SizedBox(width: 8),
                  _kpi('المدفوع', '${fmtNum(paid)} ل.س', AppColors.emerald),
                  const SizedBox(width: 8),
                  _kpi('المتبقي', '${fmtNum(rem)} ل.س', rem > 0 ? AppColors.rose : AppColors.emerald),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white),
                      icon: const Icon(Icons.payments, size: 18),
                      label: const Text('تسجيل دفعة', style: TextStyle(fontWeight: FontWeight.w900)),
                      onPressed: () => _openPaymentDialog(p),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.goldSoft, foregroundColor: AppColors.goldText),
                      icon: const Icon(Icons.medication, size: 18),
                      label: const Text('وصفة واتساب', style: TextStyle(fontWeight: FontWeight.w900)),
                      onPressed: () => launchUrl(
                        Uri.parse(waUrl(p['phone'].toString(), 'وصفة طبية من ${widget.store.currentDoc?['clinic'] ?? 'عيادة عَاج'}\nالمريض: ${p['name']}\n')),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('المخطط السني (1 ← 32)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
                        FilterChip(
                          label: Text(
                            multiSelect ? 'إلغاء التحديد المتعدد' : 'تحديد عدة أسنان',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: multiSelect ? const Color(0xFFE7CE98) : AppColors.obsidian),
                          ),
                          selected: multiSelect,
                          selectedColor: AppColors.obsidian,
                          checkmarkColor: const Color(0xFFE7CE98),
                          backgroundColor: AppColors.ivory,
                          visualDensity: VisualDensity.compact,
                          onSelected: (v) {
                            setState(() {
                              multiSelect = v;
                              if (!v) selectedTeeth.clear();
                            });
                          },
                        ),
                      ],
                    ),
                    if (multiSelect) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        alignment: WrapAlignment.center,
                        children: [
                          ActionChip(
                            label: const Text('الفك العلوي', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => selectedTeeth.addAll(List.generate(16, (i) => i + 1))),
                          ),
                          ActionChip(
                            label: const Text('الفك السفلي', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => selectedTeeth.addAll(List.generate(16, (i) => i + 17))),
                          ),
                          ActionChip(
                            label: const Text('مسح التحديد', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => selectedTeeth.clear()),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    const Text('الفك العلوي (1 ← 16)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.muted)),
                    const SizedBox(height: 6),
                    _buildArch(List.generate(16, (i) => i + 1), teeth, hist),
                    const Divider(height: 20),
                    _buildArch(List.generate(16, (i) => 32 - i), teeth, hist),
                    const SizedBox(height: 6),
                    const Text('الفك السفلي (32 ← 17)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.muted)),
                    if (multiSelect && selectedTeeth.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.obsidian,
                            foregroundColor: const Color(0xFFE7CE98),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(Icons.playlist_add_check, size: 18),
                          label: Text(
                            'تطبيق إجراء على ${selectedTeeth.length} أسنان محددة',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                          ),
                          onPressed: () => _openToothEditor(selectedTeeth.toList()),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('سجل الإجراءات العلاجية', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
              const SizedBox(height: 6),
              if (hist.isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('اضغط على أي سن أعلاه أو فعّل التحديد المتعدد لتسجيل إجراء.', textAlign: TextAlign.center))),
              ...List.generate(hist.length, (i) {
                final h = Map<String, dynamic>.from(hist[i] as Map);
                return Card(
                  color: AppColors.card,
                  child: ListTile(
                    title: Text('السن #${h['tooth']} — ${widget.store.procLabel((h['status'] ?? '').toString())}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                    subtitle: Text('${h['date'] ?? ''}${(h['note'] ?? '').toString().isNotEmpty ? ' • ${h['note']}' : ''}', style: const TextStyle(fontSize: 11)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${fmtNum((h['cost'] ?? 0) as num)} ل.س', style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.emerald, fontSize: 11)),
                        IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _openEditHistory(p, i)),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.rose),
                          onPressed: () async {
                            final oldCost = (h['cost'] ?? 0) as num;
                            final toothNum = int.tryParse((h['tooth'] ?? '').toString()) ?? 0;
                            hist.removeAt(i);
                            p['history'] = hist;
                            if (toothNum > 0) _syncToothFromHistory(p, toothNum);
                            final due = ((p['totalDue'] ?? 0) as num) - oldCost;
                            p['totalDue'] = due < 0 ? 0 : due;
                            await widget.store.savePatient(p);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _kpi(String label, String val, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
          child: Column(
            children: [
              Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.muted)),
              const SizedBox(height: 3),
              Text(val, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: color)),
            ],
          ),
        ),
      );
}
