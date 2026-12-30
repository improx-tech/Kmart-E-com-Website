import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class TermsAndPrivacyScreen extends StatelessWidget {
  final int initialTabIndex;

  const TermsAndPrivacyScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final safeIndex = initialTabIndex.clamp(0, 5);
    return DefaultTabController(
      length: 6,
      initialIndex: safeIndex,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('About & Policies'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => Navigator.of(context).pop(),
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: AppColors.primaryRed,
            labelColor: AppColors.primaryRed,
            unselectedLabelColor: AppColors.textSecondary,
            labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            tabs: [
              Tab(text: 'Terms & Conditions'),
              Tab(text: 'Privacy Policy'),
              Tab(text: 'About K MART'),
              Tab(text: 'Shipping & Delivery'),
              Tab(text: 'Cancellation'),
              Tab(text: 'Returns & Refunds'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _PolicyDocumentView(
              heading: 'Terms & Conditions',
              updatedText: 'Last updated: October 2026',
              sections: [
                _PolicySection(
                  '1. Acceptance of Terms',
                  'By accessing or using the K MART website or mobile application, you agree to be bound by these Terms & Conditions. If you do not agree to any part of these terms, please do not use our services.',
                ),
                _PolicySection(
                  '2. Use of the Platform',
                  '• You must be at least 18 years old or using the platform under adult supervision.\n'
                  '• You agree to provide accurate and complete information when placing an order.\n'
                  '• You are responsible for keeping your account credentials confidential.\n'
                  '• Misuse of the platform, including fraudulent orders, will result in account suspension.',
                ),
                _PolicySection(
                  '3. Product Information',
                  'We strive to display product descriptions, images, and prices as accurately as possible. However, K MART does not warrant that product descriptions or other content is error-free. Prices and availability are subject to change without prior notice.',
                ),
                _PolicySection(
                  '4. Orders & Payment',
                  '• Placing an order constitutes an offer to purchase. We reserve the right to accept or decline any order.\n'
                  '• Payment is currently accepted via Cash on Delivery (COD) and UPI/online payment as available.\n'
                  '• In the event of a payment failure, the order will not be confirmed.',
                ),
                _PolicySection(
                  '5. Intellectual Property',
                  'All content on this platform — including logos, text, images, and software — is the property of K MART and is protected by applicable copyright and trademark laws.',
                ),
                _PolicySection(
                  '6. Limitation of Liability',
                  'K MART shall not be liable for any indirect, incidental, or consequential damages arising from the use of our platform or products purchased through it.',
                ),
                _PolicySection(
                  '7. Governing Law',
                  'These terms are governed by and construed in accordance with the laws of India. Any disputes shall be subject to the exclusive jurisdiction of the courts in Baramati, Maharashtra.',
                ),
                _PolicySection(
                  '8. Changes to Terms',
                  'We reserve the right to update these terms at any time. Continued use of the platform after changes are posted constitutes your acceptance of the revised terms.',
                ),
                _PolicySection(
                  '9. Contact Us',
                  'For questions regarding these Terms & Conditions, contact us at:\n'
                  '• Email: support@kmart.com\n'
                  '• Phone / WhatsApp: +91 99750 40003\n'
                  '• Location: Baramati, Maharashtra - 413102',
                ),
              ],
            ),
            _PolicyDocumentView(
              heading: 'Privacy Policy',
              updatedText: 'Last updated: October 2026',
              sections: [
                _PolicySection(
                  '1. Information We Collect',
                  'We collect personal information that you provide when registering, placing an order, or contacting us, including: name, phone number, delivery address, and email address (optional). We also collect device information and usage data automatically.',
                ),
                _PolicySection(
                  '2. How We Use Your Information',
                  'We use your information to:\n'
                  '• Process and deliver your orders\n'
                  '• Send order confirmations and delivery updates via SMS/WhatsApp\n'
                  '• Improve our platform and customer service\n'
                  '• Prevent fraud and ensure security\n'
                  '• Comply with legal obligations',
                ),
                _PolicySection(
                  '3. Sharing of Information',
                  'We do not sell your personal information. We may share your data with:\n'
                  '• Delivery partners to fulfill orders\n'
                  '• Payment gateways (e.g., Razorpay) to process transactions securely\n'
                  '• Law enforcement or regulatory authorities if required by law',
                ),
                _PolicySection(
                  '4. Data Retention',
                  'We retain your order and account data for as long as necessary to provide our services and comply with statutory legal requirements.',
                ),
                _PolicySection(
                  '5. Cookies & Local Storage',
                  'Our website and app use essential local storage and session tokens to maintain login persistence, guest cart contents, and enhance your shopping experience.',
                ),
                _PolicySection(
                  '6. Data Security',
                  'We implement industry-standard security measures, including HTTPS encryption, Supabase Row-Level Security, and restricted access controls, to protect your personal information.',
                ),
                _PolicySection(
                  '7. Your Rights',
                  'You may request access to, correction of, or deletion of your personal data by contacting us at support@kmart.com.',
                ),
                _PolicySection(
                  '8. Contact Us',
                  'If you have any questions or concerns about this Privacy Policy, please reach out to:\n'
                  '• Email: support@kmart.com\n'
                  '• Phone / WhatsApp: +91 99750 40003\n'
                  '• Address: K MART, Baramati, Maharashtra - 413102',
                ),
              ],
            ),
            _PolicyDocumentView(
              heading: 'About K MART',
              updatedText: 'You Move K Mart! • Daily Essentials, Delivered',
              sections: [
                _PolicySection(
                  'Our Mission',
                  'K MART brings fresh groceries, kitchen staples, snacks, household supplies, and personal care products directly from our local store hub to your doorstep with honest pricing and reliable slot-based delivery.',
                ),
                _PolicySection(
                  'Local Store Hub — Baramati',
                  'We operate from our Baramati store hub (Maharashtra - 413102), serving doorstep deliveries across Baramati and nearby neighborhoods as well as convenient Self-Pickup directly from the store.',
                ),
                _PolicySection(
                  'Why Shop With K MART?',
                  '• Genuine branded groceries and daily essentials\n'
                  '• Transparent pricing with zero hidden handling or platform fees\n'
                  '• Flexible delivery slots (Today + next 3 calendar days)\n'
                  '• Direct customer care via WhatsApp, Call, and SMS at +91 99750 40003',
                ),
              ],
            ),
            _PolicyDocumentView(
              heading: 'Shipping & Delivery Policy',
              updatedText: 'Service Area: Baramati & Nearby Hubs',
              sections: [
                _PolicySection(
                  '1. Delivery Modes',
                  '• Doorstep Delivery: Choose any available upcoming delivery slot during checkout.\n'
                  '• Store Self-Pickup: Pick up your packed order directly from our K MART store with ₹0 delivery charges.',
                ),
                _PolicySection(
                  '2. Delivery Charges',
                  '• First 3 Eligible Deliveries: ₹0 (FREE promotional delivery)\n'
                  '• Orders ₹1,000 and above: ₹30\n'
                  '• Orders below ₹1,000: ₹40\n'
                  '• Store Self-Pickup: ₹0 (Always FREE)\n'
                  '• Minimum Order Value: ₹500',
                ),
                _PolicySection(
                  '3. Delivery Time Slots',
                  'Customers can schedule deliveries for Today (remaining valid slots) or the next 3 calendar days. Expired slots are automatically disabled so every booked slot is fulfilled on time.',
                ),
              ],
            ),
            _PolicyDocumentView(
              heading: 'Cancellation Policy',
              updatedText: 'Last updated: October 2026',
              sections: [
                _PolicySection(
                  '1. Order Cancellation Window',
                  'You may request cancellation of an order before it is packed or dispatched for delivery. Once an order moves to Out for Delivery, cancellation is generally not available.',
                ),
                _PolicySection(
                  '2. How to Request Cancellation',
                  'Contact our support team immediately with your Order Number (#KM...) via:\n'
                  '• WhatsApp: +91 99750 40003\n'
                  '• Phone Call: +91 99750 40003\n'
                  '• Email: support@kmart.com',
                ),
                _PolicySection(
                  '3. Store-Initiated Cancellations',
                  'If an item becomes unavailable due to sudden inventory changes, K MART will notify you promptly and process a full refund for any prepaid amount.',
                ),
              ],
            ),
            _PolicyDocumentView(
              heading: 'Returns & Refunds Policy',
              updatedText: 'Last updated: October 2026',
              sections: [
                _PolicySection(
                  '1. Eligible Returns',
                  'Items that are damaged, expired, defective, or incorrect at the time of delivery/pickup are eligible for return or replacement. Please inspect perishable items upon delivery and report issues within 24 hours.',
                ),
                _PolicySection(
                  '2. Non-Returnable Items',
                  'Opened, partially consumed, or tampered packaged goods cannot be returned unless a quality defect is reported immediately after delivery.',
                ),
                _PolicySection(
                  '3. Refund Processing',
                  '• Online / UPI / Card Payments (Razorpay): Approved refunds are credited back to the original payment source within 5–7 business days.\n'
                  '• Cash on Delivery (COD): Refunded via UPI bank transfer or adjusted against replacement items after verification.',
                ),
                _PolicySection(
                  '4. Support Contact',
                  'Share photos of damaged/incorrect items on WhatsApp at +91 99750 40003 or email support@kmart.com with your Order ID.',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicySection {
  final String title;
  final String body;
  const _PolicySection(this.title, this.body);
}

class _PolicyDocumentView extends StatelessWidget {
  final String heading;
  final String updatedText;
  final List<_PolicySection> sections;

  const _PolicyDocumentView({
    required this.heading,
    required this.updatedText,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navyDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  updatedText,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const Divider(height: 24),
                for (final section in sections)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navyDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          section.body,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
