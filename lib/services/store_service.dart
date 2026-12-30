import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/store_model.dart';
import 'product_service.dart';
import 'supabase_service.dart';

class StoreSystemConfig {
  final bool singleStoreMode;
  final String? singleStoreId;
  final int hideLimit;

  const StoreSystemConfig({
    this.singleStoreMode = false,
    this.singleStoreId,
    this.hideLimit = ProductService.defaultHideLimit,
  });
}

class StoreService {
  SupabaseClient get _supabase => SupabaseService.client;

  Future<StoreSystemConfig> fetchSystemConfig() async {
    try {
      final response = await _supabase
          .from('system_settings')
          .select('key, value')
          .inFilter('key', [
            'single_store_mode',
            'single_store_id',
            'hide_limit',
            'stock_hide_limit',
          ])
          .timeout(const Duration(seconds: 6));

      final map = <String, String>{};
      for (final row in (response as List)) {
        final k = row['key']?.toString().trim() ?? '';
        final v = row['value']?.toString().trim() ?? '';
        if (k.isNotEmpty) map[k] = v;
      }

      final singleMode = map['single_store_mode']?.toLowerCase() == 'true';
      final singleId = map['single_store_id'];
      final rawHide = map['hide_limit'] ?? map['stock_hide_limit'];
      final hideLimit = int.tryParse(rawHide ?? '') ?? ProductService.defaultHideLimit;

      return StoreSystemConfig(
        singleStoreMode: singleMode && singleId != null && singleId.isNotEmpty,
        singleStoreId: (singleId != null && singleId.isNotEmpty) ? singleId : null,
        hideLimit: hideLimit >= 0 ? hideLimit : ProductService.defaultHideLimit,
      );
    } catch (e) {
      debugPrint('[StoreService] fetchSystemConfig notice: $e');
      return const StoreSystemConfig();
    }
  }

  Future<List<StoreModel>> fetchStores() async {
    try {
      final response = await _supabase
          .from('stores')
          .select()
          .eq('active', true);

      final list = response as List;
      if (list.isNotEmpty) {
        return list.map((item) => StoreModel.fromJson(item)).toList();
      }
    } catch (e) {
      debugPrint('[StoreService] fetchStores error: $e');
    }

    // Default Pune Store 1 fallback
    return [
      StoreModel(
        id: '458cbfde-68fd-4e71-86c7-a12a4cecad4d',
        name: 'Store 1',
        address: '123, Green Park, Pune 411001',
        latitude: 18.5204,
        longitude: 73.8567,
        serviceRadiusKm: 5.0,
        gofrugalAccountId: 'PENDING_STORE1',
        active: true,
      )
    ];
  }
}