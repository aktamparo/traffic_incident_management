/// Uniform date formatting utility for the entire app
class DateFormatter {
  /// Formats a DateTime or ISO string to "Jan 04 2024, 11:30 AM" format (12-hour with AM/PM)
  static String formatDateTime(dynamic dateInput) {
    if (dateInput == null) return '-';

    DateTime dateTime;

    // Handle both DateTime objects and ISO string inputs
    if (dateInput is DateTime) {
      dateTime = dateInput;
    } else if (dateInput is String) {
      if (dateInput.isEmpty) return '-';
      try {
        dateTime = DateTime.parse(dateInput);
      } catch (e) {
        return '-';
      }
    } else {
      return '-';
    }

    try {
      const monthNames = [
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
      final month = monthNames[dateTime.month - 1];
      final day = dateTime.day.toString().padLeft(2, '0');
      final year = dateTime.year;
      
      // Convert to 12-hour format with AM/PM
      final hour = dateTime.hour;
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final ampm = hour >= 12 ? 'PM' : 'AM';
      final hour12 = hour > 12 ? (hour - 12) : (hour == 0 ? 12 : hour);
      final hour12String = hour12.toString().padLeft(2, '0');
      
      return '$month $day $year, $hour12String:$minute $ampm';
    } catch (e) {
      return '-';
    }
  }
}
