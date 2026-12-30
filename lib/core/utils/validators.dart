class Validators {
  static String? validateIndianMobile(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your mobile number';
    }
    final trimmed = value.trim();
    if (!RegExp(r'^[0-9+\s-]+$').hasMatch(trimmed)) {
      return 'Mobile number should contain only digits';
    }
    final clean = trimmed.replaceAll(RegExp(r'\D'), '');
    if (clean.length == 10) {
      return null;
    }
    if (clean.length == 12 && clean.startsWith('91')) {
      return null;
    }
    return 'Please enter a valid 10-digit mobile number';
  }

  static String normalizeIndianMobile(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) {
      return '+91$digits';
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+$digits';
    }
    return phone;
  }

  static String? validateOtp(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter OTP';
    }
    final clean = value.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      return 'OTP must be 6 digits';
    }
    return null;
  }

  static String? validatePersonName(String? value, {String fieldName = 'Full Name'}) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter $fieldName';
    }
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      return '$fieldName must be at least 2 characters';
    }
    if (!RegExp(r'^[A-Za-z]+(?:\s+[A-Za-z]+)*$').hasMatch(trimmed)) {
      return '$fieldName should contain only letters and spaces (no symbols or numbers)';
    }
    return null;
  }

  static String? validateAddressLine(
    String? value, {
    required String fieldName,
    bool required = true,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return required ? '$fieldName is required' : null;
    }
    if (!RegExp(r'[A-Za-z0-9]').hasMatch(trimmed)) {
      return '$fieldName must include valid letters or numbers';
    }
    if (!RegExp(r"^[A-Za-z0-9\s,./#\-&()']+$").hasMatch(trimmed)) {
      return '$fieldName contains unsupported symbols';
    }
    return null;
  }

  static String? validateCityOrState(String? value, {required String fieldName}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '$fieldName is required';
    }
    if (!RegExp(r'^[A-Za-z]+(?:\s+[A-Za-z]+)*$').hasMatch(trimmed)) {
      return '$fieldName should contain only letters';
    }
    return null;
  }

  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? validatePincode(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'PIN Code is required';
    }
    final trimmed = value.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(trimmed)) {
      return 'Please enter a valid 6-digit PIN Code';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null; // Optional
    }
    final emailRegex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? validateDobOptional(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final match = RegExp(r'^(\d{2})\s*[/-]\s*(\d{2})\s*[/-]\s*(\d{4})$').firstMatch(trimmed);
    if (match == null) {
      return 'Enter Date of Birth as DD/MM/YYYY';
    }
    final day = int.tryParse(match.group(1) ?? '') ?? 0;
    final month = int.tryParse(match.group(2) ?? '') ?? 0;
    final year = int.tryParse(match.group(3) ?? '') ?? 0;
    if (day < 1 || day > 31 || month < 1 || month > 12 || year < 1900 || year > DateTime.now().year) {
      return 'Please enter a valid Date of Birth';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter a password';
    }
    if (value.trim().length < 8) {
      return 'Password must be at least 8 characters';
    }
    return null;
  }
}