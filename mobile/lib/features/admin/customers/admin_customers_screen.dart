import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/providers/data_providers.dart';
import '../presentation/admin_scaffold.dart';

/// Which customers the list shows.
enum _Filter {
  all('All', null, null),
  active('Active', true, null),
  disabled('Disabled', false, null),
  booked('Has bookings', null, true),
  never('Never booked', null, false);

  const _Filter(this.label, this.isActive, this.hasBookings);

  final String label;
  final bool? isActive;
  final bool? hasBookings;
}

enum _Sort {
  newest('newest', 'Newest first'),
  name('name', 'Name A-Z'),
  bookings('bookings', 'Most bookings'),
  spent('spent', 'Highest spend');

  const _Sort(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

/// Every customer, from `GET /admin/customers`: search by name, email or phone,
/// filter, sort, and open one for their bookings and spending.
class AdminCustomersScreen extends ConsumerStatefulWidget {
  const AdminCustomersScreen({super.key});

  @override
  ConsumerState<AdminCustomersScreen> createState() =>
      _AdminCustomersScreenState();
}

class _AdminCustomersScreenState extends ConsumerState<AdminCustomersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.newest;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted && text.trim() != _query) {
        setState(() => _query = text.trim());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      section: AdminSection.customers,
      actions: [
        PopupMenuButton<_Sort>(
          key: const ValueKey('customers-sort'),
          tooltip: 'Sort',
          icon: const Icon(Icons.sort),
          initialValue: _sort,
          onSelected: (value) => setState(() => _sort = value),
          itemBuilder: (_) => [
            for (final s in _Sort.values)
              PopupMenuItem(
                key: ValueKey('sort-${s.name}'),
                value: s,
                child: Text(s.label),
              ),
          ],
        ),
      ],
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                key: const ValueKey('customers-search'),
                controller: _search,
                onChanged: _onSearch,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search name, email or phone',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            SizedBox(
              height: 52,
              child: ListView(
                key: const ValueKey('customer-filters'),
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  for (final f in _Filter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterPill(
                        key: ValueKey('customer-filter-${f.name}'),
                        label: f.label,
                        selected: f == _filter,
                        onSelected: () => setState(() => _filter = f),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PagedList<AdminCustomer>(
                resetKey: (_query, _filter, _sort),
                emptyIcon: Icons.groups_outlined,
                emptyMessage: _query.isNotEmpty || _filter != _Filter.all
                    ? 'No customers match.'
                    : 'No customers yet. They appear when people sign up.',
                loadMoreKey: const ValueKey('customers-load-more'),
                fetch: (offset, limit) async {
                  final page = await ref
                      .read(adminManagementRepositoryProvider)
                      .customers(
                        query: _query,
                        active: _filter.isActive,
                        hasBookings: _filter.hasBookings,
                        sort: _sort.apiValue,
                        limit: limit,
                        offset: offset,
                      );
                  return PagedResult(items: page.items, total: page.total);
                },
                headerBuilder: (context, total, _) => Text(
                  '$total customer${total == 1 ? '' : 's'}',
                  key: const ValueKey('customers-total'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                itemBuilder: (context, c) => _CustomerCard(customer: c),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer});

  final AdminCustomer customer;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final contact = [
      if (customer.email != null) customer.email!,
      if (customer.phone != null) customer.phone!,
    ].join('  ·  ');
    return Card(
      key: ValueKey('customer-${customer.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.adminCustomer(customer.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  child:
                      Text(customer.displayName.substring(0, 1).toUpperCase()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            customer.displayName,
                            style: textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!customer.isActive) ...[
                          const SizedBox(width: 8),
                          const StatusBadge(
                              label: 'Disabled', tone: BadgeTone.danger),
                        ],
                      ],
                    ),
                    if (contact.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(contact,
                          style: textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      customer.bookingsCount == 0
                          ? 'No bookings yet'
                          : '${customer.bookingsCount} booking'
                              '${customer.bookingsCount == 1 ? '' : 's'}'
                              '  ·  ${formatMoney(customer.totalSpent)} spent',
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
