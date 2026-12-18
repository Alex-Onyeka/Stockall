import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/main.dart';
import 'package:stockall/services/easy_staff_login_service.dart';

/// Settings tile for managing which PIN staffs appear on this device's
/// Easy Staff Login screen.
class ManageEasyStaffLoginTile extends StatefulWidget {
  const ManageEasyStaffLoginTile({super.key});

  @override
  State<ManageEasyStaffLoginTile> createState() =>
      _ManageEasyStaffLoginTileState();
}

class _ManageEasyStaffLoginTileState extends State<ManageEasyStaffLoginTile> {
  int _savedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  Future<void> _loadCount() async {
    final saved = await EasyStaffLoginService().getSavedStaffs();
    if (mounted) {
      setState(() => _savedCount = saved.length);
    }
  }

  Future<void> _openDialog() async {
    await showManageEasyStaffLoginDialog(context: context);
    await _loadCount();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);

    return NavListTileDesktopAlt(
      height: 18,
      action: _openDialog,
      title: 'Manage Easy Staff Login',
      icon: Icons.badge_outlined,
      endWidget:
          _savedCount > 0
              ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$_savedCount Added',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b5.fontSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800,
                  ),
                ),
              )
              : null,
    );
  }
}

Future<void> showManageEasyStaffLoginDialog({
  required BuildContext context,
}) async {
  final theme = returnTheme(context, listen: false);
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return _ManageEasyStaffLoginDialog(theme: theme);
    },
  );
}

class _ManageEasyStaffLoginDialog extends StatefulWidget {
  final dynamic theme;
  const _ManageEasyStaffLoginDialog({required this.theme});

  @override
  State<_ManageEasyStaffLoginDialog> createState() =>
      _ManageEasyStaffLoginDialogState();
}

class _ManageEasyStaffLoginDialogState
    extends State<_ManageEasyStaffLoginDialog> {
  final _service = EasyStaffLoginService();
  final _searchController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  List<EasyStaffItem> _shopStaffs = const [];
  final Map<String, EasyStaffItem> _selectedByKey = {};

  String _keyFor(EasyStaffItem s) =>
      s.userId.isNotEmpty ? s.userId : s.username.trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        _service.fetchCurrentShopPinStaffs(),
        _service.getSavedStaffs(),
      ]);
      final shopStaffs = results[0];
      final savedStaffs = results[1];

      if (!mounted) return;
      _selectedByKey.clear();
      final shopByKey = {for (final s in shopStaffs) _keyFor(s): s};
      for (final saved in savedStaffs) {
        final key = _keyFor(saved);
        // Refresh metadata (name/role/username) if still in the current shop.
        _selectedByKey[key] = shopByKey[key] ?? saved;
      }

      setState(() {
        _shopStaffs = shopStaffs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Could not load staffs right now. Please try again.';
      });
    }
  }

  void _toggleStaff(EasyStaffItem staff) {
    final key = _keyFor(staff);
    setState(() {
      if (_selectedByKey.containsKey(key)) {
        _selectedByKey.remove(key);
      } else {
        _selectedByKey[key] = staff;
      }
    });
  }

  void _selectAllShopStaffs() {
    setState(() {
      for (final s in _shopStaffs) {
        _selectedByKey[_keyFor(s)] = s;
      }
    });
  }

  void _clearAllSelected() {
    setState(() {
      _selectedByKey.clear();
    });
  }

  Future<void> _handleSave() async {
    if (_isSaving || _isLoading) return;
    setState(() => _isSaving = true);
    await _service.saveStaffs(_selectedByKey.values.toList());
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final query = _searchController.text.trim().toLowerCase();

    // Combine current shop PIN staffs + any previously saved staffs not in current shop
    // so users can also remove stale/other-shop entries cleanly.
    final shopKeys = _shopStaffs.map(_keyFor).toSet();
    final extraSaved =
        _selectedByKey.entries
            .where((e) => !shopKeys.contains(e.key))
            .map((e) => e.value)
            .toList();

    final allItems = [..._shopStaffs, ...extraSaved];
    final filtered =
        query.isEmpty
            ? allItems
            : allItems.where((s) {
              return s.fullName.toLowerCase().contains(query) ||
                  s.username.toLowerCase().contains(query) ||
                  s.role.toLowerCase().contains(query);
            }).toList();

    return DialogTemplate(
      theme: theme,
      title: 'Manage Easy Staff Login',
      message:
          'Select the username & PIN staffs to display on this device\'s PIN login screen.',
      actionButtonText: _isSaving ? 'Saving...' : 'Save',
      cancelText: 'Close',
      action: _handleSave,
      widget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isSaving) ...[
            LinearProgressIndicator(
              color: theme.lightModeColor.prColor200,
              backgroundColor: Colors.grey.shade200,
            ),
            const SizedBox(height: 10),
          ],
          if (!_isLoading && allItems.isNotEmpty) ...[
            Row(
              children: [
                Text(
                  '${_selectedByKey.length} of ${allItems.length} selected',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const Spacer(),
                if (_shopStaffs.isNotEmpty)
                  TextButton(
                    onPressed: _isSaving ? null : _selectAllShopStaffs,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Add All',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (_selectedByKey.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: _isSaving ? null : _clearAllSelected,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Clear All',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (allItems.length > 5) ...[
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search staff by name, username, or role...',
                  hintStyle: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade500,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: Colors.grey.shade600,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              ),
            )
          else if (_errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.red.shade800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: _loadData,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (filtered.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.people_outline_rounded,
                    size: 28,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    allItems.isEmpty
                        ? 'No username & PIN staff accounts found in this shop.'
                        : 'No matching staffs found.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    for (final staff in filtered)
                      Builder(
                        builder: (context) {
                          final key = _keyFor(staff);
                          final isAdded = _selectedByKey.containsKey(key);
                          final isFromOtherShop = !shopKeys.contains(key);

                          return Material(
                            color:
                                isAdded
                                    ? theme.lightModeColor.prColor200
                                        .withValues(alpha: 0.06)
                                    : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              mouseCursor: SystemMouseCursors.click,
                              onTap:
                                  _isSaving ? null : () => _toggleStaff(staff),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color:
                                        isAdded
                                            ? theme.lightModeColor.prColor200
                                            : Colors.grey.shade300,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 17,
                                      backgroundColor: theme
                                          .lightModeColor
                                          .prColor200
                                          .withValues(alpha: 0.14),
                                      child: Text(
                                        staff.initials,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color:
                                              theme.lightModeColor.prColor200,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            staff.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  theme.mobileTexts.b3.fontSize,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.grey.shade900,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            isFromOtherShop &&
                                                    (staff.shopName ?? '')
                                                        .isNotEmpty
                                                ? '${staff.role} • @${staff.username} • ${staff.shopName}'
                                                : '${staff.role} • @${staff.username}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  theme.mobileTexts.b5.fontSize,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            isAdded
                                                ? Colors.green.withValues(
                                                  alpha: 0.14,
                                                )
                                                : Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isAdded
                                                ? Icons.check_rounded
                                                : Icons.add_rounded,
                                            size: 14,
                                            color:
                                                isAdded
                                                    ? Colors.green.shade800
                                                    : Colors.grey.shade700,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            isAdded ? 'Added' : 'Add',
                                            style: TextStyle(
                                              fontSize:
                                                  theme.mobileTexts.b5.fontSize,
                                              fontWeight: FontWeight.bold,
                                              color:
                                                  isAdded
                                                      ? Colors.green.shade800
                                                      : Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
