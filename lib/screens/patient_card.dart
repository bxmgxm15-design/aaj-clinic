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
  int? selectedTooth;

  Map<String, dynamic>? get _patient {
    final i = widget.store.patients.indexWhere((e) => e['id'] == widget.patientId);
    return i == -1 ? null : widget.store.patients[i];
  }

  void _openToothEditor(int tooth) {
    final p = _patient;
    if (p == null) return;
    final allProcs = widget.store.allProcedures;
    String procKey = ((p['teeth']?[tooth.toString()]?['status']) ?? 'healthy').toString();
    if (!allProcs.any((e) => e.key == procKey)) procKey = allProcs.first.key;
    final costCtrl = TextEditingController(text: (widget.store.procPrices[procKey] ?? '').toString());
    final noteCtrl = TextEditingController(text: (p['teeth']?[tooth.toString()]?['note'] ?? '').toString());
    bool addIncome = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('السن #$tooth — إضافة إجراء', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: procKey,
                decoration: InputDecoration(labelText: 'الإجراء العلاجي', filled: true, fillColor: AppColors.ivory, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                items: allProcs.map((e) => DropdownMenuItem(value: e.key, child: Text(e.label))).toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setM(() {
                    procKey = v;
                    costCtrl.text = (widget.store.procPrices[v] ?? '').toString();
                  });
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: costCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: 'التكلفة (ل.س جديدة)', filled: true, fillColor: AppColors.ivory, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: InputDecoration(labelText: 'ملاحظة علاجية', filled: true, fillColor: AppColors.ivory, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              ),
              CheckboxListTile(
                value: addIncome,
                onChanged: (v) => setM(() => addIncome = v ?? true),
                title: const Text('تسجيل المبلغ كمدفوع / وارد فوراً', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                contentPadding: EdgeInsets.zero,
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98), padding: const EdgeInsets.symmetric(vertical: 13)),
                onPressed: () async {
                  final cost = num.tryParse(costCtrl.text) ?? 0;
                  final date = DateTime.now().toIso8601String().substring(0, 10);
                  final teeth = Map<String, dynamic>.from((p['teeth'] ?? {}) as Map);
                  teeth[tooth.toString()] = {'status': procKey, 'note': noteCtrl.text.trim(), 'date': date};
                  final hist = List<dynamic>.from((p['history'] ?? []) as List);
                  hist.insert(0, {'tooth': tooth, 'status': procKey, 'cost': cost, 'note': noteCtrl.text.trim(), 'date': date});
                  p['teeth'] = teeth;
                  p['history'] = hist;
                  p['totalDue'] = ((p['totalDue'] ?? 0) as num) + cost;
                  if (cost > 0 && addIncome) {
                    p['paidAmount'] = ((p['paidAmount'] ?? 0) as num) + cost;
                    await widget.store.addTx('in', cost, '${widget.store.procLabel(procKey)} (سن #$tooth)', date, '${p['name']}');
                  }
                  await widget.store.savePatient(p);
                  if (mounted) Navigator.pop(ctx);
                },
                child: const Text('حفظ الإجراء', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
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
              h['status'] = status;
              h['cost'] = newCost;
              h['note'] = noteCtrl.text.trim();
              hist[idx] = h;
              p['history'] = hist;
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

  Widget _buildArch(List<int> nums, Map<String, dynamic> teeth) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: nums.map((n) {
        final stKey = (teeth[n.toString()]?['status'] ?? 'healthy').toString();
        final meta = widget.store.allProcedures.firstWhere(
          (e) => e.key == stKey,
          orElse: () => kBuiltInProcedures.first,
        );
        return InkWell(
          onTap: () => _openToothEditor(n),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 38,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: meta.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: meta.stroke, width: 1.5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🦷', style: TextStyle(fontSize: 13)),
                Text('$n', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: meta.stroke)),
              ],
            ),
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
                    const Text('المخطط السني — الفك العلوي (1 ← 16)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
                    const SizedBox(height: 8),
                    _buildArch(List.generate(16, (i) => i + 1), teeth),
                    const Divider(height: 20),
                    _buildArch(List.generate(16, (i) => 32 - i), teeth),
                    const SizedBox(height: 8),
                    const Text('الفك السفلي (32 ← 17)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('سجل الإجراءات العلاجية', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
              const SizedBox(height: 6),
              if (hist.isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('اضغط على أي سن أعلاه لتسجيل إجراء.', textAlign: TextAlign.center))),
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
                            hist.removeAt(i);
                            p['history'] = hist;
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
