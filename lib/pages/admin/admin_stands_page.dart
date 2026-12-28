import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/product_image_url.dart';

import 'admin_stand_form_page.dart';

class AdminStandsPage extends StatefulWidget {
  final ApiService api;

  const AdminStandsPage({super.key, required this.api});

  @override
  State<AdminStandsPage> createState() => _AdminStandsPageState();
}

class _AdminStandsPageState extends State<AdminStandsPage> {
  final _searchController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _future;

  String _filter = 'all';
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _future = _loadStands();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // =====================================
  // HELPER DATA
  // =====================================

  String _text(dynamic value, [String fallback = '-']) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? fallback : text;
  }

  int? _number(dynamic value) {
    return int.tryParse(value?.toString() ?? '');
  }

  bool? _bool(dynamic value) {
    final text = value.toString().toLowerCase();

    if (text == '1' || text == 'true') return true;
    if (text == '0' || text == 'false') return false;

    return null;
  }

  bool _isActive(Map<String, dynamic> stand) {
    return _bool(stand['is_active']) == true;
  }

  bool _isOpen(Map<String, dynamic> stand) {
    return _isActive(stand) && _bool(stand['is_open']) == true;
  }

  List<Map<String, dynamic>> _rows(dynamic result) {
    if (result is List) {
      return result
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (result is Map) {
      for (final key in ['stands', 'items', 'data']) {
        if (result[key] is List) {
          return _rows(result[key]);
        }
      }

      if (result['data'] is Map) {
        return _rows(result['data']);
      }
    }

    throw const FormatException('Format data stand tidak sesuai.');
  }

  // =====================================
  // LOAD DATA STAND
  // =====================================

  Future<List<Map<String, dynamic>>> _loadStands() async {
    final result = await widget.api.request('admin_get_stands');

    final stands = _rows(result);

    stands.sort(
      (a, b) => (_number(a['stand_number']) ?? 0).compareTo(
        _number(b['stand_number']) ?? 0,
      ),
    );

    return stands;
  }

  Future<void> _refresh() async {
    if (!mounted) return;

    final future = _loadStands();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  // =====================================
  // SNACKBAR
  // =====================================

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  // =====================================
  // TAMBAH STAND / AKUN
  // =====================================

  Future<void> _openForm({int? standId, String? standName}) async {
    if (_opening) return;

    setState(() {
      _opening = true;
    });

    try {
      final result = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => AdminStandFormPage(
            api: widget.api,
            standId: standId,
            standName: standName,
          ),
        ),
      );

      if (!mounted) return;

      if (result == true) {
        _message(
          standId == null
              ? 'Stand berhasil ditambahkan.'
              : 'Akun penjual berhasil dibuat.',
        );
      }

      await _refresh();
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  void _createAccount(Map<String, dynamic> stand) {
    final id = _number(stand['id']);

    if (id == null || id <= 0) {
      _message('ID stand tidak valid.');
      return;
    }

    _openForm(standId: id, standName: _text(stand['name']));
  }

  // =====================================
  // FILTER STAND
  // =====================================

  List<Map<String, dynamic>> _filteredStands(
    List<Map<String, dynamic>> stands,
  ) {
    final keyword = _searchController.text.trim().toLowerCase();

    return stands.where((stand) {
      final searchable =
          [stand['stand_number'], stand['name'], stand['description']]
              .map((value) {
                return _text(value, '').toLowerCase();
              })
              .join(' ');

      final matchesSearch = keyword.isEmpty || searchable.contains(keyword);

      final bool matchesFilter;

      switch (_filter) {
        case 'active':
          matchesFilter = _isActive(stand);
          break;

        case 'inactive':
          matchesFilter = _bool(stand['is_active']) == false;
          break;

        case 'open':
          matchesFilter = _isOpen(stand);
          break;

        case 'closed':
          matchesFilter = _isActive(stand) && _bool(stand['is_open']) == false;
          break;

        default:
          matchesFilter = true;
      }

      return matchesSearch && matchesFilter;
    }).toList();
  }

  void _changeFilter(String filter) {
    setState(() {
      _filter = filter;
    });
  }

  // =====================================
  // HEADER
  // =====================================

  Widget _header() {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -65,
            right: -45,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                  size: 38,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Manajemen Stand',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Kelola stand kantin dan buat akun '
                  'untuk masing-masing penjual.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _opening ? null : () => _openForm(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(0, 46),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Tambah Stand'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATISTIC CARD
  // =====================================

  Widget _statCard({
    required String title,
    required int value,
    required IconData icon,
    required Color color,
    required String filter,
  }) {
    final selected = _filter == filter;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _changeFilter(selected ? 'all' : filter),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 23),
              ),
              const SizedBox(height: 14),
              Text(
                '$value',
                style: TextStyle(
                  color: color,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // RESPONSIVE GRID
  // =====================================

  Widget _responsiveGrid(List<Widget> children, {bool statistics = false}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = statistics
            ? constraints.maxWidth >= 720
                  ? 4
                  : constraints.maxWidth >= 280
                  ? 2
                  : 1
            : constraints.maxWidth >= 1050
            ? 3
            : constraints.maxWidth >= 640
            ? 2
            : 1;

        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }

  // =====================================
  // STATISTIK
  // =====================================

  Widget _statistics(List<Map<String, dynamic>> stands) {
    final active = stands.where(_isActive).length;
    final open = stands.where(_isOpen).length;

    final inactive = stands
        .where((stand) => _bool(stand['is_active']) == false)
        .length;

    return _responsiveGrid([
      _statCard(
        title: 'Total Stand',
        value: stands.length,
        icon: Icons.storefront_outlined,
        color: AppColors.primary,
        filter: 'all',
      ),
      _statCard(
        title: 'Stand Aktif',
        value: active,
        icon: Icons.verified_outlined,
        color: AppColors.successDark,
        filter: 'active',
      ),
      _statCard(
        title: 'Sedang Buka',
        value: open,
        icon: Icons.door_front_door_outlined,
        color: AppColors.infoDark,
        filter: 'open',
      ),
      _statCard(
        title: 'Stand Nonaktif',
        value: inactive,
        icon: Icons.block_rounded,
        color: AppColors.error,
        filter: 'inactive',
      ),
    ], statistics: true);
  }

  // =====================================
  // SEARCH BAR
  // =====================================

  Widget _searchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nomor atau nama stand...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  setState(() {
                    _searchController.clear();
                  });
                },
                icon: const Icon(Icons.close_rounded),
              ),
      ),
    );
  }

  // =====================================
  // FILTER CHIPS
  // =====================================

  Widget _filters() {
    const filters = {
      'all': 'Semua',
      'active': 'Aktif',
      'open': 'Buka',
      'closed': 'Tutup',
      'inactive': 'Nonaktif',
    };

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final entry in filters.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: _filter == entry.key,
            showCheckmark: false,
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _filter == entry.key
                  ? Colors.white
                  : AppColors.textSecondary,
            ),
            side: BorderSide(
              color: _filter == entry.key
                  ? AppColors.primary
                  : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            onSelected: (_) => _changeFilter(entry.key),
          ),
      ],
    );
  }

  // =====================================
  // STATUS BADGE
  // =====================================

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _activeBadge(Map<String, dynamic> stand) {
    final active = _bool(stand['is_active']);

    return _badge(
      active == null
          ? 'Aktivasi tidak diketahui'
          : active
          ? 'Aktif'
          : 'Nonaktif',
      active == null
          ? AppColors.textSecondary
          : active
          ? AppColors.successDark
          : AppColors.error,
    );
  }

  Widget _openBadge(Map<String, dynamic> stand) {
    final open = _bool(stand['is_open']);

    if (_bool(stand['is_active']) == false) {
      return _badge('Tidak beroperasi', AppColors.textSecondary);
    }

    return _badge(
      open == null
          ? 'Status tidak diketahui'
          : open
          ? 'Buka'
          : 'Tutup',
      open == true ? AppColors.successDark : AppColors.textSecondary,
    );
  }

  // =====================================
  // FOTO STAND
  // =====================================

  Widget _standImage(Map<String, dynamic> stand) {
    final imageUrl = _text(stand['image_url'], '');

    const placeholder = ColoredBox(
      color: AppColors.primarySoft,
      child: Center(
        child: Icon(
          Icons.storefront_rounded,
          color: AppColors.primary,
          size: 32,
        ),
      ),
    );

    return SizedBox(
      width: 66,
      height: 66,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: imageUrl.isEmpty
            ? placeholder
            : Image.network(
                resolveProductImage(imageUrl),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return placeholder;
                },
              ),
      ),
    );
  }

  // =====================================
  // INFORMASI RINGKAS
  // =====================================

  Widget _metric({
    required String label,
    required dynamic value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(height: 10),
          Text(
            _text(value),
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STAND CARD
  // =====================================

  Widget _standCard(Map<String, dynamic> stand) {
    final totalAccounts = _number(stand['total_accounts']);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _standImage(stand),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STAND ${_text(stand['stand_number'])}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _text(stand['name']),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [_activeBadge(stand), _openBadge(stand)],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _text(stand['description'], 'Belum ada deskripsi stand.'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const Divider(height: 30),
          Row(
            children: [
              Expanded(
                child: _metric(
                  label: 'Total Produk',
                  value: stand['total_products'],
                  icon: Icons.inventory_2_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _metric(
                  label: 'Akun Penjual',
                  value: stand['total_accounts'],
                  icon: Icons.people_outline_rounded,
                ),
              ),
            ],
          ),
          if (totalAccounts == 0) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.warningDark,
                    size: 19,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Stand belum memiliki akun penjual.',
                      style: TextStyle(
                        color: AppColors.warningDark,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _opening ? null : () => _createAccount(stand),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
              label: const Text('Tambah Akun Penjual'),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // EMPTY STATE
  // =====================================

  Widget _emptyState(bool noStands) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(
            noStands ? Icons.storefront_outlined : Icons.search_off_rounded,
            size: 65,
            color: AppColors.primary,
          ),
          const SizedBox(height: 18),
          Text(
            noStands ? 'Belum Ada Stand' : 'Stand Tidak Ditemukan',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(
            noStands
                ? 'Tambahkan stand pertama Kantin Untag.'
                : 'Coba gunakan kata kunci atau filter lain.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: _opening
                ? null
                : noStands
                ? () => _openForm()
                : () {
                    setState(() {
                      _filter = 'all';
                      _searchController.clear();
                    });
                  },
            child: Text(noStands ? 'Tambah Stand' : 'Reset Filter'),
          ),
        ],
      ),
    );
  }

  // =====================================
  // ERROR STATE
  // =====================================

  Widget _errorState(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.primary,
              size: 56,
            ),
            const SizedBox(height: 20),
            const Text(
              'Gagal Memuat Stand',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              message.replaceFirst('Exception: ', ''),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // BUILD PAGE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        title: const Text('Kelola Stand'),
        actions: [
          IconButton(
            tooltip: 'Perbarui Stand',
            onPressed: _opening ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _errorState(snapshot.error.toString());
          }

          final stands = snapshot.data ?? [];
          final filtered = _filteredStands(stands);

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _header(),
                        const SizedBox(height: 24),
                        const Text(
                          'Ringkasan Stand',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _statistics(stands),
                        const SizedBox(height: 24),
                        _searchBar(),
                        const SizedBox(height: 12),
                        _filters(),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Daftar Stand',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              '${filtered.length} stand',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (filtered.isEmpty)
                          _emptyState(stands.isEmpty)
                        else
                          _responsiveGrid([
                            for (final stand in filtered) _standCard(stand),
                          ]),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
