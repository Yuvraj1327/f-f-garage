import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/app_nav.dart';
import '../../../core/widgets/brand_logo.dart' show BrandAssets;
import '../../../core/widgets/brand_ui.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/service_icon.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/driver.dart';
import '../../../data/models/enums.dart';
import '../../../data/providers/data_providers.dart';
import '../providers/booking_providers.dart';
import '../../payment/presentation/payment_widgets.dart';
import '../../home/presentation/home_style.dart';
import 'booking_stepper.dart';
import 'booking_widgets.dart';

const int _pageSize = 20;

/// The customer's bookings, newest first, with a status filter and
/// "Load more" paging.
class BookingHistoryScreen extends ConsumerStatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  ConsumerState<BookingHistoryScreen> createState() =>
      _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends ConsumerState<BookingHistoryScreen> {
  BookingFilter _filter = BookingFilter.all;
  List<Booking> _items = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  /// Ignores answers to requests that were superseded (filter changed, refresh).
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    // After the first frame, so the loading state is drawn before the request starts.
    Future.microtask(_reload);
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(bookingRepositoryProvider).list(
            statuses: _filter.statuses,
            limit: _pageSize,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = page.items;
        _total = page.total;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = errorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading) return;
    final generation = _generation;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(bookingRepositoryProvider).list(
            statuses: _filter.statuses,
            limit: _pageSize,
            offset: _items.length,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = [..._items, ...page.items];
        _total = page.total;
      });
    } catch (error) {
      if (!mounted) return;
      showSnack(context, errorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _loadingMore = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Something was booked, changed or cancelled elsewhere: reload.
    ref.listen<int>(bookingsRefreshProvider, (_, __) => _reload());
    final s = headerScale(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      bottomNavigationBar: navFor(ref, NavTab.bookings),
      body: Column(
        children: [
          PageHeader(
            compact: true,
            bottomPadding: 10,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'My Bookings',
                          style: TextStyle(
                            fontSize: 24 * s,
                            fontWeight: FontWeight.w800,
                            color: dark ? Colors.white : HomeColors.navy,
                          ),
                        ),
                      ),
                      Text(
                        'Track your service bookings',
                        style: TextStyle(
                          fontSize: 13 * s,
                          height: 1.25,
                          color: dark
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
                const HeaderActions(cart: false, compact: true),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              children: [
                for (final filter in BookingFilter.values) ...[
                  if (filter != BookingFilter.values.first)
                    const SizedBox(width: 8),
                  Expanded(
                    child: _FilterTab(
                      label: filter.label,
                      selected: _filter == filter,
                      onTap: () {
                        if (_filter == filter) return;
                        setState(() => _filter = filter);
                        _reload();
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: _buildList(context)),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    if (_loading && _items.isEmpty) {
      return const ListSkeleton();
    }
    if (_error != null && _items.isEmpty) {
      return ErrorView(message: _error!, onRetry: _reload);
    }
    if (_items.isEmpty) {
      return EmptyView(
        icon: Icons.receipt_long_outlined,
        message: _filter == BookingFilter.all
            ? 'You have no bookings yet.'
            : 'No ${_filter.label.toLowerCase()} bookings.',
        action: _filter == BookingFilter.all
            ? FilledButton(
                onPressed: () => context.push(AppRoutes.browseServices),
                child: const Text('Browse services'),
              )
            : null,
      );
    }
    final hasMore = _items.length < _total;
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: _items.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: _loadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton(
                        onPressed: _loadMore,
                        child: const Text('Load more'),
                      ),
              ),
            );
          }
          return _BookingTile(booking: _items[index]);
        },
      ),
    );
  }
}

/// One of the status tabs: solid blue with white text when selected, white
/// with a light outline otherwise.
class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ChoiceChip(
      label: SizedBox(
        width: double.infinity,
        child: Text(label, textAlign: TextAlign.center, maxLines: 1),
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: HomeColors.blue,
      backgroundColor: dark ? const Color(0xFF1C1F24) : Colors.white,
      elevation: selected ? 3 : 0,
      shadowColor: const Color(0x331D4ED8),
      side: BorderSide(color: selected ? HomeColors.blue : HomeColors.border),
      padding: const EdgeInsets.symmetric(vertical: 8),
      labelStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color:
            selected ? Colors.white : (dark ? Colors.white : HomeColors.navy),
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _BookingTile extends ConsumerWidget {
  const _BookingTile({required this.booking});

  final Booking booking;

  bool get _inFlight => const {
        BookingStatus.pendingPayment,
        BookingStatus.confirmed,
        BookingStatus.assigned,
        BookingStatus.onTheWay,
        BookingStatus.inProgress,
      }.contains(booking.status);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final navy = dark ? null : HomeColors.navy;
    final open = () => context.push(AppRoutes.booking(booking.id));
    return HomeCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      radius: 20,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('booking-${booking.id}'),
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      booking.vehicleType == VehicleType.bike
                          ? BrandAssets.bike
                          : BrandAssets.scooter,
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, __, ___) => ServiceThumb(
                        category: booking.serviceName,
                        size: 84,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.serviceName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: navy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        BookingStatusChip(status: booking.status),
                        const SizedBox(height: 2),
                        Text(booking.code, style: textTheme.bodySmall),
                        if (booking.vehicleLine != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.two_wheeler,
                                  size: 17, color: scheme.onSurfaceVariant),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  booking.vehicleLine!,
                                  key: ValueKey('vehicle-line-${booking.id}'),
                                  style: textTheme.bodyMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.event_outlined,
                                size: 17, color: scheme.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${formatDate(booking.date)} • ${booking.timeLabel}',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatMoney(booking.totalAmount),
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: HomeColors.blue,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          bookingProgressLine(booking),
                          key: ValueKey('progress-line-${booking.id}'),
                          style: textTheme.bodySmall,
                        ),
                        if (booking.payment != null)
                          Text(
                            paymentSummaryLine(booking.payment!),
                            key: ValueKey('payment-line-${booking.id}'),
                            style: textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: navy),
                ],
              ),
            ),
          ),
          if (booking.driver != null && _inFlight)
            _MechanicRow(driver: booking.driver!),
          if (_inFlight) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: BookingStepper(status: booking.status),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: FilledButton(
                key: ValueKey('view-details-${booking.id}'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: HomeColors.blue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: open,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('View Details'),
                      SizedBox(width: 6),
                      Icon(Icons.chevron_right, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Assigned Mechanic - Rohit Kumar" with round call and WhatsApp buttons.
class _MechanicRow extends ConsumerWidget {
  const _MechanicRow({required this.driver});

  final DriverSummary driver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final phone = driver.phone;
    Future<void> launch(Future<bool> Function() action, String failure) async {
      if (!await action() && context.mounted) showSnack(context, failure);
    }

    Widget round(IconData icon, String tooltip, VoidCallback onTap) => Material(
          color: dark ? const Color(0xFF262A31) : Colors.white,
          elevation: 2,
          shadowColor: const Color(0x331D4ED8),
          borderRadius: BorderRadius.circular(12),
          child: IconButton(
            tooltip: tooltip,
            style: IconButton.styleFrom(
              minimumSize: const Size(46, 46),
              fixedSize: const Size(46, 46),
            ),
            color: HomeColors.blue,
            icon: Icon(icon, size: 22),
            onPressed: onTap,
          ),
        );
    return Container(
      key: ValueKey('mechanic-row-${driver.label}'),
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1F24) : const Color(0xFFF4F8FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: dark ? const Color(0xFF2E333B) : HomeColors.border),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: HomeColors.softBlue,
                foregroundColor: HomeColors.blue,
                child: Icon(Icons.person, size: 26),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Assigned Mechanic', style: textTheme.bodySmall),
                Text(
                  driver.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: dark ? null : HomeColors.navy,
                  ),
                ),
              ],
            ),
          ),
          if (phone != null && phone.isNotEmpty) ...[
            round(
              Icons.call,
              'Call ${driver.label}',
              () => launch(
                () => ref.read(contactLauncherProvider).call(phone),
                'Could not open the phone. Call $phone.',
              ),
            ),
            const SizedBox(width: 8),
            round(
              Icons.chat_bubble_outline,
              'WhatsApp ${driver.label}',
              () => launch(
                () => ref.read(contactLauncherProvider).whatsapp(phone),
                'Could not open WhatsApp. Message $phone.',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
