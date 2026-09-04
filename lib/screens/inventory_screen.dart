import 'package:flutter/material.dart';
import '../models/location.dart';
import '../models/item.dart';
import '../services/api_service.dart';
import '../widgets/add_item_dialog.dart';
import '../widgets/add_location_dialog.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> with TickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  
  List<Location> locations = [];
  int currentLocationIndex = 0;
  List<Item> items = [];
  
  bool isLoadingLocations = true;
  bool isLoadingItems = false;
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    setState(() => isLoadingLocations = true);
    try {
      final fetchedLocations = await _apiService.fetchLocations();
      
      if (fetchedLocations.isEmpty) {
        await _apiService.createDefaultLocationAndRoom();
        final defaults = await _apiService.fetchLocations();
        _updateLocations(defaults);
      } else {
        _updateLocations(fetchedLocations);
      }
    } catch (e) {
      debugPrint("Error fetching locations: $e");
      setState(() => isLoadingLocations = false);
    }
  }

  void _updateLocations(List<Location> newLocations) {
    setState(() {
      locations = newLocations;
      if (currentLocationIndex >= locations.length) {
        currentLocationIndex = 0;
      }
      _setupTabController();
    });
  }

  void _setupTabController() {
    if (locations.isEmpty) return;
    
    final currentRooms = locations[currentLocationIndex].rooms;
    
    _tabController?.dispose();
    _tabController = TabController(length: currentRooms.length + 1, vsync: this);
    
    _tabController!.addListener(() {
      if (!_tabController!.indexIsChanging) {
        if (_tabController!.index == currentRooms.length) {
          // Revert selection
          int prevIndex = _tabController!.previousIndex;
          if (prevIndex == currentRooms.length && currentRooms.isNotEmpty) {
            prevIndex = 0;
          }
          _tabController!.index = prevIndex;
          
          _showLocationDialog('Add New Room', 'Room Name', _handleAddRoom);
        } else {
          _loadItemsForCurrentRoom();
        }
      }
    });

    setState(() => isLoadingLocations = false);
    
    if (currentRooms.isNotEmpty) {
      _loadItemsForCurrentRoom();
    } else {
      setState(() => items = []);
    }
  }

  void _onLocationTapped(int index) {
    if (index == locations.length) {
      _showLocationDialog('Add New Location', 'Location Name', _handleAddLocation);
      return;
    }
    if (currentLocationIndex == index) return;
    setState(() => currentLocationIndex = index);
    _setupTabController();
  }

  Future<void> _loadItemsForCurrentRoom() async {
    if (locations.isEmpty) return;
    final currentRooms = locations[currentLocationIndex].rooms;
    if (currentRooms.isEmpty) {
      setState(() => items = []);
      return;
    }

    final roomId = currentRooms[_tabController!.index].id;
    
    setState(() => isLoadingItems = true);
    try {
      final fetchedItems = await _apiService.fetchItemsForRoom(roomId);
      setState(() => items = fetchedItems);
    } catch (e) {
      debugPrint("Error fetching items: $e");
    } finally {
      setState(() => isLoadingItems = false);
    }
  }

  Future<void> _handleAddItem(String name, String amount, String unit, bool isAvailable) async {
    if (locations.isEmpty) return;
    final currentRooms = locations[currentLocationIndex].rooms;
    if (currentRooms.isEmpty) return;

    final roomId = currentRooms[_tabController!.index].id;

    try {
      await _apiService.addItem(name, amount, unit, isAvailable, roomId);
      _loadItemsForCurrentRoom();
    } catch (e) {
      debugPrint("Error adding item: $e");
    }
  }

  Future<void> _handleAddLocation(String name) async {
    try {
      await _apiService.addLocation(name);
      _loadLocations();
    } catch (e) {
      debugPrint("Error adding location: $e");
    }
  }

  Future<void> _handleAddRoom(String name) async {
    if (locations.isEmpty) return;
    final locId = locations[currentLocationIndex].id;
    try {
      await _apiService.addRoom(name, locId);
      _loadLocations();
    } catch (e) {
      debugPrint("Error adding room: $e");
    }
  }

  Future<void> _handleDeleteLocation() async {
    if (locations.isEmpty) return;
    final locId = locations[currentLocationIndex].id;
    try {
      await _apiService.deleteLocation(locId);
      currentLocationIndex = 0;
      _loadLocations();
    } catch (e) {
      debugPrint("Error deleting location: $e");
    }
  }

  Future<void> _handleDeleteRoom() async {
    if (locations.isEmpty) return;
    final currentRooms = locations[currentLocationIndex].rooms;
    if (currentRooms.isEmpty) return;
    final roomId = currentRooms[_tabController!.index].id;
    try {
      await _apiService.deleteRoom(roomId);
      _loadLocations();
    } catch (e) {
      debugPrint("Error deleting room: $e");
    }
  }

  void _showLocationDialog(String title, String label, Function(String) onAdd) {
    showDialog(
      context: context,
      builder: (context) => AddLocationDialog(
        title: title,
        label: label,
        onAdd: onAdd,
      ),
    );
  }

  void _showAddItemDialog() {
    if (locations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a location first.')),
      );
      return;
    }
    if (locations[currentLocationIndex].rooms.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a room to this location first.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AddItemDialog(onAdd: _handleAddItem),
    );
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingLocations) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final currentRooms = locations.isNotEmpty ? locations[currentLocationIndex].rooms : [];
    List<BottomNavigationBarItem> navItems = locations.map((loc) {
      return BottomNavigationBarItem(
        icon: const Icon(Icons.location_on),
        label: loc.name,
      );
    }).toList();
    
    // Add the "+" button at the end
    navItems.add(
      const BottomNavigationBarItem(
        icon: Icon(Icons.add),
        label: 'Add',
      )
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text("Evde Ne Var"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLocations,
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'add_loc') {
                _showLocationDialog('Add New Location', 'Location Name', _handleAddLocation);
              } else if (value == 'add_room') {
                if (locations.isEmpty) return;
                _showLocationDialog('Add New Room', 'Room Name', _handleAddRoom);
              } else if (value == 'del_room') {
                _handleDeleteRoom();
              } else if (value == 'del_loc') {
                _handleDeleteLocation();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'add_loc', child: Text('🏠 Add Location')),
              const PopupMenuItem(value: 'add_room', child: Text('🚪 Add Room')),
              if (currentRooms.isNotEmpty) const PopupMenuItem(value: 'del_room', child: Text('🗑️ Delete Current Room')),
              if (locations.isNotEmpty) const PopupMenuItem(value: 'del_loc', child: Text('🗑️ Delete Current Location')),
            ],
          )
        ],
        bottom: locations.isNotEmpty
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: [
                  ...currentRooms.map((room) => Tab(text: room.name)).toList(),
                  const Tab(icon: Icon(Icons.add)),
                ],
              )
            : null,
      ),
      body: locations.isEmpty 
          ? const Center(child: Text("No locations found."))
          : currentRooms.isEmpty 
              ? const Center(child: Text("No rooms in this location. Add one by tapping the + tab."))
              : isLoadingItems
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                      ? const Center(child: Text("No items in this room."))
                      : ListView.builder(
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return ListTile(
                              title: Text(item.name),
                              subtitle: Text("Amount: ${item.amount} ${item.unit}"),
                              trailing: Icon(
                                item.isAvailable ? Icons.check_circle : Icons.cancel,
                                color: item.isAvailable ? Colors.green : Colors.red,
                              ),
                            );
                          },
                        ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddItemDialog,
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: navItems.length > 1 ? BottomNavigationBar(
        items: navItems,
        currentIndex: currentLocationIndex,
        onTap: _onLocationTapped,
        type: BottomNavigationBarType.fixed,
      ) : null,
    );
  }
}
