import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models.dart';
import '../store.dart';
import 'patient_card.dart';

class HomeShellScreen extends StatefulWidget {
  final ClinicStore store;
  const HomeShellScreen({super.key, required this.store});

  @override
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final doc = widget.store.currentDoc ?? {};
    final pages = [
      _FinanceTab(store: widget.store),
      _AppointmentsTab(store: widget.store),
      _PatientsTab(store: widget.store),
      _DebtsTab(store: widget.store),
      _AccountTab(store: widget.store),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: const Color(0xFFE7CE98),
        title: Row(
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/icon.png', width: 28, height: 28)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                (doc['clinic'] ?? 'عيادة عَاج').toString(),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.gold.withOpacity(0.2), borderRadius: BorderRadius.circular(99)),
            child: Text('متبقي ${widget.store.daysRemaining} يوم', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFFE7CE98))),
          ),
        ],
      ),
      body: pages[tab],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NavigationBar(
            selectedIndex: tab,
            backgroundColor: AppColors.card,
            indicatorColor: AppColors.goldSoft,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'المصاريف'),
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'المواعيد'),
              NavigationDestination(icon: Icon(Icons.medical_services_outlined), label: 'المرضى'),
              NavigationDestination(icon: Icon(Icons.credit_card_outlined), label: 'ذمم المرضى'),
              NavigationDestination(icon: Icon(Icons.person_outline), label: 'حسابي'),
            ],
          ),
          Container(
            height: 30,
            color: AppColors.obsidian,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('تصميم: ${AppConst.designerLabel}', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                InkWell(
                  onTap: () => launchUrl(Uri.parse(waUrl(AppConst.designerWa, 'مرحباً')), mode: LaunchMode.externalApplication),
                  child: const Text('واتساب', style: TextStyle(color: Color(0xFF4ADE80), fontSize: 10, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== 1) FINANCE TAB ====================
class _FinanceTab extends StatefulWidget {
  final ClinicStore store;
  const _FinanceTab({required this.store});

  @override
  State<_FinanceTab> createState() => _FinanceTabState();
}

class _FinanceTabState extends State<_FinanceTab> {
  String type = 'in';
  final amtCtrl = TextEditingController();
  final catCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final net = s.totalIn - s.totalOut;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            _statCard('الوارد', '${fmtNum(s.totalIn)} ل.س', AppColors.emerald),
            const SizedBox(width: 8),
            _statCard('الصادر', '${fmtNum(s.totalOut)} ل.س', AppColors.rose),
            const SizedBox(width: 8),
            _statCard('الصافي', '${fmtNum(net)} ل.س', net >= 0 ? AppColors.obsidian : AppColors.rose),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('إضافة حركة مالية (ل.س جديدة)', style: TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: DropdownButtonFormField<String>(value: type, items: const [DropdownMenuItem(value: 'in', child: Text('وارد (+)')), DropdownMenuItem(value: 'out', child: Text('صادر (-)'))], onChanged: (v) => setState(() => type = v ?? 'in'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المبلغ'))),
                ],
              ),
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'البيان / البند')),
              const SizedBox(height: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98)),
                onPressed: () async {
                  final amt = num.tryParse(amtCtrl.text) ?? 0;
                  if (amt <= 0) return;
                  await s.addTx(type, amt, catCtrl.text.trim().isEmpty ? (type == 'in' ? 'مقبوضات عيادة' : 'مصروف عيادة') : catCtrl.text.trim(), DateTime.now().toIso8601String().substring(0, 10), '');
                  amtCtrl.clear();
                  catCtrl.clear();
                },
                child: const Text('حفظ الحركة', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...s.transactions.map((tx) => Card(
              color: AppColors.card,
              child: ListTile(
                title: Text('${tx['type'] == 'in' ? '🟢' : '🔴'} ${tx['cat']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                subtitle: Text('${tx['date']} ${(tx['note'] ?? '')}', style: const TextStyle(fontSize: 11)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${tx['type'] == 'in' ? '+' : '-'}${fmtNum((tx['amount'] ?? 0) as num)}', style: TextStyle(fontWeight: FontWeight.w900, color: tx['type'] == 'in' ? AppColors.emerald : AppColors.rose)),
                    IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () => s.deleteTx(tx['id'].toString())),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  Widget _statCard(String label, String val, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
          child: Column(children: [Text(label, style: const TextStyle(fontSize: 10, color: AppColors.muted, fontWeight: FontWeight.w700)), const SizedBox(height: 2), Text(val, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: c))]),
        ),
      );
}

// ==================== 2) APPOINTMENTS TAB + QR BOOKING ====================
class _AppointmentsTab extends StatefulWidget {
  final ClinicStore store;
  const _AppointmentsTab({required this.store});

  @override
  State<_AppointmentsTab> createState() => _AppointmentsTabState();
}

class _AppointmentsTabState extends State<_AppointmentsTab> {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  DateTime pickedDate = DateTime.now();
  TimeOfDay pickedTime = const TimeOfDay(hour: 10, minute: 0);

  String _fmtDate(DateTime d) => d.toIso8601String().substring(0, 10);
  String _fmtTime(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _openQrSheet() {
    final s = widget.store;
    final fromCtrl = TextEditingController(text: (s.bookingCfg['from'] ?? '09:00').toString());
    final toCtrl = TextEditingController(text: (s.bookingCfg['to'] ?? '17:00').toString());
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📲 باركود حجز المواعيد للمرضى', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
            const SizedBox(height: 8),
            QrImageView(data: s.bookingUrl, size: 190, backgroundColor: Colors.white),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: TextField(controller: fromCtrl, decoration: const InputDecoration(labelText: 'من (HH:MM)'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: toCtrl, decoration: const InputDecoration(labelText: 'إلى (HH:MM)'))),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98)),
                    onPressed: () async {
                      await s.saveBookingCfg(fromCtrl.text.trim(), toCtrl.text.trim(), 30);
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ ومزامنة أوقات الدوام ✓')));
                    },
                    child: const Text('حفظ ومزامنة'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: s.bookingUrl));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ رابط الحجز ✓')));
                    },
                    child: const Text('نسخ الرابط'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reschedule(Map<String, dynamic> a) async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d == null) return;
    final t = await showTimePicker(context: context, initialTime: pickedTime);
    if (t == null) return;
    await widget.store.updateApptStatus(a['id'].toString(), 'postponed', newDate: _fmtDate(d), newTime: _fmtTime(t));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('جدول المواعيد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98)),
              icon: const Icon(Icons.qr_code_2, size: 18),
              label: const Text('باركود الحجز', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
              onPressed: _openQrSheet,
            ),
          ],
        ),
        if (s.pendingRequests.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFFFBF2), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.gold, width: 1.8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('🔔 طلبات حجز جديدة من الباركود (${s.pendingRequests.length})', style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.goldText, fontSize: 12)),
                ...s.pendingRequests.map((r) => ListTile(
                      dense: true,
                      title: Text('${r['name']} (${r['date']} • ${r['time']})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                      subtitle: Text('${r['phone']}${(r['note'] ?? '').toString().isNotEmpty ? ' • ${r['note']}' : ''}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(icon: const Icon(Icons.check_circle, color: AppColors.emerald), onPressed: () => s.approveRequest(r)),
                          IconButton(icon: const Icon(Icons.cancel, color: AppColors.rose), onPressed: () => s.rejectRequest(r['_id'].toString())),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المريض')),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)], decoration: const InputDecoration(labelText: 'رقم الهاتف (09xxxxxxxx)')),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'سبب الزيارة (اختياري)')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final d = await showDatePicker(context: context, initialDate: pickedDate, firstDate: DateTime.now().subtract(const Duration(days: 30)), lastDate: DateTime.now().add(const Duration(days: 365)));
                        if (d != null) setState(() => pickedDate = d);
                      },
                      child: Text(_fmtDate(pickedDate)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: pickedTime);
                        if (t != null) setState(() => pickedTime = t);
                      },
                      child: Text(_fmtTime(pickedTime)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98)),
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty || !reSyPhone.hasMatch(normDigits(phoneCtrl.text))) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل اسم المريض ورقم هاتف سوري من 10 أرقام يبدأ بـ 09')));
                    return;
                  }
                  await s.addAppointment(nameCtrl.text.trim(), phoneCtrl.text, _fmtDate(pickedDate), _fmtTime(pickedTime), noteCtrl.text.trim());
                  nameCtrl.clear();
                  phoneCtrl.clear();
                  noteCtrl.clear();
                },
                child: const Text('📅 حفظ الموعد ونقل المريض للسجل', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ...s.appointments.map((a) {
          final st = (a['status'] ?? 'booked').toString();
          return Card(
            color: AppColors.card,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: () {
                          final p = s.ensurePatient(a['name'].toString(), a['phone'].toString(), (a['note'] ?? '').toString());
                          Navigator.push(context, MaterialPageRoute(builder: (_) => PatientCardScreen(store: s, patientId: p['id'].toString())));
                        },
                        child: Text(a['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, decoration: TextDecoration.underline)),
                      ),
                      Text('${a['date']} • ${a['time']}', style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      DropdownButton<String>(
                        value: ['booked', 'postponed', 'done', 'cancelled'].contains(st) ? st : 'booked',
                        items: const [
                          DropdownMenuItem(value: 'booked', child: Text('محجوز')),
                          DropdownMenuItem(value: 'postponed', child: Text('تأجيل')),
                          DropdownMenuItem(value: 'done', child: Text('حضر')),
                          DropdownMenuItem(value: 'cancelled', child: Text('إلغاء')),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          if (v == 'postponed') {
                            _reschedule(a);
                          } else {
                            s.updateApptStatus(a['id'].toString(), v);
                          }
                        },
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                        icon: const Icon(Icons.chat, size: 14),
                        label: Text(st == 'cancelled' ? 'إشعار إلغاء' : st == 'postponed' ? 'إشعار تأجيل' : 'رسالة حجز', style: const TextStyle(fontSize: 11)),
                        onPressed: () => launchUrl(Uri.parse(waUrl(a['phone'].toString(), s.apptWhatsAppMessage(a))), mode: LaunchMode.externalApplication),
                      ),
                      IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.rose, size: 18), onPressed: () => s.deleteAppointment(a['id'].toString())),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ==================== 3) PATIENTS TAB ====================
class _PatientsTab extends StatefulWidget {
  final ClinicStore store;
  const _PatientsTab({required this.store});

  @override
  State<_PatientsTab> createState() => _PatientsTabState();
}

class _PatientsTabState extends State<_PatientsTab> {
  String q = '';

  void _addPatientDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مريض جديد', style: TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المريض')),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)], decoration: const InputDecoration(labelText: '09xxxxxxxx')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty || !reSyPhone.hasMatch(normDigits(phoneCtrl.text))) return;
              widget.store.ensurePatient(nameCtrl.text.trim(), phoneCtrl.text, '');
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(Map<String, dynamic> p) {
    final pinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف سجل المريض'),
        content: TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أدخل رمز الحذف (112255)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.rose, foregroundColor: Colors.white),
            onPressed: () async {
              if (pinCtrl.text.trim() != AppConst.deletePatientPin) return;
              await widget.store.deletePatient(p['id'].toString());
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final list = s.patients.where((p) => q.isEmpty || p['name'].toString().toLowerCase().contains(q) || p['phone'].toString().contains(q)).toList();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('سجلات المرضى (${s.patients.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.obsidian), icon: const Icon(Icons.add, size: 18), label: const Text('مريض جديد', style: TextStyle(fontWeight: FontWeight.w900)), onPressed: _addPatientDialog),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
          decoration: InputDecoration(hintText: 'ابحث باسم المريض أو الهاتف...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: AppColors.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
        ),
        const SizedBox(height: 10),
        ...list.map((p) {
          final rem = ((p['totalDue'] ?? 0) as num) - ((p['paidAmount'] ?? 0) as num);
          return Card(
            color: AppColors.card,
            child: ListTile(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientCardScreen(store: s, patientId: p['id'].toString()))),
              title: Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('${p['phone']}${rem > 0 ? ' • متبقي: ${fmtNum(rem)} ل.س' : ''}', style: TextStyle(fontSize: 11, color: rem > 0 ? AppColors.rose : AppColors.muted, fontWeight: FontWeight.w700)),
              trailing: IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.rose), onPressed: () => _confirmDelete(p)),
            ),
          );
        }),
      ],
    );
  }
}

// ==================== 4) DEBTS TAB (ذمم المرضى + كشف حساب العيادة) ====================
class _DebtsTab extends StatefulWidget {
  final ClinicStore store;
  const _DebtsTab({required this.store});

  @override
  State<_DebtsTab> createState() => _DebtsTabState();
}

class _DebtsTabState extends State<_DebtsTab> {
  String q = '';

  void _openClinicStatement() {
    final s = widget.store;
    final net = s.totalIn - s.totalOut;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('📄 كشف حساب العيادة الكامل', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _row('المبالغ الواردة', '${fmtNum(s.totalIn)} ل.س جديدة', AppColors.emerald),
            _row('المبالغ الصادرة', '${fmtNum(s.totalOut)} ل.س جديدة', AppColors.rose),
            _row('ذمم المرضى المتبقية', '${fmtNum(s.totalDebts)} ل.س جديدة', AppColors.goldText),
            const Divider(),
            _row('الرصيد الإجمالي الفعلي', '${fmtNum(net)} ل.س جديدة', AppColors.obsidian),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              final txt = 'كشف حساب العيادة\nالوارد: ${fmtNum(s.totalIn)} ل.س جديدة\nالصادر: ${fmtNum(s.totalOut)} ل.س جديدة\nذمم المرضى: ${fmtNum(s.totalDebts)} ل.س جديدة\nالرصيد الفعلي: ${fmtNum(net)} ل.س جديدة';
              Clipboard.setData(ClipboardData(text: txt));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الملخص ✓')));
            },
            child: const Text('نسخ الملخص'),
          ),
          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  Widget _row(String k, String v, Color c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(k, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)), Text(v, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: c))]),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final debtors = s.patients
        .map((p) => {'p': p, 'rem': ((p['totalDue'] ?? 0) as num) - ((p['paidAmount'] ?? 0) as num)})
        .where((e) => (e['rem'] as num) > 0)
        .toList()
      ..sort((a, b) => (b['rem'] as num).compareTo(a['rem'] as num));

    final filtered = debtors.where((e) {
      final p = e['p'] as Map<String, dynamic>;
      return q.isEmpty || p['name'].toString().toLowerCase().contains(q) || p['phone'].toString().contains(q);
    }).toList();

    final thCtrl = TextEditingController(text: s.debtThreshold.round().toString());
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('ذمم المرضى', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98)),
              icon: const Icon(Icons.receipt_long, size: 16),
              label: const Text('كشف حساب العيادة', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
              onPressed: _openClinicStatement,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.red.shade200)),
          child: Text('إجمالي الذمم المتبقية: ${fmtNum(s.totalDebts)} ل.س جديدة (${debtors.length} مريض)', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.rose)),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
          decoration: InputDecoration(hintText: 'ابحث باسم المريض...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: AppColors.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.circle, color: AppColors.rose, size: 12),
            const SizedBox(width: 6),
            const Expanded(child: Text('حد الضوء الأحمر للذمة الكبيرة (ل.س):', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
            SizedBox(
              width: 110,
              child: TextField(
                controller: thCtrl,
                keyboardType: TextInputType.number,
                onSubmitted: (v) => s.setDebtThreshold(num.tryParse(v) ?? 500000),
                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...filtered.map((e) {
          final p = e['p'] as Map<String, dynamic>;
          final rem = e['rem'] as num;
          final high = s.debtThreshold > 0 && rem >= s.debtThreshold;
          return Card(
            color: high ? Colors.red.shade50 : AppColors.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: high ? AppColors.rose : AppColors.border, width: high ? 1.8 : 1)),
            child: ListTile(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientCardScreen(store: s, patientId: p['id'].toString()))),
              leading: Icon(Icons.circle, color: high ? AppColors.rose : Colors.amber, size: 14),
              title: Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('${p['phone']} • متبقي: ${fmtNum(rem)} ل.س جديدة', style: TextStyle(color: high ? AppColors.rose : AppColors.goldText, fontWeight: FontWeight.w800, fontSize: 11)),
              trailing: IconButton(
                icon: const Icon(Icons.chat, color: AppColors.emerald),
                onPressed: () => launchUrl(Uri.parse(waUrl(p['phone'].toString(), 'مرحباً ${p['name']}، تذكير ودي: الرصيد المتبقي بذمتكم ${fmtNum(rem)} ل.س جديدة.')), mode: LaunchMode.externalApplication),
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ==================== 5) ACCOUNT TAB + العيادة + الأسعار ====================
class _AccountTab extends StatelessWidget {
  final ClinicStore store;
  const _AccountTab({required this.store});

  void _openClinicInv(BuildContext context) {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    String status = 'needed';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => AnimatedBuilder(
          animation: store,
          builder: (_, __) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            builder: (_, ctrl) => ListView(
              controller: ctrl,
              padding: const EdgeInsets.all(16),
              children: [
                const Text('🏥 العيادة — الموجود واللازم إحضاره', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المادة / الأداة')),
                Row(
                  children: [
                    Expanded(child: TextField(controller: qtyCtrl, decoration: const InputDecoration(labelText: 'الكمية'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: status,
                        items: const [DropdownMenuItem(value: 'available', child: Text('موجود ✅')), DropdownMenuItem(value: 'needed', child: Text('لازم إحضاره 🛒'))],
                        onChanged: (v) => setM(() => status = v ?? 'needed'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98)),
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    await store.addInventoryItem(nameCtrl.text, qtyCtrl.text, status, '');
                    nameCtrl.clear();
                    qtyCtrl.clear();
                  },
                  child: const Text('➕ إضافة للقائمة'),
                ),
                const SizedBox(height: 10),
                ...store.inventory.map((it) {
                  final need = it['status'] == 'needed';
                  return Card(
                    color: need ? Colors.amber.shade50 : AppColors.ivory,
                    child: ListTile(
                      title: Text('${need ? '🛒' : '✅'} ${it['name']} ${(it['qty'] ?? '').toString().isNotEmpty ? '(${it['qty']})' : ''}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(onPressed: () => store.toggleInventory(it['id'].toString()), child: Text(need ? 'تم التوفير' : 'نقص')),
                          IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.rose, size: 18), onPressed: () => store.deleteInventory(it['id'].toString())),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openPrices(BuildContext context) {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => AnimatedBuilder(
        animation: store,
        builder: (_, __) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          builder: (_, ctrl) => ListView(
            controller: ctrl,
            padding: const EdgeInsets.all(16),
            children: [
              const Text('💰 قائمة أسعار الإجراءات (ل.س جديدة)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
              Row(
                children: [
                  Expanded(flex: 2, child: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'إجراء جديد'))),
                  const SizedBox(width: 6),
                  Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر'))),
                  IconButton(
                    icon: const Icon(Icons.add_circle, color: AppColors.obsidian),
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      await store.addCustomProcedure(nameCtrl.text.trim(), num.tryParse(priceCtrl.text) ?? 0);
                      nameCtrl.clear();
                      priceCtrl.clear();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...store.allProcedures.map((pr) {
                final c = TextEditingController(text: (store.procPrices[pr.key] ?? '').toString());
                return ListTile(
                  dense: true,
                  title: Text(pr.label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                  trailing: SizedBox(
                    width: 110,
                    child: TextField(
                      controller: c,
                      keyboardType: TextInputType.number,
                      onSubmitted: (v) => store.setProcPrice(pr.key, num.tryParse(v) ?? 0),
                      decoration: const InputDecoration(suffixText: 'ل.س', isDense: true),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteSelf(BuildContext context) {
    final passCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحساب نهائياً'),
        content: TextField(controller: passCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أدخل كلمة المرور للتأكيد')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.rose, foregroundColor: Colors.white),
            onPressed: () async {
              final err = await store.deleteMyAccount(passCtrl.text.trim());
              if (err != null) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
              } else {
                Navigator.pop(ctx);
              }
            },
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = store.currentDoc ?? {};
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: AppColors.card,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text((doc['name'] ?? '').toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                Text('${doc['phone'] ?? ''} • ${doc['clinic'] ?? ''}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const Divider(height: 22),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98)),
                  icon: const Icon(Icons.local_hospital),
                  label: const Text('🏥 العيادة (الموجود واللازم إحضاره)', style: TextStyle(fontWeight: FontWeight.w900)),
                  onPressed: () => _openClinicInv(context),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.goldSoft, foregroundColor: AppColors.goldText),
                  icon: const Icon(Icons.price_change),
                  label: const Text('💰 أسعار الإجراءات (ل.س جديدة)', style: TextStyle(fontWeight: FontWeight.w900)),
                  onPressed: () => _openPrices(context),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.chat, color: AppColors.emerald),
                  label: const Text('طلب كود شهري (${AppConst.monthlyPriceLabel}) عبر واتساب', style: TextStyle(color: AppColors.emerald, fontWeight: FontWeight.w900)),
                  onPressed: () => launchUrl(Uri.parse(waUrl(AppConst.designerWa, 'مرحباً، أريد شراء كود تفعيل شهري (${AppConst.monthlyPriceLabel}) لتطبيق عَاج')), mode: LaunchMode.externalApplication),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade50, foregroundColor: AppColors.rose),
                  onPressed: () => store.logout(),
                  child: const Text('تسجيل الخروج من هذا الجهاز', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(onPressed: () => launchUrl(Uri.parse(AppConst.privacyUrl), mode: LaunchMode.externalApplication), child: const Text('سياسة الخصوصية', style: TextStyle(fontSize: 11))),
                    TextButton(onPressed: () => _confirmDeleteSelf(context), child: const Text('حذف حسابي نهائياً', style: TextStyle(fontSize: 11, color: AppColors.rose))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
