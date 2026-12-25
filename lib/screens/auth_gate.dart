import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models.dart';
import '../store.dart';

class AuthGateScreen extends StatefulWidget {
  final ClinicStore store;
  const AuthGateScreen({super.key, required this.store});

  @override
  State<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends State<AuthGateScreen> {
  bool isRegister = false;
  bool loading = false;
  String? msg;
  bool msgOk = false;

  final _nameCtrl = TextEditingController();
  final _clinicCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  Future<void> _submit() async {
    setState(() {
      loading = true;
      msg = null;
    });
    String? err;
    if (isRegister) {
      err = await widget.store.registerDoctor(
        name: _nameCtrl.text,
        clinic: _clinicCtrl.text,
        phone: _phoneCtrl.text,
        password: _passCtrl.text,
      );
    } else {
      err = await widget.store.loginDoctor(phone: _phoneCtrl.text, password: _passCtrl.text);
    }
    if (!mounted) return;
    setState(() {
      loading = false;
      if (err != null) {
        msg = err;
        msgOk = false;
      }
    });
  }

  Future<void> _openForgotWa() async {
    final ph = normDigits(_phoneCtrl.text);
    final text = 'مرحباً، نسيت كلمة المرور لحسابي في تطبيق عَاج لإدارة العيادة.${ph.isNotEmpty ? ' رقم هاتفي: $ph' : ''}';
    await launchUrl(Uri.parse(waUrl(AppConst.designerWa, text)), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.obsidian,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset('assets/icon.png', width: 68, height: 68, fit: BoxFit.cover),
                ),
                const SizedBox(height: 10),
                const Text('عَاج', style: TextStyle(color: Color(0xFFE7CE98), fontSize: 28, fontWeight: FontWeight.w900)),
                const Text('نظام إدارة عيادة الأسنان', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: !isRegister ? AppColors.obsidian : AppColors.ivory,
                                foregroundColor: !isRegister ? const Color(0xFFE7CE98) : AppColors.muted,
                                elevation: 0,
                              ),
                              onPressed: () => setState(() {
                                isRegister = false;
                                msg = null;
                              }),
                              child: const Text('تسجيل الدخول', style: TextStyle(fontWeight: FontWeight.w900)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isRegister ? AppColors.obsidian : AppColors.ivory,
                                foregroundColor: isRegister ? const Color(0xFFE7CE98) : AppColors.muted,
                                elevation: 0,
                              ),
                              onPressed: () => setState(() {
                                isRegister = true;
                                msg = null;
                              }),
                              child: const Text('إنشاء حساب', style: TextStyle(fontWeight: FontWeight.w900)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (isRegister) ...[
                        TextField(
                          controller: _nameCtrl,
                          decoration: _dec('الاسم الثلاثي العربي الحقيقي', Icons.person_outline),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _clinicCtrl,
                          decoration: _dec('اسم العيادة (اختياري)', Icons.local_hospital_outlined),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                        onChanged: (_) => setState(() {}),
                        decoration: _dec('09xxxxxxxx (10 أرقام)', Icons.phone_android).copyWith(
                          suffixText: '${_phoneCtrl.text.length}/10',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: _dec('كلمة المرور (أرقام فقط - 6+)', Icons.lock_outline),
                      ),
                      if (msg != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: msgOk ? Colors.green.shade50 : Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: msgOk ? Colors.green.shade200 : Colors.red.shade200),
                          ),
                          child: Text(msg!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: msgOk ? Colors.green.shade800 : Colors.red.shade800)),
                        ),
                      ],
                      const SizedBox(height: 14),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.obsidian,
                          foregroundColor: const Color(0xFFE7CE98),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: loading ? null : _submit,
                        child: Text(loading ? 'جاري التحقق...' : (isRegister ? 'إنشاء الحساب' : 'دخول إلى العيادة'), style: const TextStyle(fontWeight: FontWeight.w900)),
                      ),
                      if (!isRegister)
                        TextButton(
                          onPressed: _openForgotWa,
                          child: const Text('نسيت كلمة المرور؟ تواصل مع المصمم عبر واتساب', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.emerald)),
                        ),
                      TextButton(
                        onPressed: () => launchUrl(Uri.parse(AppConst.privacyUrl), mode: LaunchMode.externalApplication),
                        child: const Text('سياسة الخصوصية', style: TextStyle(fontSize: 11, color: AppColors.muted, decoration: TextDecoration.underline)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(AppConst.designerLabel, style: TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dec(String hint, IconData icon) => InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, size: 19, color: AppColors.obsidian),
        filled: true,
        fillColor: AppColors.ivory,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.border)),
      );
}

class SubscriptionGateScreen extends StatefulWidget {
  final ClinicStore store;
  const SubscriptionGateScreen({super.key, required this.store});

  @override
  State<SubscriptionGateScreen> createState() => _SubscriptionGateScreenState();
}

class _SubscriptionGateScreenState extends State<SubscriptionGateScreen> {
  final _codeCtrl = TextEditingController();
  bool loading = false;
  String? msg;

  Future<void> _activate() async {
    setState(() {
      loading = true;
      msg = null;
    });
    final err = await widget.store.activateCode(_codeCtrl.text);
    if (!mounted) return;
    setState(() {
      loading = false;
      msg = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.store.currentDoc ?? {};
    return Scaffold(
      backgroundColor: AppColors.obsidian,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('🔑 تفعيل الاشتراك الشهري', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.obsidian)),
                  const SizedBox(height: 6),
                  Text('${doc['name'] ?? ''} • ${doc['phone'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted)),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.gold)),
                    child: const Text('سعر الكود الشهري: ${AppConst.monthlyPriceLabel} (30 يوم)', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.goldText)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _codeCtrl,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      hintText: 'SC-XXXXXX',
                      filled: true,
                      fillColor: AppColors.ivory,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  if (msg != null) ...[
                    const SizedBox(height: 8),
                    Text(msg!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.rose, fontSize: 12, fontWeight: FontWeight.w800)),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.obsidian, foregroundColor: const Color(0xFFE7CE98), padding: const EdgeInsets.symmetric(vertical: 13)),
                    onPressed: loading ? null : _activate,
                    child: Text(loading ? 'جاري التفعيل...' : 'تفعيل الكود الآن', style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.chat, color: AppColors.emerald, size: 18),
                    label: const Text('طلب كود شهري (${AppConst.monthlyPriceLabel}) عبر واتساب', style: TextStyle(color: AppColors.emerald, fontWeight: FontWeight.w900)),
                    onPressed: () {
                      final text = 'مرحباً، أريد شراء كود تفعيل شهري (${AppConst.monthlyPriceLabel}) لتطبيق عَاج. الطبيب: ${doc['name'] ?? ''} - ${doc['phone'] ?? ''}';
                      launchUrl(Uri.parse(waUrl(AppConst.designerWa, text)), mode: LaunchMode.externalApplication);
                    },
                  ),
                  TextButton(
                    onPressed: () => widget.store.logout(),
                    child: const Text('تسجيل الخروج', style: TextStyle(color: AppColors.rose)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
