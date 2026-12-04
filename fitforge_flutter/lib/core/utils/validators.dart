/// Form validators. Each returns null when the value is valid, or a message to show under the field.
/// The rules match the server's Zod schemas so that a form that passes here is not rejected there.
class Validators {
  Validators._();

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? email(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Email is required';
    if (!_email.hasMatch(s)) return 'Enter a valid email address';
    return null;
  }

  static String? password(String? v) {
    final s = v ?? '';
    if (s.isEmpty) return 'Password is required';
    if (s.length < 8) return 'Use at least 8 characters';
    if (!RegExp('[A-Za-z]').hasMatch(s)) return 'Include at least one letter';
    if (!RegExp('[0-9]').hasMatch(s)) return 'Include at least one number';
    return null;
  }

  static String? loginPassword(String? v) => (v == null || v.isEmpty) ? 'Password is required' : null;

  static String? confirm(String? v, String original) => v != original ? 'Passwords do not match' : null;

  static String? name(String? v, {String label = 'Name', int min = 2, int max = 60}) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return '$label is required';
    if (s.length < min) return '$label must be at least $min characters';
    if (s.length > max) return '$label must be $max characters or fewer';
    return null;
  }

  static String? maxLength(String? v, int max) => (v ?? '').trim().length > max ? 'Keep this under $max characters' : null;

  /// Whole number between [min] and [max].
  static String? intRange(String? v, int min, int max, {String label = 'Value'}) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return '$label is required';
    final n = int.tryParse(s);
    if (n == null) return 'Enter a whole number';
    if (n < min || n > max) return '$label must be between $min and $max';
    return null;
  }

  /// Decimal between [min] and [max]; accepts a comma as decimal separator.
  static String? decimalRange(String? v, double min, double max, {String label = 'Value', bool required = true}) {
    final s = v?.trim().replaceAll(',', '.') ?? '';
    if (s.isEmpty) return required ? '$label is required' : null;
    final n = double.tryParse(s);
    if (n == null) return 'Enter a number';
    if (n < min || n > max) return '$label must be between ${_fmt(min)} and ${_fmt(max)}';
    return null;
  }

  static String? serverUrl(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return null; // empty = use the default
    final uri = Uri.tryParse(s);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
      return 'Enter a full address such as https://example.com';
    }
    return null;
  }

  static String _fmt(double d) => d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toString();
}
