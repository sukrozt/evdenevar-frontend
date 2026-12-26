import 'package:flutter/material.dart';
import '../emoji.dart';
import '../models/location.dart';
import '../models/room.dart';
import '../services/api_service.dart';
import '../services/backup_files.dart';
import '../services/local_api_service.dart';
import '../widgets/app_background.dart';
import '../widgets/expiry_banner.dart';
import '../widgets/message_view.dart';
import '../widgets/name_dialog.dart';
import 'item_actions.dart';
import 'item_search_screen.dart';
import 'shopping_list_screen.dart';

class InventoryScreen extends StatefulWidget {
  final ApiService? api;

  const InventoryScreen({super.key, this.api});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> with ItemActions {
  @override
  late final ApiService api = widget.api ?? ApiService.forThisDevice();

  @override
  List<Location> locations = [];
  int? _locationId;
  int? _roomId;

  static const _tabHeight = 56.0;

  bool isLoadingLocations = true;
  bool _locationsFailed = false;

  Location? get _location => locations.where((l) => l.id == _locationId).firstOrNull;
  Room? get _room => _location?.rooms.where((r) => r.id == _roomId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  /// Reloads everything, keeping the current selection where it still exists.
  Future<void> _loadLocations() async {
    setState(() => isLoadingLocations = true);
    final loaded = await attempt('Mekanlar yüklenemedi', () async {
      var fetched = await api.fetchLocations();
      if (fetched.isEmpty) {
        await api.createDefaultLocationAndRoom();
        fetched = await api.fetchLocations();
      }
      locations = fetched;
    });
    if (!mounted) return;
    setState(() {
      isLoadingLocations = false;
      _locationsFailed = !loaded;
    });
    if (loaded) {
      _select(_locationId, _roomId);
      await reloadItems();
    }
  }

  /// Falls back to the first location or room when an id no longer exists.
  void _select(int? locationId, [int? roomId]) {
    setState(() {
      _locationId = locationId;
      _locationId = (_location ?? locations.firstOrNull)?.id;
      _roomId = roomId;
      _roomId = (_room ?? _location?.rooms.firstOrNull)?.id;
    });
  }

  Future<String?> _askName(String title, String label, [String initialName = '']) {
    return showDialog<String>(
      context: context,
      builder: (context) => NameDialog(title: title, label: label, initialName: initialName),
    );
  }

  Future<void> _addLocation() async {
    final name = await _askName('Yeni mekan ekle', 'Mekanın adı');
    if (name == null || !mounted) return;
    final added = await attempt('Mekan eklenemedi', () async {
      _locationId = (await api.addLocation(name)).id;
    });
    if (added && mounted) await _loadLocations();
  }

  Future<void> _addRoom() async {
    final location = _location;
    if (location == null) return;
    final name = await _askName('Yeni oda ekle', 'Odanın adı');
    if (name == null || !mounted) return;
    final added = await attempt('Oda eklenemedi', () async {
      _roomId = (await api.addRoom(name, location.id)).id;
    });
    if (added && mounted) await _loadLocations();
  }

  Future<void> _renameLocation(Location location) async {
    final name = await _askName('Mekanın adını değiştir', 'Mekanın adı', location.name);
    if (name == null || !mounted) return;
    final renamed = await attempt(
      'Mekanın adı değiştirilemedi',
      () => api.renameLocation(location.id, name),
    );
    if (renamed && mounted) await _loadLocations();
  }

  Future<void> _renameRoom(Room room) async {
    final name = await _askName('Odanın adını değiştir', 'Odanın adı', room.name);
    if (name == null || !mounted) return;
    final renamed = await attempt(
      'Odanın adı değiştirilemedi',
      () => api.renameRoom(room.id, name),
    );
    if (renamed && mounted) await _loadLocations();
  }

  Future<void> _deleteLocation(Location location) async {
    const warning = 'Bu mekandaki tüm odalar ve eşyalar da silinecek.';
    if (!await confirmDelete(location.name, warning: warning)) return;
    final deleted = await attempt('Mekan silinemedi', () => api.deleteLocation(location.id));
    if (deleted && mounted) await _loadLocations();
  }

  Future<void> _deleteRoom(Room room) async {
    const warning = 'Bu odadaki tüm eşyalar da silinecek.';
    if (!await confirmDelete(room.name, warning: warning)) return;
    final deleted = await attempt('Oda silinemedi', () => api.deleteRoom(room.id));
    if (deleted && mounted) await _loadLocations();
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
    // Items may have been changed there.
    if (mounted) await reloadItems();
  }

  void _openSearch() => _open(ItemSearchScreen(api: api, locations: locations));

  void _openExpiring(Room room) => _open(
    ItemSearchScreen(
      api: api,
      locations: locations,
      roomId: room.id,
      initialFilter: ItemFilter.expiring,
    ),
  );

  Future<void> _backUp(LocalApiService local) async {
    try {
      await shareBackup(await local.exportBackup());
    } catch (e) {
      debugPrint('Backup failed: $e');
      if (mounted) showMessage('Yedek alınamadı');
    }
  }

  Future<void> _restore(LocalApiService local) async {
    final String? text;
    final int count;
    try {
      text = await pickBackup();
      if (text == null) return;
      count = LocalApiService.countItems(text);
    } catch (e) {
      debugPrint('Opening a backup failed: $e');
      if (mounted) showMessage(e is ApiException ? e.message : 'Dosya açılamadı');
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yedek geri yüklensin mi?'),
        content: Text('Yedekte $count eşya var. Telefondaki her şeyin yerine geçecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Geri yükle'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (await attempt('Yedek geri yüklenemedi', () => local.restoreBackup(text!)) && mounted) {
      await _loadLocations();
      if (mounted) showMessage('Yedek geri yüklendi');
    }
  }

  Widget _buildMenu(Location? location, Room? room) {
    final api = this.api;
    return PopupMenuButton<VoidCallback>(
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        PopupMenuItem(value: _loadLocations, child: const Text('🔄 Yenile')),
        PopupMenuItem(value: _addLocation, child: const Text('🏠 Mekan ekle')),
        if (location != null) ...[
          PopupMenuItem(value: _addRoom, child: const Text('🚪 Oda ekle')),
          if (room != null) ...[
            PopupMenuItem(
              value: () => _renameRoom(room),
              child: const Text('✏️ Bu odanın adını değiştir'),
            ),
            PopupMenuItem(value: () => _deleteRoom(room), child: const Text('🗑️ Bu odayı sil')),
          ],
          PopupMenuItem(
            value: () => _renameLocation(location),
            child: const Text('✏️ Bu mekanın adını değiştir'),
          ),
          PopupMenuItem(
            value: () => _deleteLocation(location),
            child: const Text('🗑️ Bu mekanı sil'),
          ),
        ],
        if (api is LocalApiService) ...[
          PopupMenuItem(value: () => _backUp(api), child: const Text('💾 Yedek al')),
          PopupMenuItem(value: () => _restore(api), child: const Text('📂 Yedeği geri yükle')),
        ],
      ],
    );
  }

  PreferredSizeWidget _buildRoomTabs(Location location) {
    final rooms = location.rooms;
    final selected = rooms.indexWhere((r) => r.id == _roomId);
    return PreferredSize(
      preferredSize: const Size.fromHeight(_tabHeight + 2),
      child: Row(
        children: [
          Expanded(
            child: DefaultTabController(
              // A new controller is needed whenever the set of rooms changes.
              key: ValueKey('${location.id}:${rooms.map((r) => r.id).join(',')}'),
              length: rooms.length,
              initialIndex: selected < 0 ? 0 : selected,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.white,
                indicatorWeight: 4,
                dividerColor: Colors.transparent,
                onTap: (index) => _select(location.id, rooms[index].id),
                tabs: [
                  for (final room in rooms)
                    Tab(
                      height: _tabHeight,
                      child: Row(
                        children: [
                          Text(roomEmoji(room.name), style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 8),
                          Text(room.name),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white70),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _addRoom,
              icon: const Icon(Icons.add),
              label: const Text('Oda ekle'),
            ),
          ),
        ],
      ),
    );
  }

  /// Every location with its name, and a button that says what it adds.
  Widget _buildLocationBar(Location current) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final location in locations)
                        ChoiceChip(
                          avatar: Text(locationEmoji(location.name)),
                          showCheckmark: false,
                          label: Text(location.name),
                          labelStyle: Theme.of(context).textTheme.bodyLarge,
                          padding: const EdgeInsets.all(10),
                          selected: location.id == current.id,
                          onSelected: (_) {
                            if (location.id != _locationId) _select(location.id);
                          },
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: _addLocation,
                  icon: const Icon(Icons.add),
                  label: const Text('Mekan ekle'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItems(Room room) {
    final roomItems = items?.where((item) => item.roomId == room.id).toList();
    if (roomItems == null) {
      return itemsFailed
          ? MessageView.retry(message: 'Eşyalar yüklenemedi.', onRetry: reloadItems)
          : const Center(child: CircularProgressIndicator());
    }
    if (roomItems.isEmpty) {
      return MessageView(
        icon: Icons.inventory_2_outlined,
        message: 'Bu odada eşya yok.',
        actionLabel: 'İlk eşyayı ekle',
        onAction: () => addItem(room.id),
      );
    }
    final expiring = filterItems(roomItems, '', ItemFilter.expiring, DateTime.now());
    return RefreshIndicator(
      onRefresh: reloadItems,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Keeps the last item's buttons clear of the floating button.
        padding: const EdgeInsets.only(top: 6, bottom: 116),
        children: [
          if (expiring.isNotEmpty) ExpiryBanner(items: expiring, onTap: () => _openExpiring(room)),
          for (final item in roomItems) buildItemTile(item),
        ],
      ),
    );
  }

  Widget _buildBody(Room? room) {
    if (locations.isEmpty) {
      return _locationsFailed
          ? MessageView.retry(message: 'Mekanlar yüklenemedi.', onRetry: _loadLocations)
          : const MessageView(icon: Icons.home_outlined, message: 'Hiç mekan yok.');
    }
    if (room != null) return _buildItems(room);
    return MessageView(
      icon: Icons.meeting_room_outlined,
      message: 'Bu mekanda henüz oda yok.',
      actionLabel: 'İlk odayı ekle',
      onAction: _addRoom,
    );
  }

  /// The main actions, within reach of the thumb on every room.
  Widget _buildMainActions(Room? room, int toBuy) {
    final colors = Theme.of(context).colorScheme;

    Widget action(Widget icon, String label, VoidCallback onPressed, {bool main = false}) {
      return FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: main ? colors.primary : colors.primaryContainer,
          foregroundColor: main ? colors.onPrimary : colors.onPrimaryContainer,
          minimumSize: const Size.fromHeight(76),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        onPressed: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 36, child: Center(child: icon)),
            // Shrinks on narrow phones instead of being cut off.
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              flex: 5,
              child: action(
                Badge.count(
                  count: toBuy,
                  isLabelVisible: toBuy > 0,
                  largeSize: 22,
                  offset: const Offset(14, -4),
                  textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 14),
                  child: const Text('🛒', style: TextStyle(fontSize: 26)),
                ),
                'Alışveriş listesi',
                () => _open(ShoppingListScreen(api: api, locations: locations)),
                main: true,
              ),
            ),
            // Both need a room to put the new items in.
            if (room != null) ...[
              Expanded(
                flex: 4,
                child: action(
                  const Text('🍲', style: TextStyle(fontSize: 26)),
                  'Tariften ekle',
                  openRecipe,
                ),
              ),
              Expanded(
                flex: 4,
                child: action(const Icon(Icons.add, size: 32), 'Eşya ekle', () => addItem(room.id)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingLocations) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final location = _location;
    final room = _room;
    final toBuy = shoppingList(items ?? []).length;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: headerColors,
            ),
          ),
          child: SizedBox.expand(),
        ),
        title: const Row(
          children: [
            ExcludeSemantics(child: Text('🏡', style: TextStyle(fontSize: 32))),
            SizedBox(width: 12),
            Flexible(
              child: Text(
                'Evde Ne Var',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Ara',
            onPressed: locations.isEmpty ? null : _openSearch,
          ),
          _buildMenu(location, room),
        ],
        bottom: location == null ? null : _buildRoomTabs(location),
      ),
      body: AppBackground(child: _buildBody(room)),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: location == null ? null : _buildMainActions(room, toBuy),
      bottomNavigationBar: location == null ? null : _buildLocationBar(location),
    );
  }
}
