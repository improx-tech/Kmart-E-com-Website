import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/store_guard.dart';
import '../../core/utils/validators.dart';
import '../../models/address_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/store_delivery_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/kmart_button.dart';
import '../../widgets/kmart_logo.dart';
import 'map_location_picker_screen.dart';

class LocationSelectorSheet extends StatefulWidget {
  const LocationSelectorSheet({super.key});

  @override
  State<LocationSelectorSheet> createState() => _LocationSelectorSheetState();
}

class _LocationSelectorSheetState extends State<LocationSelectorSheet>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final TextEditingController _houseController = TextEditingController();
  final TextEditingController _areaController = TextEditingController();
  final TextEditingController _landmarkController = TextEditingController();
  final TextEditingController _pincodeController = TextEditingController(text: '413102');
  final TextEditingController _cityController = TextEditingController(text: 'Baramati');
  final TextEditingController _stateController = TextEditingController(text: 'Maharashtra');
  String _selectedLabel = 'Home';
  bool _isDefault = true;
  bool _isLocating = false;
  bool _retryLocationOnResume = false;
  bool _usedGpsCoords = false;
  double _currentLat = 18.1508;
  double _currentLng = 74.5779;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final authCust = context.read<AuthProvider>().currentCustomer;
    final initialName = (authCust?.name != null && authCust!.name!.isNotEmpty && authCust.name != 'Customer')
        ? authCust.name!
        : '';
    _nameController = TextEditingController(text: initialName);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _retryLocationOnResume) {
      _retryLocationOnResume = false;
      _handleUseCurrentLocation();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameController.dispose();
    _houseController.dispose();
    _areaController.dispose();
    _landmarkController.dispose();
    _pincodeController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    super.dispose();
  }

  void _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fix the highlighted address fields before saving.'),
          backgroundColor: AppColors.primaryRed,
        ),
      );
      return;
    }

    final house = _houseController.text.trim();
    final area = _areaController.text.trim();
    final pin = _pincodeController.text.trim();
    final city = _cityController.text.trim();
    final stateName = _stateController.text.trim();
    final enteredName = _nameController.text.trim();

    if (!_usedGpsCoords && area.isNotEmpty) {
      try {
        final query = '$area, $city, $stateName';
        final matches = await LocationService.searchAddressSuggestions(query)
            .timeout(const Duration(seconds: 4));
        if (matches.isNotEmpty &&
            matches.first.latitude != null &&
            matches.first.longitude != null) {
          _currentLat = matches.first.latitude!;
          _currentLng = matches.first.longitude!;
        }
      } catch (_) {}
    }
    if (!mounted) return;

    final authCust = context.read<AuthProvider>().currentCustomer;
    final storeProvider = context.read<StoreDeliveryProvider>();

    if (enteredName.isNotEmpty && enteredName != 'Customer') {
      context.read<AuthProvider>().updateCustomerName(enteredName);
    }

    final resolvedName = enteredName;

    final newAddress = AddressModel(
      id: 'addr_${DateTime.now().millisecondsSinceEpoch}',
      customerId: authCust?.id ?? '',
      label: _selectedLabel,
      fullName: resolvedName,
      phone: authCust?.phone ?? '9876543210',
      line1: house,
      line2: area.isNotEmpty ? area : _landmarkController.text.trim(),
      city: city,
      state: stateName,
      pincode: pin,
      latitude: _currentLat,
      longitude: _currentLng,
      isDefault: _isDefault,
    );

    final allowed = await StoreCartGuard.confirmStoreSwitchIfNeeded(
      context,
      newAddress,
      selectImmediately: false,
    );
    if (!allowed || !mounted) return;

    await storeProvider.saveAddress(newAddress);

    if (mounted) {
      final activeStoreName = storeProvider.activeStore?.name ?? 'K MART Store';
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delivery address saved • Serving from $activeStoreName'),
          backgroundColor: AppColors.successGreen,
        ),
      );
    }
  }

  Future<void> _handleUseCurrentLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);

    final result = await LocationService.getCurrentLocation();

    if (!mounted) return;
    setState(() => _isLocating = false);

    if (result.isSuccess) {
      if (result.latitude != null && result.longitude != null) {
        _currentLat = result.latitude!;
        _currentLng = result.longitude!;
        _usedGpsCoords = true;
      }
      if (result.house != null && result.house!.isNotEmpty) {
        _houseController.text = result.house!;
      }
      if (result.area != null && result.area!.isNotEmpty) {
        _areaController.text = result.area!;
      }
      if (result.city != null && result.city!.isNotEmpty) {
        _cityController.text = result.city!;
      }
      if (result.state != null && result.state!.isNotEmpty) {
        _stateController.text = result.state!;
      }
      if (result.pincode != null && result.pincode!.isNotEmpty) {
        _pincodeController.text = result.pincode!;
      }
      setState(() {});

      final locationName = [result.area, result.city]
          .where((s) => s != null && s.isNotEmpty)
          .join(', ');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            locationName.isNotEmpty
                ? 'Current location detected: $locationName'
                : 'Current location detected successfully.',
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } else if (result.errorCode == 'LOCATION_SERVICES_DISABLED') {
      final shouldOpen = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.location_off_rounded, color: AppColors.primaryRed),
              SizedBox(width: 8),
              Expanded(child: Text('Turn On Location')),
            ],
          ),
          content: const Text(
            'Your mobile location (GPS) is currently turned off. Turn on Location in device settings to detect your delivery address.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
              ),
              child: const Text('Turn On'),
            ),
          ],
        ),
      );
      if (shouldOpen == true) {
        _retryLocationOnResume = true;
        await LocationService.openLocationSettings();
      }
    } else if (result.errorCode == 'PERMISSION_DENIED') {
      final shouldOpen = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.my_location_rounded, color: AppColors.primaryRed),
              SizedBox(width: 8),
              Expanded(child: Text('Location Permission Required')),
            ],
          ),
          content: const Text(
            'Please allow K MART to access your location in App Settings so we can automatically detect your delivery address.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
              ),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
      if (shouldOpen == true) {
        _retryLocationOnResume = true;
        await LocationService.openAppSettings();
      }
    } else {
      // Show understandable error message without silently substituting default address
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage ?? 'Could not determine location. Please enter manually.'),
          backgroundColor: AppColors.primaryRed,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _handleOpenMapPicker() async {
    final picked = await Navigator.of(context).push<LocationResult>(
      MaterialPageRoute(
        builder: (_) => MapLocationPickerScreen(
          initialLat: _currentLat,
          initialLng: _currentLng,
        ),
      ),
    );

    if (!mounted || picked == null || !picked.isSuccess) return;

    if (picked.latitude != null && picked.longitude != null) {
      _currentLat = picked.latitude!;
      _currentLng = picked.longitude!;
      _usedGpsCoords = true;
    }
    if (picked.house != null && picked.house!.isNotEmpty && _houseController.text.trim().isEmpty) {
      _houseController.text = picked.house!;
    }
    if (picked.area != null && picked.area!.isNotEmpty) {
      _areaController.text = picked.area!;
    }
    if (picked.city != null && picked.city!.isNotEmpty) {
      _cityController.text = picked.city!;
    }
    if (picked.state != null && picked.state!.isNotEmpty) {
      _stateController.text = picked.state!;
    }
    if (picked.pincode != null && picked.pincode!.isNotEmpty) {
      _pincodeController.text = picked.pincode!;
    }
    setState(() {});

    final label = [picked.area, picked.city]
        .where((s) => s != null && s.isNotEmpty)
        .join(', ');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          label.isNotEmpty
              ? 'Pinned location: $label'
              : 'Map location selected successfully.',
        ),
        backgroundColor: AppColors.successGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storeProvider = context.watch<StoreDeliveryProvider>();
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                height: 4,
                width: 40,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const KMartLogo(fontSize: 20, showTagline: false),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stepper Pill Header (1 Location -> 2 Explore -> 3 Shop)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildStepCircle('1', 'Location', true),
                      _buildStepLine(),
                      _buildStepCircle('2', 'Explore', false),
                      _buildStepLine(),
                      _buildStepCircle('3', 'Shop', false),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Title
                  const Text(
                    'Where should we deliver?',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primaryRed,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Enter your address to check product availability and delivery options.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Use my current location Button
                  InkWell(
                    onTap: _isLocating ? null : _handleUseCurrentLocation,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.navyLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          if (_isLocating)
                            const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.primaryRed,
                              ),
                            )
                          else
                            const Icon(
                              Icons.my_location_rounded,
                              color: AppColors.navyDark,
                              size: 24,
                            ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isLocating ? 'Detecting current location...' : 'Use my current location',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppColors.navyDark,
                                  ),
                                ),
                                Text(
                                  _isLocating
                                      ? 'Fetching GPS coordinates & address details'
                                      : 'Tap to fetch your current delivery address',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!_isLocating)
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.navyDark,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Select location on interactive Google Map button
                  InkWell(
                    onTap: _handleOpenMapPicker,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primaryRedLight.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primaryRed.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            color: AppColors.primaryRed,
                            size: 24,
                          ),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Select location on map',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppColors.navyDark,
                                  ),
                                ),
                                Text(
                                  'Pin exact delivery spot & search street',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.primaryRed,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Store service availability badge (dynamic active store)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.successLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.store_mall_directory_rounded,
                          color: AppColors.successGreen,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '✓ Delivery available • ${storeProvider.activeStore?.name ?? 'K MART Store'} (${storeProvider.selectedAddress?.city ?? 'Baramati'})',
                            style: const TextStyle(
                              color: AppColors.successGreen,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Saved Addresses Quick Chooser
                  if (storeProvider.addresses.isNotEmpty) ...[
                    const Text(
                      'Choose a saved address',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.navyDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...storeProvider.addresses.map((addr) {
                      final isSelected = storeProvider.selectedAddress?.id == addr.id;
                      return GestureDetector(
                        onTap: () async {
                          final allowed = await StoreCartGuard.confirmStoreSwitchIfNeeded(
                            context,
                            addr,
                          );
                          if (!allowed || !context.mounted) return;
                          final storeName = storeProvider.activeStore?.name ?? 'K MART Store';
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Delivering to ${addr.label} • Products updated for $storeName',
                              ),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primaryRedLight.withValues(alpha: 0.35)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? AppColors.primaryRed : AppColors.cardBorder,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                addr.label == 'Work'
                                    ? Icons.business_rounded
                                    : Icons.home_rounded,
                                color: isSelected ? AppColors.primaryRed : AppColors.navyDark,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          addr.label,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        if (addr.isDefault) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.successLight,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'Default',
                                              style: TextStyle(
                                                color: AppColors.successGreen,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      addr.fullAddressString,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                isSelected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: isSelected ? AppColors.primaryRed : AppColors.textMuted,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 10),
                  ],

                  // Manual Address Form Header
                  const Text(
                    'Or add address manually',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navyDark,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Address Type Tabs (Home, Work, Other)
                  Row(
                    children: ['Home', 'Work', 'Other'].map((label) {
                      final isSelected = _selectedLabel == label;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: isSelected,
                          selectedColor: AppColors.primaryRed,
                          backgroundColor: Colors.white,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                          onSelected: (_) => setState(() => _selectedLabel = label),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Validated Form Fields
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z\s]')),
                          ],
                          validator: (v) =>
                              Validators.validatePersonName(v, fieldName: 'Full Name'),
                          decoration: const InputDecoration(
                            hintText: 'Customer / Receiver Full Name',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: _houseController,
                          scrollPadding: const EdgeInsets.only(bottom: 120),
                          validator: (v) => Validators.validateAddressLine(
                            v,
                            fieldName: 'House / Flat / Building No.',
                          ),
                          decoration: const InputDecoration(
                            hintText: 'House / Flat / Building No.',
                            prefixIcon: Icon(Icons.home_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: _areaController,
                          scrollPadding: const EdgeInsets.only(bottom: 120),
                          onChanged: (_) => _usedGpsCoords = false,
                          validator: (v) => Validators.validateAddressLine(
                            v,
                            fieldName: 'Area / Locality / Sector',
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Area / Locality / Sector',
                            prefixIcon: Icon(Icons.location_city_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _landmarkController,
                                scrollPadding: const EdgeInsets.only(bottom: 120),
                                validator: (v) => Validators.validateAddressLine(
                                  v,
                                  fieldName: 'Landmark',
                                  required: false,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Landmark (Optional)',
                                  prefixIcon: Icon(Icons.flag_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _pincodeController,
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6),
                                ],
                                scrollPadding: const EdgeInsets.only(bottom: 120),
                                validator: Validators.validatePincode,
                                decoration: const InputDecoration(
                                  hintText: 'PIN Code',
                                  counterText: '',
                                  prefixIcon: Icon(Icons.pin_drop_outlined),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cityController,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z\s]')),
                                ],
                                scrollPadding: const EdgeInsets.only(bottom: 120),
                                onChanged: (_) => _usedGpsCoords = false,
                                validator: (v) => Validators.validateCityOrState(
                                  v,
                                  fieldName: 'City',
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'City',
                                  prefixIcon: Icon(Icons.apartment_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _stateController,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z\s]')),
                                ],
                                scrollPadding: const EdgeInsets.only(bottom: 120),
                                validator: (v) => Validators.validateCityOrState(
                                  v,
                                  fieldName: 'State',
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'State',
                                  prefixIcon: Icon(Icons.map_outlined),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Save as default checkbox
                  CheckboxListTile(
                    value: _isDefault,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.primaryRed,
                    title: const Text(
                      'Save as my default address',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (val) => setState(() => _isDefault = val ?? true),
                  ),
                  const SizedBox(height: 20),

                  // Save Address Button
                  KMartButton(
                    label: 'Save Address',
                    suffixIcon: Icons.arrow_forward_rounded,
                    isLoading: storeProvider.isLoading,
                    onPressed: _handleSave,
                  ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepCircle(String number, String label, bool isActive) {
    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: isActive ? AppColors.primaryRed : AppColors.divider,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: TextStyle(
                color: isActive ? Colors.white : AppColors.textMuted,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: isActive ? AppColors.textPrimary : AppColors.textMuted,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _buildStepLine() {
    return Container(
      width: 40,
      height: 2,
      color: AppColors.divider,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
    );
  }
}