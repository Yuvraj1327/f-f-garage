import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/models/experience.dart';
import 'package:ff_garage/data/repositories/experience_repository.dart';

HomeBanner banner({
  String id = 'bn1',
  String title = 'Monsoon service offer',
  String? subtitle = 'Get your ride ready',
  String? ctaLabel = 'Book now',
  BannerDestination destination = BannerDestination.services,
  String? serviceId,
}) =>
    HomeBanner(
      id: id,
      title: title,
      subtitle: subtitle,
      ctaLabel: ctaLabel,
      destination: destination,
      serviceId: serviceId,
    );

Faq faq({
  String id = 'f1',
  String question = 'How do I pay?',
  String answer = '20% now and the rest after the service.',
}) =>
    Faq(id: id, question: question, answer: answer);

AvailableCoupon coupon({
  String code = 'SAVE10',
  String discountType = 'percent',
  double value = 10,
  double min = 300,
  String? description = 'Ten percent off',
  DateTime? endsAt,
}) =>
    AvailableCoupon(
      code: code,
      description: description,
      discountType: discountType,
      discountValue: value,
      minOrderAmount: min,
      endsAt: endsAt,
    );

SavedAddress address({
  String id = 'a1',
  String label = 'Home',
  bool isDefault = false,
}) =>
    SavedAddress(
      id: id,
      label: label,
      addressLine: '12 MG Road',
      city: 'Bhopal',
      pincode: '462001',
      isDefault: isDefault,
    );

MaintenanceReminder reminder({
  String id = 'r1',
  String vehicleId = 'v1',
  ReminderTask task = ReminderTask.oilChange,
  String title = 'Engine oil change',
  DateTime? due,
  bool notify = true,
  DateTime? completedAt,
}) =>
    MaintenanceReminder(
      id: id,
      vehicleId: vehicleId,
      task: task,
      title: title,
      dueDate: due ?? DateTime(2099, 1, 15),
      notify: notify,
      completedAt: completedAt,
    );

PaymentHistoryItem paymentItem({
  String id = 'p1',
  String bookingId = 'b1',
  String code = 'FF-000001',
  String kind = 'advance',
  PaymentStatus status = PaymentStatus.successful,
  double amount = 99.8,
}) =>
    PaymentHistoryItem(
      id: id,
      bookingId: bookingId,
      bookingCode: code,
      serviceName: 'General Service',
      kind: kind,
      status: status,
      amount: amount,
      method: 'upi',
      transactionId: 'pay_abc123',
      paidAt: DateTime.utc(2026, 10, 21, 10),
      createdAt: DateTime.utc(2026, 10, 21, 10),
    );

/// Stands in for banners, FAQs, addresses, reminders, coupons and histories.
/// Everything starts empty, like a fresh install. Set [error] to fail calls.
class FakeExperienceRepository implements ExperienceRepository {
  List<HomeBanner> bannerList = [];
  List<Faq> faqList = [];
  List<AvailableCoupon> couponList = [];
  List<PaymentHistoryItem> payments = [];
  List<SavedAddress> addressList = [];
  List<MaintenanceReminder> reminderList = [];
  VehicleHistory history = const VehicleHistory(items: []);
  ApiException? error;
  int _next = 100;

  void _check() {
    if (error != null) throw error!;
  }

  @override
  Future<List<HomeBanner>> banners() async {
    _check();
    return [...bannerList];
  }

  @override
  Future<List<Faq>> faqs() async {
    _check();
    return [...faqList];
  }

  @override
  Future<List<AvailableCoupon>> availableCoupons() async {
    _check();
    return [...couponList];
  }

  @override
  Future<List<PaymentHistoryItem>> paymentHistory() async {
    _check();
    return [...payments];
  }

  @override
  Future<VehicleHistory> vehicleHistory(String vehicleId) async {
    _check();
    return history;
  }

  @override
  Future<List<SavedAddress>> addresses() async {
    _check();
    return [...addressList];
  }

  @override
  Future<SavedAddress> addAddress({
    required String label,
    required String addressLine,
    required String city,
    required String pincode,
    String? landmark,
    String? state,
    double? latitude,
    double? longitude,
    bool makeDefault = false,
  }) async {
    _check();
    final saved = SavedAddress(
      id: 'a${_next++}',
      label: label.trim(),
      addressLine: addressLine.trim(),
      city: city.trim(),
      pincode: pincode,
      isDefault: makeDefault || addressList.isEmpty,
    );
    addressList.add(saved);
    return saved;
  }

  @override
  Future<SavedAddress> updateAddress(
    String id, {
    required String label,
    required String addressLine,
    required String city,
    required String pincode,
    String? landmark,
    String? state,
  }) async {
    _check();
    final i = addressList.indexWhere((a) => a.id == id);
    addressList[i] = SavedAddress(
      id: id,
      label: label.trim(),
      addressLine: addressLine.trim(),
      city: city.trim(),
      pincode: pincode,
      isDefault: addressList[i].isDefault,
    );
    return addressList[i];
  }

  @override
  Future<SavedAddress> setDefaultAddress(String id) async {
    _check();
    addressList = [
      for (final a in addressList)
        SavedAddress(
          id: a.id,
          label: a.label,
          addressLine: a.addressLine,
          city: a.city,
          pincode: a.pincode,
          isDefault: a.id == id,
        ),
    ];
    return addressList.firstWhere((a) => a.id == id);
  }

  @override
  Future<void> deleteAddress(String id) async {
    _check();
    addressList.removeWhere((a) => a.id == id);
  }

  @override
  Future<List<MaintenanceReminder>> reminders() async {
    _check();
    return [...reminderList];
  }

  @override
  Future<MaintenanceReminder> addReminder({
    required String vehicleId,
    required ReminderTask task,
    required String title,
    required DateTime dueDate,
    String? notes,
    bool notify = true,
  }) async {
    _check();
    final saved = reminder(
      id: 'r${_next++}',
      vehicleId: vehicleId,
      task: task,
      title: title.trim(),
      due: dueDate,
      notify: notify,
    );
    reminderList.add(saved);
    return saved;
  }

  MaintenanceReminder _replace(String id, MaintenanceReminder Function(MaintenanceReminder) f) {
    final i = reminderList.indexWhere((r) => r.id == id);
    reminderList[i] = f(reminderList[i]);
    return reminderList[i];
  }

  @override
  Future<MaintenanceReminder> setReminderNotify(String id, bool notify) async {
    _check();
    return _replace(
      id,
      (r) => reminder(
        id: r.id,
        vehicleId: r.vehicleId,
        task: r.task,
        title: r.title,
        due: r.dueDate,
        notify: notify,
        completedAt: r.completedAt,
      ),
    );
  }

  @override
  Future<MaintenanceReminder> completeReminder(String id) async {
    _check();
    return _replace(
      id,
      (r) => reminder(
        id: r.id,
        vehicleId: r.vehicleId,
        task: r.task,
        title: r.title,
        due: r.dueDate,
        notify: r.notify,
        completedAt: DateTime(2026, 12, 7),
      ),
    );
  }

  @override
  Future<MaintenanceReminder> reopenReminder(String id) async {
    _check();
    return _replace(
      id,
      (r) => reminder(
        id: r.id,
        vehicleId: r.vehicleId,
        task: r.task,
        title: r.title,
        due: r.dueDate,
        notify: r.notify,
      ),
    );
  }

  @override
  Future<void> deleteReminder(String id) async {
    _check();
    reminderList.removeWhere((r) => r.id == id);
  }

  // Admin: not used by customer screens.
  @override
  Future<List<HomeBanner>> adminBanners() async {
    _check();
    return [...bannerList];
  }

  /// Banner saves the admin screen made, in order (id null = created).
  final List<({String? id, Map<String, dynamic> body})> bannerSaves = [];
  final List<String> deletedBanners = [];

  @override
  Future<HomeBanner> saveBanner(String? id, Map<String, dynamic> body) async {
    _check();
    bannerSaves.add((id: id, body: body));
    final old = id == null ? null : bannerList.firstWhere((b) => b.id == id);
    final saved = HomeBanner(
      id: id ?? 'banner-${_next++}',
      title: (body['title'] as String?) ?? old!.title,
      subtitle: body.containsKey('subtitle')
          ? body['subtitle'] as String?
          : old?.subtitle,
      ctaLabel: body.containsKey('cta_label')
          ? body['cta_label'] as String?
          : old?.ctaLabel,
      imageUrl: body.containsKey('image_url')
          ? body['image_url'] as String?
          : old?.imageUrl,
      destination: body['destination'] == null
          ? (old?.destination ?? BannerDestination.services)
          : BannerDestination.fromApiValue(body['destination'] as String),
      isActive: (body['is_active'] as bool?) ?? old?.isActive ?? true,
      displayOrder: (body['display_order'] as int?) ?? old?.displayOrder ?? 0,
    );
    final index = bannerList.indexWhere((b) => b.id == saved.id);
    if (index < 0) {
      bannerList = [...bannerList, saved];
    } else {
      bannerList = [...bannerList]..[index] = saved;
    }
    return saved;
  }

  @override
  Future<void> deleteBanner(String id) async {
    _check();
    deletedBanners.add(id);
    bannerList = bannerList.where((b) => b.id != id).toList();
  }

  @override
  Future<List<Faq>> adminFaqs() async => faqList;

  @override
  Future<Faq> saveFaq(String? id, Map<String, dynamic> body) =>
      throw UnimplementedError();

  @override
  Future<void> deleteFaq(String id) => throw UnimplementedError();
}
