import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../models/store_model.dart';
import '../models/address_model.dart';
import '../models/delivery_settings_model.dart';
import '../models/delivery_slot_model.dart';
import '../services/product_service.dart';
import '../services/store_service.dart';
import '../services/delivery_service.dart';
import '../services/address_service.dart';

class StoreDeliveryProvider with ChangeNotifier {
  final StoreService _storeService = StoreService();
  final DeliveryService _deliveryService = DeliveryService();
  final AddressService _addressService = AddressService();

  List<StoreModel> _stores = [];
  StoreModel? _activeStore;
  double _userDistanceKm = 2.4;
  bool _singleStoreMode = false;
  String? _singleStoreId;
  int _stockHideLimit = ProductService.defaultHideLimit;
  bool _hasConfirmedLocation = false;

  List<AddressModel> _addresses = [];
  AddressModel? _selectedAddress;

  DeliverySettingsModel _deliverySettings = DeliverySettingsModel();
  List<DeliverySlotModel> _deliverySlots = DeliverySlotModel.defaultSlots;
  DeliverySlotModel? _selectedSlot;

  bool _isLoading = false;

  static final AddressModel defaultSampleAddress = AddressModel(
    id: 'addr_default_baramati',
    customerId: 'guest_user',
    label: 'Home',
    fullName: 'Customer',
    phone: '9876543210',
    line1: 'Near K MART Store, Yashwant Nagar',
    line2: 'Baramati - Nira Rd',
    city: 'Baramati',
    state: 'Maharashtra',
    pincode: '413102',
    latitude: 18.1508,
    longitude: 74.5779,
    isDefault: true,
  );

  List<StoreModel> get stores => _stores;
  StoreModel? get activeStore => _activeStore;
  double get userDistanceKm => _userDistanceKm;
  bool get singleStoreMode => _singleStoreMode;
  int get stockHideLimit => _stockHideLimit;
  bool get hasConfirmedLocation => _hasConfirmedLocation;

  StoreModel? previewStoreForAddress(AddressModel? address) {
    if (_stores.isEmpty) return _activeStore;
    final lat = address?.latitude ?? defaultSampleAddress.latitude;
    final lng = address?.longitude ?? defaultSampleAddress.longitude;
    return selectNearestStore(
      stores: _stores,
      latitude: lat,
      longitude: lng,
      singleStoreMode: _singleStoreMode,
      singleStoreId: _singleStoreId,
    );
  }
  List<AddressModel> get addresses => _addresses.isNotEmpty ? _addresses : [defaultSampleAddress];
  AddressModel? get selectedAddress => _selectedAddress ?? (_addresses.isNotEmpty ? _addresses.first : defaultSampleAddress);
  DeliverySettingsModel get deliverySettings => _deliverySettings;
  List<DeliverySlotModel> get deliverySlots => _deliverySlots;
  DeliverySlotModel? get selectedSlot => _selectedSlot ?? (_deliverySlots.isNotEmpty ? _deliverySlots.first : null);
  bool get isLoading => _isLoading;

  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.pow(math.sin(dLon / 2), 2);
    return r * 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a));
  }

  static StoreModel? selectNearestStore({
    required List<StoreModel> stores,
    required double latitude,
    required double longitude,
    bool singleStoreMode = false,
    String? singleStoreId,
  }) {
    final activeStores = stores.where((s) => s.active).toList();
    final pool = activeStores.isNotEmpty ? activeStores : stores;
    if (pool.isEmpty) return null;

    if (singleStoreMode && singleStoreId != null && singleStoreId.isNotEmpty) {
      for (final s in pool) {
        if (s.id == singleStoreId) return s;
      }
    }

    final sorted = List<StoreModel>.from(pool)
      ..sort((a, b) {
        final dA = distanceKm(latitude, longitude, a.latitude, a.longitude);
        final dB = distanceKm(latitude, longitude, b.latitude, b.longitude);
        return dA.compareTo(dB);
      });

    for (final s in sorted) {
      if (distanceKm(latitude, longitude, s.latitude, s.longitude) <= s.serviceRadiusKm) {
        return s;
      }
    }
    return sorted.first;
  }

  void _resolveActiveStoreForAddress(AddressModel? address) {
    if (_stores.isEmpty) return;
    final lat = address?.latitude ?? defaultSampleAddress.latitude;
    final lng = address?.longitude ?? defaultSampleAddress.longitude;
    final resolved = selectNearestStore(
      stores: _stores,
      latitude: lat,
      longitude: lng,
      singleStoreMode: _singleStoreMode,
      singleStoreId: _singleStoreId,
    );
    if (resolved != null) {
      _activeStore = resolved;
      _userDistanceKm = distanceKm(lat, lng, resolved.latitude, resolved.longitude);
    }
  }

  StoreDeliveryProvider() {
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    _isLoading = true;
    notifyListeners();

    try {
      final results = await Future.wait([
        _storeService.fetchStores(),
        _deliveryService.fetchDeliverySettings(),
        _deliveryService.fetchDeliverySlots(),
        _storeService.fetchSystemConfig(),
      ]);

      _stores = results[0] as List<StoreModel>;
      final sysCfg = results[3] as StoreSystemConfig;
      _singleStoreMode = sysCfg.singleStoreMode;
      _singleStoreId = sysCfg.singleStoreId;
      _stockHideLimit = sysCfg.hideLimit;

      _resolveActiveStoreForAddress(selectedAddress);

      _deliverySettings = results[1] as DeliverySettingsModel;
      _deliverySlots = results[2] as List<DeliverySlotModel>;
      if (_deliverySlots.isNotEmpty) {
        _selectedSlot = _deliverySlots.first;
      }
    } catch (e) {
      debugPrint('[StoreDeliveryProvider] loadInitialData error: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadCustomerAddresses(
    String customerId, {
    String? customerName,
    String? customerPhone,
  }) async {
    if (customerId.isEmpty) return;

    // Immediately clear any previous account's addresses before fetching new customer data
    _addresses = [];
    _selectedAddress = null;
    notifyListeners();

    try {
      final list = await _addressService.fetchAddresses(customerId);
      _addresses = list;
      if (list.isNotEmpty) {
        _selectedAddress = list.firstWhere(
          (a) => a.isDefault,
          orElse: () => list.first,
        );
        _hasConfirmedLocation = true;
      } else {
        final effectiveName = (customerName != null && customerName.trim().isNotEmpty)
            ? customerName.trim()
            : 'Customer';
        final effectivePhone = (customerPhone != null && customerPhone.trim().isNotEmpty)
            ? customerPhone.trim()
            : '9876543210';
        final defaultBaramati = AddressModel(
          id: 'addr_default_baramati',
          customerId: customerId,
          label: 'Home',
          fullName: effectiveName,
          phone: effectivePhone,
          line1: 'Near K MART Store, Yashwant Nagar',
          line2: 'Baramati - Nira Rd',
          city: 'Baramati',
          state: 'Maharashtra',
          pincode: '413102',
          latitude: 18.1508,
          longitude: 74.5779,
          isDefault: true,
        );
        _addresses = [defaultBaramati];
        _selectedAddress = defaultBaramati;
        _hasConfirmedLocation = false;
      }
      _resolveActiveStoreForAddress(_selectedAddress);
      notifyListeners();
    } catch (e) {
      debugPrint('[StoreDeliveryProvider] loadCustomerAddresses error: $e');
    }
  }

  void selectAddress(AddressModel address) {
    _selectedAddress = address;
    _hasConfirmedLocation = true;
    _resolveActiveStoreForAddress(address);
    notifyListeners();
  }

  void clearAddresses() {
    _addresses = [];
    _selectedAddress = null;
    _hasConfirmedLocation = false;
    _resolveActiveStoreForAddress(defaultSampleAddress);
    notifyListeners();
  }

  void selectSlot(DeliverySlotModel slot) {
    _selectedSlot = slot;
    notifyListeners();
  }

  void setActiveStore(StoreModel store) {
    _activeStore = store;
    notifyListeners();
  }

  Future<bool> saveAddress(AddressModel address) async {
    _isLoading = true;
    notifyListeners();

    AddressModel? saved;
    if (address.customerId.trim().isEmpty) {
      // Guest user session address (keep locally without failing DB FK/UUID)
      saved = address;
    } else if (address.id.startsWith('addr_') || address.id.isEmpty) {
      saved = await _addressService.addAddress(address);
    } else {
      final ok = await _addressService.updateAddress(address);
      if (ok) saved = address;
    }

    if (saved != null) {
      final index = _addresses.indexWhere((a) => a.id == saved!.id);
      if (index >= 0) {
        _addresses[index] = saved;
      } else {
        _addresses.insert(0, saved);
      }
      _selectedAddress = saved;
      _hasConfirmedLocation = true;
      _resolveActiveStoreForAddress(saved);
    }

    _isLoading = false;
    notifyListeners();
    return saved != null;
  }

  Future<void> deleteAddress(String addressId) async {
    await _addressService.deleteAddress(addressId);
    _addresses.removeWhere((a) => a.id == addressId);
    if (_selectedAddress?.id == addressId) {
      _selectedAddress = _addresses.isNotEmpty ? _addresses.first : null;
      _resolveActiveStoreForAddress(_selectedAddress);
    }
    notifyListeners();
  }
}