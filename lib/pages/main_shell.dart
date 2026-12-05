
import 'package:flutter/material.dart';

import 'dashboard_page.dart';
import 'home_page.dart';
import 'members_page.dart';
import 'loans_page.dart';
import 'account_settings_page.dart';
import 'transaction_categories_page.dart';
import 'budget_page.dart';
import 'report_page.dart';

import '../services/household_service.dart';

/// Kerangka utama aplikasi dengan empat menu navigasi.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  late final Future<Map<String, dynamic>?> _householdFuture;

  @override
  void initState() {
    super.initState();
    _householdFuture = HouseholdService.getMyHousehold();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _householdFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || snapshot.data == null) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Gagal mengambil informasi rumah tangga.\n'
                  '${snapshot.error ?? ''}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        final isOwner = snapshot.data!['role'] == 'owner';

        final List<Widget> pages = [
          const DashboardPage(),
          const HomePage(),
          const ReportPage(),
        ];

        final safeIndex = _index.clamp(0, 3);

        return Scaffold(
          body: safeIndex == 3
              ? MoreMenuPage(isOwner: isOwner)
              : pages[safeIndex],
          bottomNavigationBar: NavigationBar(
            selectedIndex: safeIndex,
            onDestinationSelected: (index) {
              setState(() {
                _index = index;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Transaksi',
              ),
              NavigationDestination(
                icon: Icon(Icons.analytics_outlined),
                selectedIcon: Icon(Icons.analytics),
                label: 'Laporan',
              ),
              NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view),
                label: 'Lainnya',
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Halaman menu tambahan.
class MoreMenuPage extends StatelessWidget {
  final bool isOwner;

  const MoreMenuPage({
    super.key,
    required this.isOwner,
  });

  void _openPage(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => page,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Lainnya',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // HEADER
          Text(
            'Semua Fitur',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Akses fitur tambahan pengelolaan keuangan rumah tangga.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),

          const SizedBox(height: 28),

          // FITUR KEUANGAN
          const _MenuSectionTitle(
            title: 'KEUANGAN',
            subtitle: 'Kelola pinjaman dan anggaran',
          ),

          const SizedBox(height: 12),

          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.15,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _MenuGridCard(
                icon: Icons.handshake_outlined,
                title: 'Pinjaman & Piutang',
                subtitle: 'Kelola cicilan',
                onTap: () {
                  _openPage(context, const LoansPage());
                },
              ),
              _MenuGridCard(
                icon: Icons.pie_chart_outline,
                title: 'Anggaran',
                subtitle: 'Anggaran bulanan',
                onTap: () {
                  _openPage(context, const BudgetPage());
                },
              ),
            ],
          ),

          // FITUR KHUSUS OWNER
          if (isOwner) ...[
            const SizedBox(height: 28),

            const _MenuSectionTitle(
              title: 'PENGELOLAAN RUMAH TANGGA',
              subtitle: 'Pengaturan khusus pemilik rumah tangga',
            ),

            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _MenuGridCard(
                  icon: Icons.family_restroom_outlined,
                  title: 'Anggota',
                  subtitle: 'Kelola anggota',
                  onTap: () {
                    _openPage(context, const MembersPage());
                  },
                ),
                _MenuGridCard(
                  icon: Icons.account_balance_outlined,
                  title: 'Rekening',
                  subtitle: 'Kelola rekening',
                  onTap: () {
                    _openPage(context, const AccountSettingsPage());
                  },
                ),
                _MenuGridCard(
                  icon: Icons.category_outlined,
                  title: 'Kategori',
                  subtitle: 'Kelola kategori',
                  onTap: () {
                    _openPage(
                      context,
                      const TransactionCategoriesPage(),
                    );
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Judul kelompok menu.
class _MenuSectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _MenuSectionTitle({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

/// Kartu menu berbentuk grid.
class _MenuGridCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuGridCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  size: 25,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
