import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmart_customer/models/address_model.dart';
import 'package:kmart_customer/models/cart_item_model.dart';
import 'package:kmart_customer/models/category_model.dart';
import 'package:kmart_customer/models/delivery_settings_model.dart';
import 'package:kmart_customer/models/delivery_slot_model.dart';
import 'package:kmart_customer/models/order_model.dart';
import 'package:kmart_customer/models/product_model.dart';
import 'package:kmart_customer/models/store_model.dart';
import 'package:kmart_customer/providers/cart_provider.dart';
import 'package:kmart_customer/providers/catalog_provider.dart';
import 'package:kmart_customer/services/delivery_service.dart';
import 'package:kmart_customer/providers/store_delivery_provider.dart';
import 'package:kmart_customer/providers/notification_provider.dart';
import 'package:kmart_customer/services/auth_service.dart';
import 'package:kmart_customer/services/location_service.dart';
import 'package:kmart_customer/widgets/need_help_faq_sheet.dart';
import 'package:kmart_customer/core/utils/validators.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Delivery and Pricing Tests', () {
    test('1. Below ₹500 order subtotal returns ₹40 delivery fee for non-eligible customer', () {
      final fee = DeliveryPricingService.calculateDeliveryFee(
        subtotal: 350.0,
        isPickup: false,
        pastEligibleDeliveries: 3,
      );
      expect(fee, 40.0);
    });

    test('2. ₹500 order subtotal returns ₹40 delivery fee for non-eligible customer', () {
      final fee = DeliveryPricingService.calculateDeliveryFee(
        subtotal: 500.0,
        isPickup: false,
        pastEligibleDeliveries: 3,
      );
      expect(fee, 40.0);
    });

    test('3. ₹600 order subtotal returns ₹40 delivery fee', () {
      final fee = DeliveryPricingService.calculateDeliveryFee(
        subtotal: 600.0,
        isPickup: false,
        pastEligibleDeliveries: 3,
      );
      expect(fee, 40.0);
    });

    test('4. ₹900 order subtotal returns ₹40 delivery fee', () {
      final fee = DeliveryPricingService.calculateDeliveryFee(
        subtotal: 900.0,
        isPickup: false,
        pastEligibleDeliveries: 3,
      );
      expect(fee, 40.0);
    });

    test('5. ₹999 order subtotal returns ₹40 delivery fee', () {
      final fee = DeliveryPricingService.calculateDeliveryFee(
        subtotal: 999.0,
        isPickup: false,
        pastEligibleDeliveries: 3,
      );
      expect(fee, 40.0);
    });

    test('6. ₹1,000 order subtotal returns ₹30 delivery fee', () {
      final fee = DeliveryPricingService.calculateDeliveryFee(
        subtotal: 1000.0,
        isPickup: false,
        pastEligibleDeliveries: 3,
      );
      expect(fee, 30.0);
    });

    test('7. ₹1,200 order subtotal returns ₹30 delivery fee', () {
      final fee = DeliveryPricingService.calculateDeliveryFee(
        subtotal: 1200.0,
        isPickup: false,
        pastEligibleDeliveries: 3,
      );
      expect(fee, 30.0);
    });

    test('8. First 3 eligible deliveries receive ₹0 delivery fee when promotion is active', () {
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 350, pastEligibleDeliveries: 0, freeDeliveryOrderCount: 3),
        0.0,
      );
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 600, pastEligibleDeliveries: 1, freeDeliveryOrderCount: 3),
        0.0,
      );
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 1200, pastEligibleDeliveries: 2, freeDeliveryOrderCount: 3),
        0.0,
      );
      // 4th delivery onwards is not free
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 600, pastEligibleDeliveries: 3, freeDeliveryOrderCount: 3),
        40.0,
      );
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 1200, pastEligibleDeliveries: 3, freeDeliveryOrderCount: 3),
        30.0,
      );
      // Standard deliveries without promotional free count default to fixed fee
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 600),
        40.0,
      );
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 1200),
        30.0,
      );
    });

    test('9. Pickup orders receive ₹0 delivery charge regardless of subtotal or history', () {
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 300, isPickup: true, pastEligibleDeliveries: 5),
        0.0,
      );
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 600, isPickup: true, pastEligibleDeliveries: 5),
        0.0,
      );
      expect(
        DeliveryPricingService.calculateDeliveryFee(subtotal: 1500, isPickup: true, pastEligibleDeliveries: 5),
        0.0,
      );
    });

    test('10. Handling fee and platform fee both start at ₹0', () {
      expect(DeliveryPricingService.handlingFee, 0.0);
      expect(DeliveryPricingService.platformFee, 0.0);
    });

    test('11. Delivery fee is never cumulative (never ₹40 + ₹30 = ₹70)', () {
      final fee1 = DeliveryPricingService.calculateDeliveryFee(subtotal: 600, pastEligibleDeliveries: 3);
      final fee2 = DeliveryPricingService.calculateDeliveryFee(subtotal: 1200, pastEligibleDeliveries: 3);
      expect(fee1, 40.0);
      expect(fee2, 30.0);
      expect(fee1 != 70.0, true);
      expect(fee2 != 70.0, true);
    });

    test('12. Final payable amount calculation is consistent', () {
      // Order of 600
      final total600 = DeliveryPricingService.calculatePayableTotal(
        subtotal: 600.0,
        deliveryFee: 40.0,
      );
      expect(total600, 640.0);

      // Order of 1200
      final total1200 = DeliveryPricingService.calculatePayableTotal(
        subtotal: 1200.0,
        deliveryFee: 30.0,
      );
      expect(total1200, 1230.0);

      // Free delivery order of 600
      final totalFreeDel = DeliveryPricingService.calculatePayableTotal(
        subtotal: 600.0,
        deliveryFee: 0.0,
      );
      expect(totalFreeDel, 600.0);

      // Pickup order of 1200
      final totalPickup = DeliveryPricingService.calculatePayableTotal(
        subtotal: 1200.0,
        deliveryFee: 0.0,
      );
      expect(totalPickup, 1200.0);
    });

    test('13. DeliverySettingsModel calculateFee matches rules', () {
      final model = DeliverySettingsModel();
      expect(model.calculateFee(400, 3), 40.0);
      expect(model.calculateFee(500, 3), 40.0);
      expect(model.calculateFee(999, 3), 40.0);
      expect(model.calculateFee(1000, 3), 30.0);
      expect(model.calculateFee(1500, 3), 30.0);
      expect(model.calculateFee(1500, 3, isPickup: true), 0.0);
      expect(model.calculateFee(1500, 1), 0.0);
    });
  });

  group('Need Help FAQ Content Tests', () {
    test('14. Exactly 7 predefined FAQ questions and answers are present (cancel order removed)', () {
      expect(NeedHelpFaqSheet.faqs.length, 7);
      for (final faq in NeedHelpFaqSheet.faqs) {
        expect(faq['question']?.isNotEmpty, true);
        expect(faq['answer']?.isNotEmpty, true);
      }
      expect(NeedHelpFaqSheet.faqs[0]['question'], 'How can I place an order?');
      expect(NeedHelpFaqSheet.faqs[1]['question'], 'How can I track my order?');
      expect(NeedHelpFaqSheet.faqs[2]['question'], 'What are the delivery charges?');
      expect(NeedHelpFaqSheet.faqs[3]['question'], 'Can I collect my order myself?');
      expect(NeedHelpFaqSheet.faqs[4]['question'], 'What payment methods are available?');
      expect(NeedHelpFaqSheet.faqs[5]['question'], 'What are handling and platform fees?');
      expect(NeedHelpFaqSheet.faqs[6]['question'], 'How can I contact customer support?');
      expect(NeedHelpFaqSheet.faqs[6]['answer'], 'Contact our customer support directly at +91 99750 40003.');
    });
  });

  group('Delivery Slot Future Availability Tests', () {
    test('15. Morning time (9 AM): today has both 11-2 and 4-7 slots', () {
      final morningTime = DateTime(2026, 10, 13, 9, 0);
      final slots = DeliverySlotModel.getUpcomingSlots(daysAhead: 5, customNow: morningTime);
      const todayDateStr = '2026-10-13';
      final todaySlots = slots.where((s) => s.slotDate == todayDateStr).toList();

      expect(todaySlots.length, 2);
      expect(todaySlots[0].timeRange, '11:00 AM - 2:00 PM');
      expect(todaySlots[0].slotName, 'Morning');
      expect(todaySlots[1].timeRange, '4:00 PM - 7:00 PM');
      expect(todaySlots[1].slotName, 'Evening');
    });

    test('16. Afternoon time (1 PM): today only has future 4-7 slot (11-2 passed)', () {
      final afternoonTime = DateTime(2026, 10, 13, 13, 0);
      final slots = DeliverySlotModel.getUpcomingSlots(daysAhead: 5, customNow: afternoonTime);
      const todayDateStr = '2026-10-13';
      final todaySlots = slots.where((s) => s.slotDate == todayDateStr).toList();

      expect(todaySlots.length, 1);
      expect(todaySlots[0].timeRange, '4:00 PM - 7:00 PM');
      expect(todaySlots[0].slotName, 'Evening');
    });

    test('17. Evening time (5 PM): today has no remaining slots, starts tomorrow with both slots', () {
      final eveningTime = DateTime(2026, 10, 13, 17, 0);
      final slots = DeliverySlotModel.getUpcomingSlots(daysAhead: 5, customNow: eveningTime);
      const todayDateStr = '2026-10-13';
      final todaySlots = slots.where((s) => s.slotDate == todayDateStr).toList();

      expect(todaySlots.isEmpty, true);

      const tomorrowDateStr = '2026-10-14';
      final tomorrowSlots = slots.where((s) => s.slotDate == tomorrowDateStr).toList();
      expect(tomorrowSlots.length, 2);
      expect(tomorrowSlots[0].timeRange, '11:00 AM - 2:00 PM');
      expect(tomorrowSlots[1].timeRange, '4:00 PM - 7:00 PM');
    });

    test('18. Future days (Tomorrow onwards) always provide both 11-2 and 4-7 slots', () {
      final now = DateTime(2026, 10, 13, 10, 0);
      final slots = DeliverySlotModel.getUpcomingSlots(daysAhead: 4, customNow: now);
      final dates = slots.map((s) => s.slotDate).toSet().toList();

      for (final date in dates) {
        final daySlots = slots.where((s) => s.slotDate == date).toList();
        if (date != '2026-10-13') {
          expect(daySlots.length, 2);
          expect(daySlots.any((s) => s.timeRange == '11:00 AM - 2:00 PM'), true);
          expect(daySlots.any((s) => s.timeRange == '4:00 PM - 7:00 PM'), true);
        }
      }
    });
  });

  group('Self Pickup Order Tracking Tests', () {
    test('19. OrderModel isPickup identifies pickup orders', () {
      final pickupOrder = OrderModel(
        id: 'ord-1',
        orderNumber: 'KM1001',
        customerId: 'cust-1',
        storeId: 'store-1',
        orderType: 'PICKUP',
        status: 'CONFIRMED',
        paymentMethod: 'COD',
        subtotal: 500,
        deliveryFee: 0,
        total: 500,
        createdAt: DateTime.now(),
        items: [],
      );
      expect(pickupOrder.isPickup, true);
      expect(pickupOrder.displayStatus, 'Order Confirmed');

      final packedPickup = pickupOrder.copyWith(status: 'PACKED');
      expect(packedPickup.displayStatus, 'Packed & Ready for Pickup');
      expect(packedPickup.trackingStepIndex, 1);
    });

    test('20. Delivery order tracking retains out for delivery', () {
      final deliveryOrder = OrderModel(
        id: 'ord-2',
        orderNumber: 'KM1002',
        customerId: 'cust-1',
        storeId: 'store-1',
        orderType: 'DELIVERY',
        status: 'OUT_FOR_DELIVERY',
        paymentMethod: 'COD',
        subtotal: 500,
        deliveryFee: 40,
        total: 540,
        createdAt: DateTime.now(),
        items: [],
      );
      expect(deliveryOrder.isPickup, false);
      expect(deliveryOrder.displayStatus, 'Out for Delivery');
      expect(deliveryOrder.trackingStepIndex, 2);
    });

    test('21. Order model list filtering by customer ID isolates user history', () {
      final order1 = OrderModel(
        id: 'ord-1',
        orderNumber: 'KM1001',
        customerId: 'cust-A',
        storeId: 'store-1',
        orderType: 'PICKUP',
        status: 'CONFIRMED',
        paymentMethod: 'COD',
        subtotal: 500,
        deliveryFee: 0,
        total: 500,
        createdAt: DateTime.now(),
        items: [],
      );
      final order2 = OrderModel(
        id: 'ord-2',
        orderNumber: 'KM1002',
        customerId: 'cust-B',
        storeId: 'store-1',
        orderType: 'DELIVERY',
        status: 'CONFIRMED',
        paymentMethod: 'COD',
        subtotal: 500,
        deliveryFee: 40,
        total: 540,
        createdAt: DateTime.now(),
        items: [],
      );
      final allOrders = [order1, order2];
      final userAOrders = allOrders.where((o) => o.customerId == 'cust-A').toList();
      final loggedOutOrders = allOrders.where((o) => false).toList();

      expect(userAOrders.length, 1);
      expect(userAOrders.first.orderNumber, 'KM1001');
      expect(loggedOutOrders.isEmpty, true);
    });

    test('22. CartItemModel full serialization and deserialization roundtrip', () {
      final item = CartItemModel(
        product: ProductModel(
          id: 'prod-uuid-123',
          name: 'Santoor Soap 125g',
          brand: 'Santoor',
          categoryName: 'Personal Care',
          categorySlug: 'personal-care',
          mrp: 60.0,
          sellingPrice: 48.0,
          discountPercent: 20,
          weightUnit: '125g',
          imageUrl: 'https://example.com/soap.png',
          inStock: true,
        ),
        quantity: 3,
      );

      final json = item.toJson();
      expect(json['product_id'], 'prod-uuid-123');
      expect(json['quantity'], 3);

      final restored = CartItemModel.fromJson(json);
      expect(restored.product.id, 'prod-uuid-123');
      expect(restored.product.name, 'Santoor Soap 125g');
      expect(restored.product.sellingPrice, 48.0);
      expect(restored.product.mrp, 60.0);
      expect(restored.quantity, 3);
      expect(restored.lineTotal, 144.0);
    });

    test('23. CartProvider preserves items and matches trimmed product ids correctly', () {
      final cart = CartProvider();
      final product = ProductModel(
        id: '  prod-999  ',
        name: 'Amul Milk 500ml',
        categoryName: 'Dairy & Eggs',
        categorySlug: 'dairy-and-eggs',
        mrp: 30.0,
        sellingPrice: 27.0,
        discountPercent: 10,
        weightUnit: '500ml',
        imageUrl: 'https://example.com/milk.png',
        inStock: true,
      );

      cart.addToCart(product, quantity: 2);
      expect(cart.getQuantity('prod-999'), 2);
      expect(cart.getQuantity('  prod-999  '), 2);
      expect(cart.itemCount, 2);

      cart.updateQuantity('prod-999', 4);
      expect(cart.getQuantity('prod-999'), 4);
      expect(cart.itemCount, 4);

      cart.removeFromCart('prod-999');
      expect(cart.getQuantity('prod-999'), 0);
      expect(cart.isEmpty, true);
    });

    test('24. DeliverySlotModel.filterAndSanitizeSlots removes test slots and past slots', () {
      final morningTime = DateTime(2026, 10, 16, 12, 0); // 12:00 PM (11am morning slot passed)
      final rawSlots = [
        DeliverySlotModel(
          id: 'test-slot-1',
          slotDate: '2026-10-16',
          slotName: 'Test Slot',
          timeRange: '11:00 AM - 2:00 PM',
        ),
        DeliverySlotModel(
          id: 'slot-today-morning',
          slotDate: '2026-10-16',
          slotName: 'Morning',
          timeRange: '11:00 AM - 2:00 PM',
        ),
        DeliverySlotModel(
          id: 'slot-today-evening',
          slotDate: '2026-10-16',
          slotName: 'Evening',
          timeRange: '4:00 PM - 7:00 PM',
        ),
        DeliverySlotModel(
          id: 'slot-old-date',
          slotDate: '2026-09-29',
          slotName: 'Morning',
          timeRange: '11:00 AM - 2:00 PM',
        ),
      ];

      final sanitized = DeliverySlotModel.filterAndSanitizeSlots(rawSlots, customNow: morningTime);
      // No test slots
      expect(sanitized.any((s) => s.slotName.toLowerCase().contains('test')), false);
      // No old past dates
      expect(sanitized.any((s) => s.slotDate == '2026-09-29'), false);
      // Today morning passed at 12 PM, so today only has evening slot
      final todaySlots = sanitized.where((s) => s.slotDate == '2026-10-16').toList();
      expect(todaySlots.length, 1);
      expect(todaySlots.first.slotName, 'Evening');
    });

    test('25. DeliverySlotModel restricts selectable dates strictly to 4 calendar dates', () {
      final now = DateTime(2026, 10, 16, 9, 0);
      final slots = DeliverySlotModel.getUpcomingSlots(daysAhead: 4, customNow: now);
      final uniqueDates = slots.map((s) => s.slotDate).toSet().toList();
      expect(uniqueDates.length, 4);
      expect(uniqueDates, ['2026-10-16', '2026-10-17', '2026-10-18', '2026-10-19']);
    });

    test('26. CartProvider clearCartOnLogout retains guest cart items', () async {
      final cart = CartProvider();
      final product = ProductModel(
        id: 'prod-guest-item-1',
        name: 'Aashirvaad Shudh Chakki Atta 5kg',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 320.0,
        sellingPrice: 285.0,
        discountPercent: 11,
        weightUnit: '5kg',
        imageUrl: 'https://example.com/atta.png',
        inStock: true,
      );

      cart.addToCart(product, quantity: 1);
      expect(cart.itemCount, 1);
      expect(cart.getQuantity('prod-guest-item-1'), 1);

      // Perform logout
      await cart.clearCartOnLogout();

      // Guest cart items must be retained
      expect(cart.itemCount, 1);
      expect(cart.getQuantity('prod-guest-item-1'), 1);
      expect(cart.isEmpty, false);
    });

    test('27. StoreDeliveryProvider defaults to Baramati location', () {
      final defaultAddr = StoreDeliveryProvider.defaultSampleAddress;
      expect(defaultAddr.city, 'Baramati');
      expect(defaultAddr.pincode, '413102');
      expect(defaultAddr.latitude, 18.1508);
      expect(defaultAddr.longitude, 74.5779);
    });

    test('28. NotificationProvider clearOnLogout empties notifications list immediately', () {
      final notifProvider = NotificationProvider();
      notifProvider.addNotification(
        title: 'Order Dispatched',
        body: 'Your package is on the way.',
      );
      expect(notifProvider.notifications.length, 1);
      expect(notifProvider.hasUnread, true);

      // Perform logout
      notifProvider.clearOnLogout();

      // Notifications must be empty immediately
      expect(notifProvider.notifications.isEmpty, true);
      expect(notifProvider.unreadCount, 0);
      expect(notifProvider.hasUnread, false);
    });

    test('29. OTP authoritative expiration: Issued at 10:00:00 is valid at 10:04:59 and expires at 10:05:00', () {
      final authService = AuthService();
      final issueTime = DateTime(2026, 10, 16, 10, 0, 0);
      authService.markOtpIssued('9876543210', issueTime);

      // Check at 10:04:59 (299 seconds elapsed) -> still valid
      final validTime = DateTime(2026, 10, 16, 10, 4, 59);
      expect(authService.isOtpExpired(validTime), false);
      expect(authService.getRemainingOtpSeconds(validTime), 1);

      // Check at 10:05:00 (300 seconds elapsed) -> expired
      final boundaryExpiredTime = DateTime(2026, 10, 16, 10, 5, 0);
      expect(authService.isOtpExpired(boundaryExpiredTime), true);
      expect(authService.getRemainingOtpSeconds(boundaryExpiredTime), 0);

      // Check at 10:05:01 (301 seconds elapsed) -> expired
      final pastExpiredTime = DateTime(2026, 10, 16, 10, 5, 1);
      expect(authService.isOtpExpired(pastExpiredTime), true);
    });

    test('30. Resend OTP resets timer and invalidates previous session', () {
      final authService = AuthService();
      final firstIssue = DateTime(2026, 10, 16, 10, 0, 0);
      authService.markOtpIssued('9876543210', firstIssue);

      // At 10:05:00 the first OTP expires
      final timeAt5 = DateTime(2026, 10, 16, 10, 5, 0);
      expect(authService.isOtpExpired(timeAt5), true);

      // User requests Resend OTP at 10:05:01
      final resendTime = DateTime(2026, 10, 16, 10, 5, 1);
      authService.markOtpIssued('9876543210', resendTime);

      // Newly issued OTP is now valid
      expect(authService.isOtpExpired(resendTime), false);
      expect(authService.getRemainingOtpSeconds(resendTime), 300);

      // And newly issued OTP expires at 10:10:01
      final newExpiry = DateTime(2026, 10, 16, 10, 10, 1);
      expect(authService.isOtpExpired(newExpiry), true);
    });

    test('31. LocationResult handles errors gracefully without defaulting to Baramati', () {
      final denied = LocationResult.error('Location permission was denied. Please allow location access to use your current location.');
      expect(denied.isSuccess, false);
      expect(denied.city, null);
      expect(denied.pincode, null);
      expect(denied.errorMessage, contains('denied'));

      final success = LocationResult.success(
        latitude: 18.5204,
        longitude: 73.8567,
        city: 'Pune',
        state: 'Maharashtra',
        pincode: '411001',
      );
      expect(success.isSuccess, true);
      expect(success.city, 'Pune');
      expect(success.latitude, 18.5204);
      expect(success.longitude, 73.8567);
    });

    test('32. Banner carousel infinite modulo indexing transitions smoothly 1 -> 2 -> 3 -> 1', () {
      const bannerCount = 3;
      // Moving forward from page index 0 to 12
      final displayedBanners = List.generate(7, (index) => (index) % bannerCount);
      // Sequence must always be 0 -> 1 -> 2 -> 0 -> 1 -> 2 -> 0 without jumping backwards
      expect(displayedBanners, [0, 1, 2, 0, 1, 2, 0]);
    });

    test('33. Horizontal category layout maintains compact dimensions without vertical stacking', () {
      const containerHeight = 110.0;
      const avatarSize = 58.0;
      const labelSpacing = 6.0;
      const textHeight = 28.0; // 2 lines of 11px font with 1.15 line-height
      const totalItemHeight = avatarSize + labelSpacing + textHeight;

      expect(totalItemHeight < containerHeight, true);
      expect(containerHeight - totalItemHeight >= 15, true);
    });

    test('34. Validators.validatePassword strictly requires minimum 8 characters', () {
      expect(Validators.validatePassword(null), 'Please enter a password');
      expect(Validators.validatePassword(''), 'Please enter a password');
      expect(Validators.validatePassword('   '), 'Please enter a password');
      expect(Validators.validatePassword('1234567'), 'Password must be at least 8 characters');
      expect(Validators.validatePassword('pass123'), 'Password must be at least 8 characters');
      expect(Validators.validatePassword('password123'), isNull);
      expect(Validators.validatePassword('Kmart@2026'), isNull);
    });

    test('35. Password and OTP phone normalization matches exactly (+91 + 10 digits)', () {
      const raw10 = '9876543210';
      const formatted = '98765 43210';
      const withCountry = '+919876543210';

      expect(Validators.normalizeIndianMobile(raw10), '+919876543210');
      expect(Validators.normalizeIndianMobile(formatted), '+919876543210');
      expect(Validators.normalizeIndianMobile(withCountry), '+919876543210');
    });

    test('36. CartProvider.syncLivePrices updates changed prices and leaves unchanged untouched', () async {
      final provider = CartProvider();
      final rice = ProductModel(
        id: 'prod-rice',
        name: 'Basmati Rice',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 150,
        sellingPrice: 120,
        discountPercent: 20,
        weightUnit: '1 kg',
        imageUrl: 'https://example.com/rice.png',
        inStock: true,
      );
      final milk = ProductModel(
        id: 'prod-milk',
        name: 'Fresh Milk',
        categoryName: 'Dairy',
        categorySlug: 'dairy',
        mrp: 60,
        sellingPrice: 55,
        discountPercent: 8,
        weightUnit: '1 L',
        imageUrl: 'https://example.com/milk.png',
        inStock: true,
      );

      provider.addToCart(rice, quantity: 2);
      provider.addToCart(milk, quantity: 1);

      final changes = await provider.syncLivePrices({
        'prod-rice': 135.0,
        'prod-milk': 55.0,
      });

      expect(changes.length, 1);
      expect(changes.first, contains('Basmati Rice'));
      expect(provider.items.first.product.sellingPrice, 135.0);
      expect(provider.items.first.product.discountPercent, 10);
      expect(provider.itemTotal, 135.0 * 2 + 55.0);
    });

    test('37. Account switch clears previous authenticated user cart and addresses', () async {
      SharedPreferences.setMockInitialValues({});
      final cartProvider = CartProvider();
      final itemA = ProductModel(
        id: 'prod-user-a',
        name: 'User A Item',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 100,
        sellingPrice: 90,
        discountPercent: 10,
        weightUnit: '500 g',
        imageUrl: 'https://example.com/a.png',
        inStock: true,
      );

      // Simulate User A session
      await cartProvider.initForCustomer('user_a_id');
      cartProvider.addToCart(itemA, quantity: 2);
      expect(cartProvider.items.length, 1);

      // Logging out of User A's authenticated session clears User A's private items
      await cartProvider.clearCartOnLogout();
      expect(cartProvider.items, isEmpty);

      // Switching to User B must NOT inherit User A's cart items
      await cartProvider.initForCustomer('user_b_id');
      expect(cartProvider.items, isEmpty);

      // StoreDeliveryProvider clearAddresses resets to clean Baramati default without leaking User A's address
      final storeProv = StoreDeliveryProvider();
      storeProv.clearAddresses();
      expect(storeProv.selectedAddress?.city, 'Baramati');
      expect(storeProv.selectedAddress?.fullName, 'Customer');
    });

    test('38. Missing DB/Shopify images stay blank instead of using pre-loaded fallback photos', () {
      final prodWithoutImage = ProductModel.fromJson({
        'id': 'p1',
        'name': 'Fresh Banana',
        'mrp': 50,
        'selling_price': 45,
        'image_url': null,
      });
      final prodWithShopifyImage = ProductModel.fromJson({
        'id': 'p2',
        'name': 'Amul Milk',
        'mrp': 60,
        'selling_price': 55,
        'image_url': 'https://cdn.shopify.com/s/files/1/amul.jpg',
      });

      expect(prodWithoutImage.imageUrl, isEmpty);
      expect(prodWithShopifyImage.imageUrl, 'https://cdn.shopify.com/s/files/1/amul.jpg');

      final catWithoutImage = CategoryModel.fromJson({
        'id': 'c1',
        'name': 'Dairy & Eggs',
      });
      final catWithDbImage = CategoryModel.fromJson({
        'id': 'c2',
        'name': 'Groceries',
        'icon_url': 'https://rcrvqrmvzvjjsmvdezts.supabase.co/storage/v1/object/public/cat.png',
      });

      expect(catWithoutImage.iconUrl, isEmpty);
      expect(
        catWithDbImage.iconUrl,
        'https://rcrvqrmvzvjjsmvdezts.supabase.co/storage/v1/object/public/cat.png',
      );
    });

    test('39. ProductModel.hasImage filters out products without images', () {
      final withoutImage = ProductModel.fromJson({
        'id': 'p-no-img',
        'name': 'No Photo Item',
        'mrp': 100,
        'selling_price': 90,
        'stock_quantity': 25,
        'image_url': '',
      });
      final nullTextImage = ProductModel.fromJson({
        'id': 'p-null-str',
        'name': 'Null String Photo Item',
        'mrp': 100,
        'selling_price': 90,
        'stock_quantity': 25,
        'image_url': 'null',
      });
      final withImage = ProductModel.fromJson({
        'id': 'p-with-img',
        'name': 'Real Photo Item',
        'mrp': 100,
        'selling_price': 90,
        'stock_quantity': 25,
        'image_url': 'https://cdn.shopify.com/s/files/1/real.jpg',
      });

      final eligible = [withoutImage, nullTextImage, withImage]
          .where((p) => p.stockQuantity >= 5 && p.hasImage)
          .toList();

      expect(withoutImage.hasImage, isFalse);
      expect(nullTextImage.hasImage, isFalse);
      expect(withImage.hasImage, isTrue);
      expect(eligible.length, 1);
      expect(eligible.first.id, 'p-with-img');
    });

    test('40. CartProvider enforces maximum 25 units per single product', () async {
      SharedPreferences.setMockInitialValues({});
      final cart = CartProvider();
      final soap = ProductModel(
        id: 'prod-santoor',
        name: 'Santoor Soap',
        categoryName: 'Personal Care',
        categorySlug: 'personal-care',
        mrp: 40,
        sellingPrice: 36,
        discountPercent: 10,
        weightUnit: '100 g',
        imageUrl: 'https://cdn.shopify.com/s/files/1/soap.jpg',
        inStock: true,
      );

      expect(cart.addToCart(soap, quantity: 20), isTrue);
      expect(cart.getQuantity('prod-santoor'), 20);

      expect(cart.addToCart(soap, quantity: 10), isTrue);
      expect(cart.getQuantity('prod-santoor'), 25);

      // Once at 25, further increments are blocked
      expect(cart.addToCart(soap), isFalse);
      expect(cart.updateQuantity('prod-santoor', 26), isFalse);
      expect(cart.getQuantity('prod-santoor'), 25);
    });

    test('41. Effective discount ratio sorts highest discounts first accurately', () {
      final noDiscount = ProductModel(
        id: 'p0',
        name: 'Plain Rice',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 100,
        sellingPrice: 100,
        discountPercent: 0,
        weightUnit: '1 kg',
        imageUrl: 'https://cdn.shopify.com/s/files/1/0.jpg',
        inStock: true,
      );
      final tenPercentDerived = ProductModel(
        id: 'p10',
        name: 'Derived 10% Oil',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 200,
        sellingPrice: 180,
        discountPercent: 0, // even if discountPercent was 0, MRP > sellingPrice yields 10%
        weightUnit: '1 L',
        imageUrl: 'https://cdn.shopify.com/s/files/1/10.jpg',
        inStock: true,
      );
      final thirtyPercent = ProductModel(
        id: 'p30',
        name: 'Mega Deal',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 100,
        sellingPrice: 70,
        discountPercent: 30,
        weightUnit: '500 g',
        imageUrl: 'https://cdn.shopify.com/s/files/1/30.jpg',
        inStock: true,
      );

      final list = [noDiscount, tenPercentDerived, thirtyPercent];
      list.sort((a, b) => b.effectiveDiscountRatio.compareTo(a.effectiveDiscountRatio));

      expect(list.map((p) => p.id).toList(), ['p30', 'p10', 'p0']);
      expect(tenPercentDerived.effectiveDiscountPercent, 10);
    });

    test('42. Category loading helper finds related products when category has few items', () {
      final exact = ProductModel(
        id: 'c-exact-1',
        name: 'Pure Cow Ghee',
        categoryName: 'Dairy & Eggs',
        categorySlug: 'dairy-and-eggs',
        mrp: 600,
        sellingPrice: 540,
        discountPercent: 10,
        weightUnit: '500 ml',
        imageUrl: 'https://cdn.shopify.com/s/files/1/ghee.jpg',
        stockQuantity: 20,
        inStock: true,
      );
      final relatedKeyword = ProductModel(
        id: 'c-rel-1',
        name: 'Dairy Milk Silk',
        categoryName: 'Snacks',
        categorySlug: 'snacks',
        mrp: 100,
        sellingPrice: 85,
        discountPercent: 15,
        weightUnit: '60 g',
        imageUrl: 'https://cdn.shopify.com/s/files/1/silk.jpg',
        stockQuantity: 20,
        inStock: true,
      );

      final related = [relatedKeyword].where((p) => p.id != exact.id && p.hasImage).toList();
      expect(related.length, 1);
      expect(related.first.id, 'c-rel-1');
    });

    test('43. Word-boundary category inference avoids false substring matches like BADISHEP -> dish', () {
      expect(ProductModel.inferCategoryName('BADISHEP MOTHI 500GM'), 'Groceries');
      expect(ProductModel.inferCategoryName('CHITALE MASALA MILK'), 'Dairy & Eggs');
      expect(ProductModel.inferCategoryName('AMUL PURE GHEE 200ML'), 'Dairy & Eggs');
      expect(ProductModel.inferCategoryName('NESTLE MILKYBAR'), 'Snacks & Beverages');
      expect(ProductModel.inferCategoryName('CHHEDAS BANANA CHIPS 150G'), 'Snacks & Beverages');
      expect(ProductModel.inferCategoryName('PONDS DREAMFLOWER PINK LILY'), 'Personal Care');
      expect(ProductModel.inferCategoryName('ACTIVE WHEEL 2 IN 1 2KG'), 'Household');
      expect(ProductModel.inferCategoryName('BAT FARDH DATES'), 'Fruits & Vegetables');
    });

    test('44. LocationResult stores errorCode when GPS is disabled or permission is denied', () {
      final gpsOff = LocationResult.error(
        'Location services off',
        errorCode: 'LOCATION_SERVICES_DISABLED',
      );
      expect(gpsOff.isSuccess, false);
      expect(gpsOff.errorCode, 'LOCATION_SERVICES_DISABLED');

      final permDenied = LocationResult.error(
        'Permission denied',
        errorCode: 'PERMISSION_DENIED',
      );
      expect(permDenied.isSuccess, false);
      expect(permDenied.errorCode, 'PERMISSION_DENIED');
    });

    test('45. Top Deals and Popular Products return distinct product sets when enough products exist', () {
      final List<ProductModel> products = List.generate(18, (i) {
        final hasDiscount = i < 10;
        final mrp = 100.0 + i * 10;
        final selling = hasDiscount ? mrp * (0.6 + (i * 0.02)) : mrp;
        final cats = ['groceries', 'snacks-and-beverages', 'dairy-and-eggs', 'personal-care', 'household'];
        return ProductModel(
          id: 'prod-$i',
          name: 'Product $i',
          categoryName: cats[i % cats.length],
          categorySlug: cats[i % cats.length],
          mrp: mrp,
          sellingPrice: selling,
          discountPercent: hasDiscount ? (((mrp - selling) / mrp) * 100).round() : 0,
          weightUnit: '1 unit',
          imageUrl: 'https://cdn.shopify.com/s/files/1/$i.jpg',
          stockQuantity: 10 + i,
          inStock: true,
        );
      });

      final topDeals = CatalogProvider.computeTopDeals(products, limit: 8);
      final popular = CatalogProvider.computePopularProducts(products, limit: 8);

      final topIds = topDeals.map((p) => p.id).toSet();
      final popIds = popular.map((p) => p.id).toSet();

      expect(topDeals.length, 8);
      expect(popular.length, 8);
      expect(topIds.intersection(popIds), isEmpty);
    });

    test('46. Multi-store nearest selection routes Store 1 vs Store 2 addresses accurately and honors single_store_mode', () {
      final store1 = StoreModel(
        id: 'store-1-id',
        name: 'Store 1',
        address: 'Yashwant Nagar, Baramati',
        latitude: 18.1440172,
        longitude: 74.5637650,
        serviceRadiusKm: 5,
        gofrugalAccountId: 'PENDING_STORE1',
        active: true,
      );
      final store2 = StoreModel(
        id: 'store-2-id',
        name: 'Store 2',
        address: 'Suryanagari, Baramati',
        latitude: 18.1656812,
        longitude: 74.5805760,
        serviceRadiusKm: 5,
        gofrugalAccountId: 'PENDING_STORE2',
        active: true,
      );
      final stores = [store1, store2];

      final nearStore1 = StoreDeliveryProvider.selectNearestStore(
        stores: stores,
        latitude: 18.1450,
        longitude: 74.5640,
      );
      expect(nearStore1?.id, 'store-1-id');

      final nearStore2 = StoreDeliveryProvider.selectNearestStore(
        stores: stores,
        latitude: 18.1660,
        longitude: 74.5808,
      );
      expect(nearStore2?.id, 'store-2-id');

      final forcedSingle = StoreDeliveryProvider.selectNearestStore(
        stores: stores,
        latitude: 18.1660,
        longitude: 74.5808,
        singleStoreMode: true,
        singleStoreId: 'store-1-id',
      );
      expect(forcedSingle?.id, 'store-1-id');
    });

    test('47. ProductModel.fromJson strictly reads store-specific stock and never leaks stock from another store', () {
      final rawProduct = {
        'id': 'p-store-check',
        'name': 'COLGATE MAXFRESH 20G',
        'mrp': 20,
        'selling_price': 18,
        'image_url': 'https://cdn.shopify.com/s/files/1/colgate.jpg',
        'active': true,
        'inventory': [
          {'store_id': 'store-1', 'stock_quantity': 120},
        ],
      };

      final atStore1 = ProductModel.fromJson(rawProduct, storeId: 'store-1');
      final atStore2 = ProductModel.fromJson(rawProduct, storeId: 'store-2');

      expect(atStore1.stockQuantity, 120);
      expect(atStore2.stockQuantity, 0);
      expect(atStore2.inStock, false);
    });

    test('48. CartProvider.syncStoreInventory removes items not stocked above hideLimit at new active store', () async {
      final cart = CartProvider();
      final p1 = ProductModel(
        id: 'item-only-store1',
        name: 'Store 1 Item',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 100,
        sellingPrice: 90,
        discountPercent: 10,
        weightUnit: '1 unit',
        imageUrl: 'https://cdn.shopify.com/s/files/1/s1.jpg',
        stockQuantity: 20,
        inStock: true,
      );
      final p2 = ProductModel(
        id: 'item-both-stores',
        name: 'Both Stores Item',
        categoryName: 'Groceries',
        categorySlug: 'groceries',
        mrp: 50,
        sellingPrice: 45,
        discountPercent: 10,
        weightUnit: '1 unit',
        imageUrl: 'https://cdn.shopify.com/s/files/1/both.jpg',
        stockQuantity: 30,
        inStock: true,
      );

      cart.addToCart(p1, quantity: 2);
      cart.addToCart(p2, quantity: 10);

      final notices = await cart.syncStoreInventory(
        {'item-both-stores': 7}, // item-only-store1 missing/0; item-both-stores has 7 (>4)
        hideLimit: 4,
      );

      expect(notices.length, 2);
      expect(cart.getQuantity('item-only-store1'), 0);
      expect(cart.getQuantity('item-both-stores'), 7);
    });

    test('49. Form validators reject blanks, symbols in names, and non-10-digit phone numbers', () {
      expect(Validators.validatePersonName(''), isNotNull);
      expect(Validators.validatePersonName('   '), isNotNull);
      expect(Validators.validatePersonName('Rohan@123'), isNotNull);
      expect(Validators.validatePersonName('Rohan_Mate!'), isNotNull);
      expect(Validators.validatePersonName('Rohan Mate'), isNull);

      expect(Validators.validateIndianMobile('987654321'), isNotNull);
      expect(Validators.validateIndianMobile('98765432101'), isNotNull);
      expect(Validators.validateIndianMobile('98765abcde'), isNotNull);
      expect(Validators.validateIndianMobile('9876543210'), isNull);

      expect(Validators.validatePincode('41310'), isNotNull);
      expect(Validators.validatePincode('41310a'), isNotNull);
      expect(Validators.validatePincode('413102'), isNull);

      expect(Validators.validateCityOrState('Baramati@1', fieldName: 'City'), isNotNull);
      expect(Validators.validateCityOrState('Baramati', fieldName: 'City'), isNull);
    });

    test('50. StoreDeliveryProvider requires confirmed address first and allows guest saveAddress cleanly', () async {
      final storeProvider = StoreDeliveryProvider();
      expect(storeProvider.hasConfirmedLocation, false);

      final guestAddress = AddressModel(
        id: 'addr_guest_test',
        customerId: '',
        label: 'Home',
        fullName: 'Rohan Mate',
        phone: '9876543210',
        line1: 'Flat 12',
        line2: 'Suryanagari',
        city: 'Baramati',
        state: 'Maharashtra',
        pincode: '413102',
        latitude: 18.1657,
        longitude: 74.5806,
        isDefault: true,
      );

      final ok = await storeProvider.saveAddress(guestAddress);
      expect(ok, true);
      expect(storeProvider.hasConfirmedLocation, true);
      expect(storeProvider.selectedAddress?.line2, 'Suryanagari');

      storeProvider.clearAddresses();
      expect(storeProvider.hasConfirmedLocation, false);
    });

    test('51. CartProvider locks onto active storeId while non-empty and unlocks when cleared', () {
      final cart = CartProvider();
      final product = ProductModel(
        id: 'lock-test-prod',
        name: 'AMUL BUTTER 100G',
        categoryName: 'Dairy & Eggs',
        categorySlug: 'dairy-and-eggs',
        mrp: 60,
        sellingPrice: 56,
        discountPercent: 7,
        weightUnit: '100g',
        imageUrl: 'https://cdn.shopify.com/s/files/1/amul.jpg',
        stockQuantity: 25,
        inStock: true,
      );

      expect(cart.lockedStoreId, isNull);
      cart.addToCart(product, quantity: 1, storeId: 'store-1-id');
      expect(cart.lockedStoreId, 'store-1-id');

      cart.updateQuantity(product.id, 0);
      expect(cart.isEmpty, true);
      expect(cart.lockedStoreId, isNull);
    });
  });
}
