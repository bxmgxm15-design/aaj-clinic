import 'package:flutter/material.dart';

class AppColors {
  static const ivory = Color(0xFFF6F3EC);
  static const card = Color(0xFFFFFDF9);
  static const obsidian = Color(0xFF0B2524);
  static const gold = Color(0xFFC6A15B);
  static const goldSoft = Color(0xFFF3EAD6);
  static const goldText = Color(0xFF7D6129);
  static const border = Color(0xFFDDD4BF);
  static const muted = Color(0xFF64706E);
  static const emerald = Color(0xFF059669);
  static const rose = Color(0xFFDC2626);
}

class AppConst {
  static const designerWa = '963938666608';
  static const designerLabel = 'الممرض يحيى نشاب • 0938666608';
  static const deletePatientPin = '112255';
  static const monthlyPriceLabel = '5\$';
  static const bookingBaseUrl = 'https://bxmgxm15-design.github.io/aaj-clinic/booking.html';
  static const privacyUrl = 'https://bxmgxm15-design.github.io/aaj-clinic/privacy-policy.html';

  static const firebaseApiKey = 'AIzaSyAejC-nRtGLJwRxlr7lGMOiL6Zn8ux1MC0';
  static const firebaseAuthDomain = 'yahyasapp-523e4.firebaseapp.com';
  static const firebaseProjectId = 'yahyasapp-523e4';
  static const firebaseStorageBucket = 'yahyasapp-523e4.firebasestorage.app';
  static const firebaseSenderId = '423919613171';
  static const firebaseAppId = '1:423919613171:web:4a02c9a24e3b52dddcb386';
}

class ToothProcMeta {
  final String key;
  final String label;
  final Color bg;
  final Color stroke;
  final bool custom;
  const ToothProcMeta({
    required this.key,
    required this.label,
    required this.bg,
    required this.stroke,
    this.custom = false,
  });
}

const List<ToothProcMeta> kBuiltInProcedures = [
  ToothProcMeta(key: 'healthy', label: 'سليم', bg: Color(0xFFFFFDF9), stroke: Color(0xFF6E7A78)),
  ToothProcMeta(key: 'caries', label: 'نخر / تسوس', bg: Color(0xFFFEF2F2), stroke: Color(0xFFDC2626)),
  ToothProcMeta(key: 'filling', label: 'حشوة', bg: Color(0xFFEFF6FF), stroke: Color(0xFF2563EB)),
  ToothProcMeta(key: 'post_core', label: 'وتد حشوة', bg: Color(0xFFEDE9FE), stroke: Color(0xFF6D28D9)),
  ToothProcMeta(key: 'rct', label: 'علاج عصب', bg: Color(0xFFF5F3FF), stroke: Color(0xFF7C3AED)),
  ToothProcMeta(key: 'retreat', label: 'إعادة معالجة', bg: Color(0xFFFCE7F3), stroke: Color(0xFFBE185D)),
  ToothProcMeta(key: 'crown', label: 'تاج / تلبيس', bg: Color(0xFFFFFBEB), stroke: Color(0xFFB45309)),
  ToothProcMeta(key: 'crown_porcelain', label: 'تاج خزفي', bg: Color(0xFFFEF3C7), stroke: Color(0xFFD97706)),
  ToothProcMeta(key: 'crown_zircon', label: 'تاج زيركون', bg: Color(0xFFF1F5F9), stroke: Color(0xFF475569)),
  ToothProcMeta(key: 'denture', label: 'تعويضات متحركة', bg: Color(0xFFE0F2FE), stroke: Color(0xFF0369A1)),
  ToothProcMeta(key: 'extract', label: 'قلع / مفقود', bg: Color(0xFFE8E4DA), stroke: Color(0xFF475569)),
  ToothProcMeta(key: 'implant', label: 'زراعة', bg: Color(0xFFECFDF5), stroke: Color(0xFF059669)),
  ToothProcMeta(key: 'scaling', label: 'تنظيف لثة', bg: Color(0xFFECFEFF), stroke: Color(0xFF0284C7)),
];

final RegExp reSyPhone = RegExp(r'^09\d{8}$');

String normDigits(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

String? validateRealSyrianTripleName(String raw) {
  final s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  final parts = s.split(' ').where((e) => e.isNotEmpty).toList();
  if (parts.length != 3) {
    return 'يجب إدخال الاسم الثلاثي العربي فقط (الاسم + اسم الأب + الكنية).';
  }
  final bannedTitles = ['دكتور', 'دكتورة', 'طبيب', 'مهندس', 'أستاذ', 'استاذ', 'شيخ', 'سيد', 'مدام'];
  final bannedFake = ['تجربة', 'تست', 'وهمي', 'مجهول', 'فلان', 'اسم', 'بدون', 'ادمن', 'مستخدم', 'اختبار'];
  final arWord = RegExp(r'^[\u0621-\u064A]{2,15}$');
  for (final w in parts) {
    if (!arWord.hasMatch(w)) return 'الاسم يجب أن يتكوّن من أحرف عربية فقط دون أرقام أو رموز.';
    if (bannedTitles.contains(w)) return 'يرجى كتابة الاسم الثلاثي فقط دون ألقاب مثل ($w).';
    if (bannedFake.contains(w)) return 'يرجى إدخال اسم عربي سوري حقيقي وليس ($w).';
    if (RegExp(r'(.)\1\1').hasMatch(w)) return 'الاسم يحتوي على أحرف مكررة بشكل غير صحيح.';
  }
  if (parts.toSet().length != 3) {
    return 'لا يُسمح بتكرار نفس الكلمة داخل الاسم الثلاثي.';
  }
  return null;
}

String waUrl(String phone, String text) {
  var p = normDigits(phone);
  if (p.startsWith('09')) p = '963${p.substring(1)}';
  return 'https://wa.me/$p?text=${Uri.encodeComponent(text)}';
}

String fmtNum(num n) {
  final s = n.round().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final pos = s.length - i;
    buf.write(s[i]);
    if (pos > 1 && pos % 3 == 1 && s[i] != '-') buf.write(',');
  }
  return buf.toString();
}
