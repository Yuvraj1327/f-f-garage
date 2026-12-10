import 'enums.dart';
import 'json_reader.dart';

DateTime? _dateTime(Map<String, dynamic> json, String key) {
  final text = JsonReader.optionalString(json, key);
  if (text == null || text.isEmpty) return null;
  final parsed = DateTime.tryParse(text);
  if (parsed == null) {
    throw FormatException('Expected "$key" to be a date-time, got $text');
  }
  return parsed.toLocal();
}

/// Where a home banner's button leads.
enum BannerDestination {
  services,
  bookings,
  garage,
  offers,
  support,
  service;

  static BannerDestination fromApiValue(String value) =>
      BannerDestination.values.firstWhere(
        (d) => d.name == value,
        orElse: () => BannerDestination.services,
      );
}

/// A promotional banner an admin set up (`GET /banners`).
class HomeBanner {
  const HomeBanner({
    required this.id,
    required this.title,
    required this.destination,
    this.subtitle,
    this.imageUrl,
    this.ctaLabel,
    this.serviceId,
    this.isActive = true,
    this.displayOrder = 0,
  });

  factory HomeBanner.fromJson(Map<String, dynamic> json) => HomeBanner(
        id: JsonReader.string(json, 'id'),
        title: JsonReader.string(json, 'title'),
        subtitle: JsonReader.optionalString(json, 'subtitle'),
        imageUrl: JsonReader.optionalString(json, 'image_url'),
        ctaLabel: JsonReader.optionalString(json, 'cta_label'),
        destination: BannerDestination.fromApiValue(
          JsonReader.string(json, 'destination'),
        ),
        serviceId: JsonReader.optionalString(json, 'service_id'),
        isActive: json['is_active'] != false,
        displayOrder: JsonReader.optionalInteger(json, 'display_order') ?? 0,
      );

  final String id;
  final String title;
  final String? subtitle;
  final String? imageUrl;
  final String? ctaLabel;
  final BannerDestination destination;
  final String? serviceId;
  final bool isActive;
  final int displayOrder;
}

/// An address the customer saved (`/addresses`).
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.addressLine,
    required this.city,
    required this.pincode,
    required this.isDefault,
    this.landmark,
    this.state,
    this.latitude,
    this.longitude,
  });

  factory SavedAddress.fromJson(Map<String, dynamic> json) => SavedAddress(
        id: JsonReader.string(json, 'id'),
        label: JsonReader.string(json, 'label'),
        addressLine: JsonReader.string(json, 'address_line'),
        landmark: JsonReader.optionalString(json, 'landmark'),
        city: JsonReader.string(json, 'city'),
        state: JsonReader.optionalString(json, 'state'),
        pincode: JsonReader.string(json, 'pincode'),
        latitude: JsonReader.optionalDouble(json, 'latitude'),
        longitude: JsonReader.optionalDouble(json, 'longitude'),
        isDefault: json['is_default'] == true,
      );

  final String id;
  final String label;
  final String addressLine;
  final String? landmark;
  final String city;
  final String? state;
  final String pincode;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  /// "12 MG Road, Bhopal 462001" for a single line.
  String get oneLine =>
      [
        addressLine,
        if (landmark != null && landmark!.isNotEmpty) landmark!,
        city,
      ].join(', ') +
      ' $pincode';
}

/// An FAQ an admin wrote (`GET /support/faqs`).
class Faq {
  const Faq({
    required this.id,
    required this.question,
    required this.answer,
    this.isActive = true,
    this.displayOrder = 0,
  });

  factory Faq.fromJson(Map<String, dynamic> json) => Faq(
        id: JsonReader.string(json, 'id'),
        question: JsonReader.string(json, 'question'),
        answer: JsonReader.string(json, 'answer'),
        isActive: json['is_active'] != false,
        displayOrder: JsonReader.optionalInteger(json, 'display_order') ?? 0,
      );

  final String id;
  final String question;
  final String answer;
  final bool isActive;
  final int displayOrder;
}

/// What a maintenance reminder is for.
enum ReminderTask {
  generalService('general_service', 'General servicing'),
  oilChange('oil_change', 'Engine oil change'),
  brakeCheck('brake_check', 'Brake inspection'),
  batteryCheck('battery_check', 'Battery check'),
  chainMaintenance('chain_maintenance', 'Chain maintenance'),
  other('other', 'Other');

  const ReminderTask(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ReminderTask fromApiValue(String value) => ReminderTask.values
      .firstWhere((t) => t.apiValue == value, orElse: () => ReminderTask.other);
}

/// A reminder the customer set for one of their vehicles (`/reminders`).
class MaintenanceReminder {
  const MaintenanceReminder({
    required this.id,
    required this.vehicleId,
    required this.task,
    required this.title,
    required this.dueDate,
    required this.notify,
    this.notes,
    this.completedAt,
  });

  factory MaintenanceReminder.fromJson(Map<String, dynamic> json) =>
      MaintenanceReminder(
        id: JsonReader.string(json, 'id'),
        vehicleId: JsonReader.string(json, 'vehicle_id'),
        task: ReminderTask.fromApiValue(JsonReader.string(json, 'task')),
        title: JsonReader.string(json, 'title'),
        notes: JsonReader.optionalString(json, 'notes'),
        dueDate: JsonReader.date(json, 'due_date'),
        notify: JsonReader.boolean(json, 'notify'),
        completedAt: _dateTime(json, 'completed_at'),
      );

  final String id;
  final String vehicleId;
  final ReminderTask task;
  final String title;
  final String? notes;
  final DateTime dueDate;
  final bool notify;
  final DateTime? completedAt;

  bool get isDone => completedAt != null;

  /// Not done and the date has passed (compared by calendar day).
  bool isOverdue(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return !isDone && dueDate.isBefore(today);
  }
}

/// A coupon the customer can still use (`GET /coupons`). The discount for a
/// real order is only ever worked out by the server.
class AvailableCoupon {
  const AvailableCoupon({
    required this.code,
    required this.discountType,
    required this.discountValue,
    required this.minOrderAmount,
    this.description,
    this.maxDiscount,
    this.startsAt,
    this.endsAt,
  });

  factory AvailableCoupon.fromJson(Map<String, dynamic> json) =>
      AvailableCoupon(
        code: JsonReader.string(json, 'code'),
        description: JsonReader.optionalString(json, 'description'),
        discountType: JsonReader.string(json, 'discount_type'),
        discountValue: JsonReader.money(json, 'discount_value'),
        maxDiscount: JsonReader.optionalMoney(json, 'max_discount'),
        minOrderAmount: JsonReader.money(json, 'min_order_amount'),
        startsAt: _dateTime(json, 'starts_at'),
        endsAt: _dateTime(json, 'ends_at'),
      );

  final String code;
  final String? description;
  final String discountType;
  final double discountValue;
  final double? maxDiscount;
  final double minOrderAmount;
  final DateTime? startsAt;
  final DateTime? endsAt;

  bool get isPercent => discountType == 'percent';

  String get offerLabel {
    final value = discountValue == discountValue.roundToDouble()
        ? discountValue.toStringAsFixed(0)
        : discountValue.toStringAsFixed(2);
    return isPercent ? '$value% off' : '₹$value off';
  }
}

/// A spare part or oil the customer approved during a service.
class HistoryPart {
  const HistoryPart({required this.name, required this.amount});

  factory HistoryPart.fromJson(Map<String, dynamic> json) => HistoryPart(
        name: JsonReader.string(json, 'name'),
        amount: JsonReader.money(json, 'amount'),
      );

  final String name;
  final double amount;
}

/// One booking in a vehicle's service history.
class VehicleHistoryItem {
  const VehicleHistoryItem({
    required this.bookingId,
    required this.bookingCode,
    required this.serviceName,
    required this.packageName,
    required this.status,
    required this.scheduledDate,
    required this.totalAmount,
    required this.amountPaid,
    required this.partsReplaced,
    this.completedAt,
  });

  factory VehicleHistoryItem.fromJson(Map<String, dynamic> json) =>
      VehicleHistoryItem(
        bookingId: JsonReader.string(json, 'booking_id'),
        bookingCode: JsonReader.string(json, 'booking_code'),
        serviceName: JsonReader.string(json, 'service_name'),
        packageName: JsonReader.string(json, 'package_name'),
        status: BookingStatus.fromApiValue(JsonReader.string(json, 'status')),
        scheduledDate: JsonReader.date(json, 'scheduled_date'),
        completedAt: _dateTime(json, 'completed_at'),
        totalAmount: JsonReader.money(json, 'total_amount'),
        amountPaid: JsonReader.money(json, 'amount_paid'),
        partsReplaced: JsonReader.objectList(
          json,
          'parts_replaced',
          HistoryPart.fromJson,
        ),
      );

  final String bookingId;
  final String bookingCode;
  final String serviceName;
  final String packageName;
  final BookingStatus status;
  final DateTime scheduledDate;
  final DateTime? completedAt;
  final double totalAmount;
  final double amountPaid;
  final List<HistoryPart> partsReplaced;
}

class VehicleHistory {
  const VehicleHistory({required this.items, this.lastServiceDate});

  factory VehicleHistory.fromJson(Map<String, dynamic> json) => VehicleHistory(
        items: JsonReader.objectList(
          json,
          'items',
          VehicleHistoryItem.fromJson,
        ),
        lastServiceDate: json['last_service_date'] == null
            ? null
            : JsonReader.date(json, 'last_service_date'),
      );

  final List<VehicleHistoryItem> items;
  final DateTime? lastServiceDate;
}

/// One line of the customer's payment history (`GET /payments`).
class PaymentHistoryItem {
  const PaymentHistoryItem({
    required this.id,
    required this.bookingId,
    required this.bookingCode,
    required this.serviceName,
    required this.kind,
    required this.status,
    required this.amount,
    required this.createdAt,
    this.method,
    this.receipt,
    this.transactionId,
    this.paidAt,
  });

  factory PaymentHistoryItem.fromJson(Map<String, dynamic> json) =>
      PaymentHistoryItem(
        id: JsonReader.string(json, 'id'),
        bookingId: JsonReader.string(json, 'booking_id'),
        bookingCode: JsonReader.string(json, 'booking_code'),
        serviceName: JsonReader.string(json, 'service_name'),
        kind: JsonReader.string(json, 'kind'),
        status: PaymentStatus.fromApiValue(JsonReader.string(json, 'status')),
        amount: JsonReader.money(json, 'amount'),
        method: JsonReader.optionalString(json, 'method'),
        receipt: JsonReader.optionalString(json, 'receipt'),
        transactionId: JsonReader.optionalString(json, 'transaction_id'),
        paidAt: _dateTime(json, 'paid_at'),
        createdAt: _dateTime(json, 'created_at')!,
      );

  final String id;
  final String bookingId;
  final String bookingCode;
  final String serviceName;

  /// 'advance' or 'balance'.
  final String kind;
  final PaymentStatus status;
  final double amount;
  final String? method;
  final String? receipt;
  final String? transactionId;
  final DateTime? paidAt;
  final DateTime createdAt;

  bool get isAdvance => kind == 'advance';

  /// When it happened: the payment time if paid, else the attempt time.
  DateTime get date => paidAt ?? createdAt;
}
