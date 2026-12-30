import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/theme/app_colors.dart';
import '../../services/location_service.dart';

class MapLocationPickerScreen extends StatefulWidget {
  final double initialLat;
  final double initialLng;

  const MapLocationPickerScreen({
    super.key,
    this.initialLat = 18.1508,
    this.initialLng = 74.5779,
  });

  @override
  State<MapLocationPickerScreen> createState() => _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  GoogleMapController? _mapController;

  late LatLng _pinnedCenter;
  Timer? _searchDebounce;

  bool _isResolvingAddress = false;
  bool _isSearching = false;
  bool _isLocatingGps = false;

  String _primaryTitle = 'Baramati';
  String _secondarySubtitle = 'Baramati, Maharashtra, 413102';
  String? _house;
  String? _area;
  String? _city = 'Baramati';
  String? _state = 'Maharashtra';
  String? _pincode = '413102';
  String? _addressLine;

  List<LocationResult> _suggestions = [];

  @override
  void initState() {
    super.initState();
    _pinnedCenter = LatLng(widget.initialLat, widget.initialLng);
    _resolveAddressFor(_pinnedCenter.latitude, _pinnedCenter.longitude);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _resolveAddressFor(double lat, double lng) async {
    if (!mounted) return;
    setState(() => _isResolvingAddress = true);
    final resolved = await LocationService.reverseGeocodeCoordinates(lat, lng);
    if (!mounted) return;

    if (resolved != null) {
      final house = resolved['house']?.trim();
      final area = resolved['area']?.trim();
      final city = resolved['city']?.trim();
      final state = resolved['state']?.trim();
      final pincode = resolved['pincode']?.trim();
      final formatted = resolved['addressLine']?.trim();

      String title = '';
      if (area != null && area.isNotEmpty) {
        title = area;
      } else if (house != null && house.isNotEmpty) {
        title = house;
      } else if (city != null && city.isNotEmpty) {
        title = city;
      } else {
        title = 'Pinned Delivery Location';
      }

      final subtitleParts = [
        if (city != null && city.isNotEmpty && city != title) city,
        if (state != null && state.isNotEmpty) state,
        if (pincode != null && pincode.isNotEmpty) pincode,
      ];

      setState(() {
        _house = house;
        _area = area;
        _city = (city != null && city.isNotEmpty) ? city : 'Baramati';
        _state = (state != null && state.isNotEmpty) ? state : 'Maharashtra';
        _pincode = (pincode != null && pincode.isNotEmpty) ? pincode : '413102';
        _addressLine = formatted;
        _primaryTitle = title;
        _secondarySubtitle = subtitleParts.isNotEmpty
            ? subtitleParts.join(', ')
            : (formatted ?? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}');
        _isResolvingAddress = false;
      });
    } else {
      setState(() {
        _primaryTitle = 'Selected Map Location';
        _secondarySubtitle = '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
        _isResolvingAddress = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _suggestions = [];
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);
    _searchDebounce = Timer(const Duration(milliseconds: 400), () async {
      final results = await LocationService.searchAddressSuggestions(q);
      if (!mounted) return;
      setState(() {
        _suggestions = results;
        _isSearching = false;
      });
    });
  }

  void _selectSuggestion(LocationResult item) {
    FocusScope.of(context).unfocus();
    final lat = item.latitude ?? _pinnedCenter.latitude;
    final lng = item.longitude ?? _pinnedCenter.longitude;
    final target = LatLng(lat, lng);

    setState(() {
      _suggestions = [];
      _pinnedCenter = target;
      _house = item.house;
      _area = item.area;
      _city = item.city ?? _city;
      _state = item.state ?? _state;
      _pincode = item.pincode ?? _pincode;
      _addressLine = item.addressLine;
      _primaryTitle = (item.area != null && item.area!.isNotEmpty)
          ? item.area!
          : (item.house != null && item.house!.isNotEmpty)
              ? item.house!
              : (item.city ?? 'Selected Location');
      _secondarySubtitle = [
        if (item.city != null && item.city!.isNotEmpty) item.city,
        if (item.state != null && item.state!.isNotEmpty) item.state,
        if (item.pincode != null && item.pincode!.isNotEmpty) item.pincode,
      ].join(', ');
    });

    _mapController?.animateCamera(CameraUpdate.newLatLngZoom(target, 17.0));
  }

  Future<void> _moveToCurrentGps() async {
    if (_isLocatingGps) return;
    setState(() => _isLocatingGps = true);

    final result = await LocationService.getCurrentLocation();
    if (!mounted) return;

    setState(() => _isLocatingGps = false);

    if (result.isSuccess && result.latitude != null && result.longitude != null) {
      final target = LatLng(result.latitude!, result.longitude!);
      setState(() {
        _pinnedCenter = target;
        _house = result.house;
        _area = result.area;
        _city = result.city ?? _city;
        _state = result.state ?? _state;
        _pincode = result.pincode ?? _pincode;
        _addressLine = result.addressLine;
        _primaryTitle = (result.area != null && result.area!.isNotEmpty)
            ? result.area!
            : (result.house != null && result.house!.isNotEmpty)
                ? result.house!
                : (result.city ?? 'Current Location');
        _secondarySubtitle = [
          if (result.city != null && result.city!.isNotEmpty) result.city,
          if (result.state != null && result.state!.isNotEmpty) result.state,
          if (result.pincode != null && result.pincode!.isNotEmpty) result.pincode,
        ].join(', ');
      });
      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(target, 17.0));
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
            'Your mobile location (GPS) is turned off. Turn on Location to center the map on your current position.',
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
            'Please allow K MART to access your location in App Settings.',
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
        await LocationService.openAppSettings();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage ?? 'Unable to fetch current GPS location.'),
          backgroundColor: AppColors.primaryRed,
        ),
      );
    }
  }

  void _confirmLocation() {
    Navigator.of(context).pop(
      LocationResult.success(
        latitude: _pinnedCenter.latitude,
        longitude: _pinnedCenter.longitude,
        house: _house,
        area: _area ?? _primaryTitle,
        city: _city ?? 'Baramati',
        state: _state ?? 'Maharashtra',
        pincode: _pincode ?? '413102',
        addressLine: _addressLine ?? '$_primaryTitle, $_secondarySubtitle',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Top Header + Search Bar
          Container(
            color: Colors.white,
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 16,
              right: 16,
              bottom: 12,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Material(
                      color: AppColors.background,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Text(
                      'Select Your Location',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search for apartment, street name...',
                      hintStyle: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.textSecondary,
                      ),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primaryRed,
                                ),
                              ),
                            )
                          : (_searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _suggestions = []);
                                  },
                                )
                              : null),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Interactive Google Map Area + Pin + Suggestions Overlay
          Expanded(
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _pinnedCenter,
                    zoom: 16.5,
                  ),
                  onMapCreated: (controller) => _mapController = controller,
                  onCameraMove: (position) {
                    _pinnedCenter = position.target;
                  },
                  onCameraIdle: () {
                    _resolveAddressFor(_pinnedCenter.latitude, _pinnedCenter.longitude);
                  },
                  myLocationEnabled: false,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  compassEnabled: false,
                ),

                // Centered Fixed Pin + Callout Bubble
                Center(
                  child: IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1D21),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Order will be delivered here',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Place the pin to your exact location',
                                style: TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        CustomPaint(
                          size: const Size(12, 6),
                          painter: _PinTooltipArrowPainter(),
                        ),
                        const Icon(
                          Icons.location_on_rounded,
                          color: AppColors.primaryRed,
                          size: 40,
                        ),
                        Container(
                          width: 14,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.primaryRed.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 44),
                      ],
                    ),
                  ),
                ),

                // Floating GPS Target Button
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Material(
                    color: Colors.white,
                    elevation: 4,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _isLocatingGps ? null : _moveToCurrentGps,
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: _isLocatingGps
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AppColors.primaryRed,
                                ),
                              )
                            : const Icon(
                                Icons.my_location_rounded,
                                color: AppColors.primaryRed,
                                size: 22,
                              ),
                      ),
                    ),
                  ),
                ),

                // Search Autocomplete Suggestions Overlay
                if (_suggestions.isNotEmpty)
                  Positioned(
                    top: 0,
                    left: 16,
                    right: 16,
                    child: Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.white,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: _suggestions.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = _suggestions[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.location_on_outlined,
                                color: AppColors.primaryRed,
                                size: 20,
                              ),
                              title: Text(
                                item.area ?? item.house ?? item.city ?? 'Location',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: Text(
                                item.addressLine ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              onTap: () => _selectSuggestion(item),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Bottom Address Summary + Confirm Location CTA
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.paddingOf(context).bottom + 14,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isResolvingAddress ? 'Fetching address...' : _primaryTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (_isResolvingAddress)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primaryRed,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _secondarySubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isResolvingAddress ? null : _confirmLocation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryRed,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Confirm Location',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PinTooltipArrowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1A1D21)
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
