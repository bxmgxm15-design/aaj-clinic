import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'models.dart';
import 'alerts.dart';

class ClinicStore extends ChangeNotifier {
  SharedPreferences? _prefs;
  FirebaseFirestore? _db;
  bool firebaseReady = false;

  Map<String, dynamic>? currentDoc;
  String deviceId = '';

  List<Map<String, dynamic>> transactions = [];
  List<Map<String, dynamic>> patients = [];
  List<Map<String, dynamic>> appointments = [];
  List<Map<String, dynamic>> inventory = [];
  List<Map<String, dynamic>> customProcs = [];
  Map<String, num> procPrices = {};
  List<Map<String, dynamic>> pendingRequests = [];
  Map<String, dynamic> bookingCfg = {'from': '09:00', 'to': '17:00', 'slotMin': 30, 'days': [0, 1, 2, 3, 4, 6]};
  num debtThreshold = 500000;

  StreamSubscription? _docSub;
  StreamSubscription? _reqSub;
  final _uuid = const Uuid();

  Future<void> init(bool fbReady, {FirebaseFirestore? db}) async {
    firebaseReady = fbReady;
    if (fbReady) _db = db ?? FirebaseFirestore.instance;
    _prefs = await SharedPreferences.getInstance();
    deviceId = _prefs!.getString('aaj_dev_id') ?? '';
    if (deviceId.isEmpty) {
      deviceId = 'dev_${_uuid.v4().substring(0, 8)}';
      await _prefs!.setString('aaj_dev_id', deviceId);
    }
    final rawSession = _prefs!.getString('aaj_session');
    if (rawSession != null) {
      try {
        final s = jsonDecode(rawSession) as Map<String, dynamic>;
        currentDoc = s;
        await _loadDoctorLocalData();
        _startListeners();
        unawaited(_pullCloudData());
      } catch (_) {}
    }
    notifyListeners();
  }

  String get _docId => (currentDoc?['id'] ?? 'local').toString();
  String _k(String base) => '${base}_$_docId';

  Future<void> _loadDoctorLocalData() async {
    if (_prefs == null) return;
    transactions = _readList(_k('aaj_tx'));
    patients = _readList(_k('aaj_pats'));
    appointments = _readList(_k('aaj_appts'));
    inventory = _readList(_k('aaj_inv'));
    customProcs = _readList(_k('aaj_cprocs'));
    debtThreshold = _prefs!.getDouble(_k('aaj_dthresh')) ?? 500000;
    final pRaw = _prefs!.getString(_k('aaj_prices'));
    if (pRaw != null) {
      final m = jsonDecode(pRaw) as Map<String, dynamic>;
      procPrices = m.map((k, v) => MapEntry(k, (v is num) ? v : num.tryParse(v.toString()) ?? 0));
    } else {
      procPrices = {};
    }
    final bRaw = _prefs!.getString(_k('aaj_bkcfg'));
    if (bRaw != null) bookingCfg = jsonDecode(bRaw) as Map<String, dynamic>;
  }

  List<Map<String, dynamic>> _readList(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveList(String key, List<Map<String, dynamic>> list) async {
    final encoded = jsonEncode(list);
    await _prefs?.setString(_k(key), encoded);
    _pushCloud(key, encoded);
  }

  static const List<String> _cloudKeys = [
    'aaj_tx',
    'aaj_pats',
    'aaj_appts',
    'aaj_inv',
    'aaj_cprocs',
    'aaj_prices',
    'aaj_dthresh',
    'aaj_bkcfg',
  ];

  void _pushCloud(String key, String jsonVal) {
    if (!firebaseReady || _db == null || currentDoc == null) return;
    _db!
        .collection('smilecare_doctors')
        .doc(_docId)
        .collection('clinic_data')
        .doc(key)
        .set({
      'json': jsonVal,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    }).catchError((_) {});
  }

  Future<void> _pullCloudData() async {
    if (!firebaseReady || _db == null || currentDoc == null || _prefs == null) return;
    try {
      final snap = await _db!
          .collection('smilecare_doctors')
          .doc(_docId)
          .collection('clinic_data')
          .get();
      final remote = <String, String>{};
      for (final d in snap.docs) {
        final j = d.data()['json'];
        if (j is String && j.isNotEmpty) remote[d.id] = j;
      }

      for (final key in _cloudKeys) {
        if (remote.containsKey(key)) {
          if (key == 'aaj_dthresh') {
            final v = double.tryParse(remote[key]!) ?? 500000;
            await _prefs!.setDouble(_k('aaj_dthresh'), v);
          } else {
            await _prefs!.setString(_k(key), remote[key]!);
          }
        } else {
          // First-time cloud upgrade: push existing local data up so nothing is lost
          if (key == 'aaj_dthresh') {
            if (_prefs!.containsKey(_k(key))) {
              _pushCloud(key, (_prefs!.getDouble(_k(key)) ?? 500000).toString());
            }
          } else {
            final localRaw = _prefs!.getString(_k(key));
            if (localRaw != null && localRaw.isNotEmpty && localRaw != '[]' && localRaw != '{}') {
              _pushCloud(key, localRaw);
            }
          }
        }
      }
      await _loadDoctorLocalData();
      await syncPublicBusySlots();
      notifyListeners();
    } catch (_) {}
  }

  bool get isSubscribed {
    final exp = (currentDoc?['subscriptionExpiresAt'] ?? 0) as num;
    return exp > DateTime.now().millisecondsSinceEpoch;
  }

  int get daysRemaining {
    final exp = (currentDoc?['subscriptionExpiresAt'] ?? 0) as num;
    final diff = exp - DateTime.now().millisecondsSinceEpoch;
    return diff <= 0 ? 0 : (diff / 86400000).ceil();
  }

  // ===== AUTH =====
  Future<String?> registerDoctor({
    required String name,
    required String clinic,
    required String phone,
    required String password,
  }) async {
    final nameErr = validateRealSyrianTripleName(name);
    if (nameErr != null) return nameErr;
    final cleanPhone = normDigits(phone);
    if (!reSyPhone.hasMatch(cleanPhone)) return 'يرجى إدخال رقم هاتف سوري من 10 أرقام يبدأ بـ 09.';
    if (!RegExp(r'^\d{6,}$').hasMatch(password)) return 'كلمة المرور يجب أن تكون أرقاماً فقط (6 أرقام على الأقل).';
    if (!firebaseReady || _db == null) return 'يلزم الاتصال بالإنترنت لإنشاء الحساب.';

    final snap = await _db!.collection('smilecare_doctors').get();
    for (final d in snap.docs) {
      final m = d.data();
      if (normDigits((m['phone'] ?? '').toString()) == cleanPhone) {
        return 'رقم الهاتف مسجّل مسبقاً، يرجى تسجيل الدخول.';
      }
      if ((m['name'] ?? '').toString().trim() == name.trim()) {
        return 'هذا الاسم الثلاثي مسجّل مسبقاً، يرجى عدم تكرار الاسم.';
      }
    }

    final id = 'doc_${DateTime.now().millisecondsSinceEpoch}';
    final obj = <String, dynamic>{
      'id': id,
      'name': name.trim(),
      'clinic': clinic.trim().isEmpty ? 'عيادة عَاج' : clinic.trim(),
      'phone': cleanPhone,
      'password': password,
      'activeDeviceId': deviceId,
      'subscriptionExpiresAt': 0,
      'disabled': false,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    };
    await _db!.collection('smilecare_doctors').doc(id).set(obj);
    currentDoc = obj;
    await _prefs?.setString('aaj_session', jsonEncode(obj));
    await _loadDoctorLocalData();
    await _pullCloudData();
    _startListeners();
    notifyListeners();
    return null;
  }

  Future<String?> loginDoctor({required String phone, required String password}) async {
    final cleanPhone = normDigits(phone);
    if (!reSyPhone.hasMatch(cleanPhone)) return 'أدخل رقم هاتف سوري صحيح من 10 أرقام يبدأ بـ 09.';
    if (!RegExp(r'^\d{6,}$').hasMatch(password)) return 'كلمة المرور يجب أن تتكوّن من 6 أرقام على الأقل.';
    if (!firebaseReady || _db == null) return 'يلزم الاتصال بالإنترنت لتسجيل الدخول.';

    final q = await _db!.collection('smilecare_doctors').where('phone', isEqualTo: cleanPhone).get();
    if (q.docs.isEmpty) return 'لم يتم العثور على حساب بهذا الرقم.';
    final data = Map<String, dynamic>.from(q.docs.first.data());
    data['id'] = q.docs.first.id;
    if ((data['password'] ?? '').toString() != password) return 'كلمة المرور غير صحيحة.';
    if (data['disabled'] == true) return 'هذا الحساب معطّل من الإدارة.';
    final activeDev = (data['activeDeviceId'] ?? '').toString();
    if (activeDev.isNotEmpty && activeDev != deviceId) {
      return 'هذا الحساب مربوط بجهاز آخر. اطلب من الإدارة فك الجهاز عبر واتساب.';
    }
    data['activeDeviceId'] = deviceId;
    await _db!.collection('smilecare_doctors').doc(data['id']).update({'activeDeviceId': deviceId});
    currentDoc = data;
    await _prefs?.setString('aaj_session', jsonEncode(data));
    await _loadDoctorLocalData();
    _startListeners();
    notifyListeners();
    return null;
  }

  Future<String?> activateCode(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) return 'أدخل كود التفعيل.';
    if (!firebaseReady || _db == null || currentDoc == null) return 'تأكد من الاتصال بالإنترنت.';
    final ref = _db!.collection('smilecare_codes').doc(code);
    final snap = await ref.get();
    if (!snap.exists) return 'كود التفعيل غير صحيح.';
    final c = snap.data()!;
    if (c['disabled'] == true) return 'هذا الكود معطّل.';
    if (c['usedBy'] != null && c['usedBy'].toString().isNotEmpty && c['usedBy'] != _docId) {
      return 'هذا الكود مستخدم مسبقاً لحساب آخر.';
    }
    final days = (c['days'] is num) ? (c['days'] as num).toInt() : 30;
    final now = DateTime.now().millisecondsSinceEpoch;
    final base = ((currentDoc!['subscriptionExpiresAt'] ?? 0) as num) > now ? (currentDoc!['subscriptionExpiresAt'] as num).toInt() : now;
    final newExp = base + days * 86400000;
    await ref.update({'usedBy': _docId, 'usedAt': now, 'activeDeviceId': deviceId});
    await _db!.collection('smilecare_doctors').doc(_docId).update({'subscriptionExpiresAt': newExp, 'activeDeviceId': deviceId});
    currentDoc!['subscriptionExpiresAt'] = newExp;
    await _prefs?.setString('aaj_session', jsonEncode(currentDoc));
    notifyListeners();
    return null;
  }

  Future<void> logout() async {
    final oldTopic = _prefs?.getString('aaj_fcm_topic') ?? '';
    if (oldTopic.isNotEmpty) {
      await AlertsService.unsubscribeFromTopic(oldTopic);
      await _prefs?.remove('aaj_fcm_topic');
    }
    _docSub?.cancel();
    _reqSub?.cancel();
    currentDoc = null;
    await _prefs?.remove('aaj_session');
    notifyListeners();
  }

  Future<String?> deleteMyAccount(String password) async {
    if (currentDoc == null) return 'لا يوجد حساب.';
    if ((currentDoc!['password'] ?? '').toString() != password) return 'كلمة المرور غير صحيحة.';
    if (firebaseReady && _db != null) {
      for (final key in _cloudKeys) {
        try {
          await _db!.collection('smilecare_doctors').doc(_docId).collection('clinic_data').doc(key).delete();
        } catch (_) {}
      }
      await _db!.collection('smilecare_doctors').doc(_docId).delete();
    }
    await _prefs?.remove(_k('aaj_tx'));
    await _prefs?.remove(_k('aaj_pats'));
    await _prefs?.remove(_k('aaj_appts'));
    await _prefs?.remove(_k('aaj_inv'));
    await logout();
    return null;
  }

  void _startListeners() {
    _docSub?.cancel();
    _reqSub?.cancel();
    if (!firebaseReady || _db == null || currentDoc == null) return;
    final newTopic = 'aaj_doc_$_docId';
    final oldTopic = _prefs?.getString('aaj_fcm_topic') ?? '';
    if (oldTopic.isNotEmpty && oldTopic != newTopic) {
      AlertsService.unsubscribeFromTopic(oldTopic);
    }
    _prefs?.setString('aaj_fcm_topic', newTopic);
    AlertsService.subscribeToTopic(newTopic);
    _docSub = _db!.collection('smilecare_doctors').doc(_docId).snapshots().listen((snap) {
      if (!snap.exists) return;
      final d = Map<String, dynamic>.from(snap.data()!);
      d['id'] = snap.id;
      currentDoc = d;
      _prefs?.setString('aaj_session', jsonEncode(d));
      notifyListeners();
    }, onError: (_) {});
    bool firstReqLoad = true;
    _reqSub = _db!
        .collection('smilecare_doctors')
        .doc(_docId)
        .collection('booking_requests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((snap) {
      if (!firstReqLoad) {
        for (final ch in snap.docChanges) {
          if (ch.type == DocumentChangeType.added) {
            final r = ch.doc.data() ?? {};
            AlertsService.notifyQrBooking(
              title: '🔔 طلب حجز موعد جديد عبر QR',
              body: '${r['name'] ?? 'مريض'} • ${r['date'] ?? ''} الساعة ${r['time'] ?? ''}',
            );
          }
        }
      }
      firstReqLoad = false;
      pendingRequests = snap.docs.map((e) => {'_id': e.id, ...e.data()}).toList()
        ..sort((a, b) => ((a['createdAt'] ?? 0) as num).compareTo((b['createdAt'] ?? 0) as num));
      notifyListeners();
    }, onError: (_) {});
  }

  // ===== FINANCE =====
  Future<void> addTx(String type, num amount, String cat, String date, String note) async {
    transactions.insert(0, {
      'id': 'tx_${DateTime.now().millisecondsSinceEpoch}',
      'type': type,
      'amount': amount,
      'cat': cat,
      'date': date,
      'note': note,
    });
    await _saveList('aaj_tx', transactions);
    notifyListeners();
  }

  Future<void> deleteTx(String id) async {
    transactions.removeWhere((e) => e['id'] == id);
    await _saveList('aaj_tx', transactions);
    notifyListeners();
  }

  num get totalIn => transactions.where((e) => e['type'] == 'in').fold<num>(0, (s, e) => s + ((e['amount'] ?? 0) as num));
  num get totalOut => transactions.where((e) => e['type'] == 'out').fold<num>(0, (s, e) => s + ((e['amount'] ?? 0) as num));
  num get totalDebts => patients.fold<num>(0, (s, p) {
        final rem = ((p['totalDue'] ?? 0) as num) - ((p['paidAmount'] ?? 0) as num);
        return s + (rem > 0 ? rem : 0);
      });

  // ===== PATIENTS & DENTAL CHART =====
  Map<String, dynamic> ensurePatient(String name, String phone, String note) {
    final clean = normDigits(phone);
    final idx = patients.indexWhere((p) => normDigits((p['phone'] ?? '').toString()) == clean);
    if (idx != -1) return patients[idx];
    final p = <String, dynamic>{
      'id': 'pat_${DateTime.now().millisecondsSinceEpoch}_${patients.length}',
      'name': name.trim(),
      'phone': clean,
      'age': '',
      'notes': note,
      'totalDue': 0,
      'paidAmount': 0,
      'teeth': <String, dynamic>{},
      'history': <dynamic>[],
      'media': <dynamic>[],
    };
    patients.insert(0, p);
    _saveList('aaj_pats', patients);
    notifyListeners();
    return p;
  }

  Future<void> savePatient(Map<String, dynamic> p) async {
    final idx = patients.indexWhere((e) => e['id'] == p['id']);
    if (idx == -1) {
      patients.insert(0, p);
    } else {
      patients[idx] = p;
    }
    await _saveList('aaj_pats', patients);
    notifyListeners();
  }

  Future<void> deletePatient(String id) async {
    patients.removeWhere((e) => e['id'] == id);
    await _saveList('aaj_pats', patients);
    notifyListeners();
  }

  Future<void> recordPayment(String patId, num amount, String note) async {
    final idx = patients.indexWhere((e) => e['id'] == patId);
    if (idx == -1 || amount <= 0) return;
    final p = patients[idx];
    p['paidAmount'] = ((p['paidAmount'] ?? 0) as num) + amount;
    await _saveList('aaj_pats', patients);
    await addTx('in', amount, 'دفعة مريض', DateTime.now().toIso8601String().substring(0, 10), '${p['name']}${note.isNotEmpty ? ' • $note' : ''}');
  }

  // ===== PROCEDURES & PRICES (ل.س جديدة) =====
  List<ToothProcMeta> get allProcedures => [
        ...kBuiltInProcedures,
        ...customProcs.map((c) => ToothProcMeta(
              key: (c['key'] ?? '').toString(),
              label: (c['label'] ?? '').toString(),
              bg: AppColors.goldSoft,
              stroke: AppColors.goldText,
              custom: true,
            )),
      ];

  String procLabel(String key) {
    final found = allProcedures.where((e) => e.key == key);
    return found.isNotEmpty ? found.first.label : key;
  }

  Future<void> setProcPrice(String key, num price) async {
    procPrices[key] = price;
    final enc = jsonEncode(procPrices);
    await _prefs?.setString(_k('aaj_prices'), enc);
    _pushCloud('aaj_prices', enc);
    notifyListeners();
  }

  Future<void> addCustomProcedure(String name, num price) async {
    final key = 'cust_${DateTime.now().millisecondsSinceEpoch}';
    customProcs.add({'key': key, 'label': name.trim()});
    await _saveList('aaj_cprocs', customProcs);
    await setProcPrice(key, price);
  }

  Future<void> deleteCustomProcedure(String key) async {
    customProcs.removeWhere((e) => e['key'] == key);
    await _saveList('aaj_cprocs', customProcs);
    notifyListeners();
  }

  Future<void> setDebtThreshold(num val) async {
    debtThreshold = val < 0 ? 0 : val;
    await _prefs?.setDouble(_k('aaj_dthresh'), debtThreshold.toDouble());
    _pushCloud('aaj_dthresh', debtThreshold.toDouble().toString());
    notifyListeners();
  }

  // ===== APPOINTMENTS & QR BOOKING =====
  Future<void> addAppointment(String name, String phone, String date, String time, String note) async {
    final p = ensurePatient(name, phone, note);
    appointments.insert(0, {
      'id': 'ap_${DateTime.now().millisecondsSinceEpoch}',
      'patientId': p['id'],
      'name': p['name'],
      'phone': normDigits(phone),
      'date': date,
      'time': time,
      'note': note,
      'status': 'booked',
    });
    await _saveList('aaj_appts', appointments);
    await syncPublicBusySlots();
    notifyListeners();
  }

  Future<void> updateApptStatus(String id, String status, {String? newDate, String? newTime}) async {
    final idx = appointments.indexWhere((e) => e['id'] == id);
    if (idx == -1) return;
    appointments[idx]['status'] = status;
    if (newDate != null) appointments[idx]['date'] = newDate;
    if (newTime != null) appointments[idx]['time'] = newTime;
    await _saveList('aaj_appts', appointments);
    await syncPublicBusySlots();
    notifyListeners();
  }

  Future<void> deleteAppointment(String id) async {
    appointments.removeWhere((e) => e['id'] == id);
    await _saveList('aaj_appts', appointments);
    await syncPublicBusySlots();
    notifyListeners();
  }

  String apptWhatsAppMessage(Map<String, dynamic> a) {
    final clinic = (currentDoc?['clinic'] ?? 'عيادة عَاج').toString();
    final st = (a['status'] ?? 'booked').toString();
    final note = (a['note'] ?? '').toString();
    if (st == 'cancelled') {
      return 'مرحباً ${a['name']}، نعتذر منك لقد أُلغي الموعد المقرر يوم ${a['date']} الساعة ${a['time']} في $clinic.';
    }
    if (st == 'postponed') {
      return 'مرحباً ${a['name']}، لقد تم تأجيل موعدك في $clinic إلى يوم ${a['date']} الساعة ${a['time']}${note.isNotEmpty ? ' ($note)' : ''}.';
    }
    return 'مرحباً ${a['name']}، لديك معاينة في $clinic وموعدها محجوز باسمك يوم ${a['date']} الساعة ${a['time']}${note.isNotEmpty ? ' ($note)' : ''}.';
  }

  String get bookingUrl =>
      '${AppConst.bookingBaseUrl}?doc=${Uri.encodeComponent(_docId)}&clinic=${Uri.encodeComponent((currentDoc?['clinic'] ?? 'عيادة عَاج').toString())}';

  Future<void> saveBookingCfg(String from, String to, int slotMin) async {
    bookingCfg = {'from': from, 'to': to, 'slotMin': slotMin, 'days': [0, 1, 2, 3, 4, 6]};
    final enc = jsonEncode(bookingCfg);
    await _prefs?.setString(_k('aaj_bkcfg'), enc);
    _pushCloud('aaj_bkcfg', enc);
    await syncPublicBusySlots();
    notifyListeners();
  }

  Future<void> syncPublicBusySlots() async {
    if (!firebaseReady || _db == null || currentDoc == null) return;
    final busy = appointments.where((a) => a['status'] != 'cancelled').map((a) => '${a['date']} ${a['time']}').toList();
    try {
      await _db!.collection('smilecare_public_bookings').doc(_docId).set({
        'clinic': currentDoc!['clinic'] ?? 'عيادة عَاج',
        'doctorName': currentDoc!['name'] ?? '',
        'from': bookingCfg['from'] ?? '09:00',
        'to': bookingCfg['to'] ?? '17:00',
        'slotMin': bookingCfg['slotMin'] ?? 30,
        'days': bookingCfg['days'] ?? [0, 1, 2, 3, 4, 6],
        'busySlots': busy,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> approveRequest(Map<String, dynamic> req) async {
    await addAppointment(
      (req['name'] ?? '').toString(),
      (req['phone'] ?? '').toString(),
      (req['date'] ?? '').toString(),
      (req['time'] ?? '').toString(),
      (req['note'] ?? '').toString(),
    );
    pendingRequests.removeWhere((e) => e['_id'] == req['_id']);
    notifyListeners();
    if (firebaseReady && _db != null) {
      await _db!.collection('smilecare_doctors').doc(_docId).collection('booking_requests').doc(req['_id']).update({'status': 'approved'});
    }
  }

  Future<void> rejectRequest(String reqId) async {
    pendingRequests.removeWhere((e) => e['_id'] == reqId);
    notifyListeners();
    if (firebaseReady && _db != null) {
      await _db!.collection('smilecare_doctors').doc(_docId).collection('booking_requests').doc(reqId).update({'status': 'rejected'});
    }
  }

  // ===== CLINIC INVENTORY (العيادة) =====
  Future<void> addInventoryItem(String name, String qty, String status, String note) async {
    inventory.insert(0, {
      'id': 'inv_${DateTime.now().millisecondsSinceEpoch}',
      'name': name.trim(),
      'qty': qty.trim(),
      'status': status,
      'note': note.trim(),
    });
    await _saveList('aaj_inv', inventory);
    notifyListeners();
  }

  Future<void> toggleInventory(String id) async {
    final idx = inventory.indexWhere((e) => e['id'] == id);
    if (idx == -1) return;
    inventory[idx]['status'] = inventory[idx]['status'] == 'needed' ? 'available' : 'needed';
    await _saveList('aaj_inv', inventory);
    notifyListeners();
  }

  Future<void> deleteInventory(String id) async {
    inventory.removeWhere((e) => e['id'] == id);
    await _saveList('aaj_inv', inventory);
    notifyListeners();
  }

  @override
  void dispose() {
    _docSub?.cancel();
    _reqSub?.cancel();
    super.dispose();
  }
}
