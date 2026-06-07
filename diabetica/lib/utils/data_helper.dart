class DateHelper {
  static String getFormattedDate(DateTime date) {
    return '${date.day} ${_getMonth(date.month)}, ${date.year}';
  }

  /// Format a raw scan_date string (e.g. "2026-05-09 05:25:46.205") into a
  /// readable "9 May, 2026 · 5:25 AM". Falls back gracefully on bad input.
  static String formatRaw(String raw) {
    if (raw.isEmpty) return 'Unknown date';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw.length >= 10 ? raw.substring(0, 10) : raw;
    final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final mm = dt.minute.toString().padLeft(2, '0');
    final ap = dt.hour < 12 ? 'AM' : 'PM';
    return '${getFormattedDate(dt)} · $h12:$mm $ap';
  }

  static String _getMonth(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[month - 1];
  }
}
