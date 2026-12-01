import 'package:flutter/material.dart';

/// Pricing types for services
class ServicePricingType {
  static const int fixed = 0;
  static const int hourly = 1;
  static const int daily = 2;
  static const int custom = 3;

  static String getLabel(int type) {
    switch (type) {
      case fixed:
        return 'Fixed Price';
      case hourly:
        return 'Hourly Rate';
      case daily:
        return 'Daily Rate';
      case custom:
        return 'Custom Price';
      default:
        return 'Fixed Price';
    }
  }

  static List<int> get all => [fixed, hourly, daily, custom];
}

/// Duration units for services
class ServiceDurationUnit {
  static const int minutes = 0;
  static const int hours = 1;
  static const int days = 2;

  static String getLabel(int unit) {
    switch (unit) {
      case minutes:
        return 'Minutes';
      case hours:
        return 'Hours';
      case days:
        return 'Days';
      default:
        return 'Minutes';
    }
  }

  static String getShortLabel(int unit) {
    switch (unit) {
      case minutes:
        return 'mins';
      case hours:
        return 'hrs';
      case days:
        return 'days';
      default:
        return 'mins';
    }
  }

  static List<int> get all => [minutes, hours, days];
}

/// Location types for where a service is performed
class ServiceLocationType {
  static const int businessPremises = 0;
  static const int customerLocation = 1;
  static const int online = 2;
  static const int custom = 3;

  static String getLabel(int type) {
    switch (type) {
      case businessPremises:
        return 'Business Premises';
      case customerLocation:
        return 'Customer Location';
      case online:
        return 'Online / Remote';
      case custom:
        return 'Other Location';
      default:
        return 'Business Premises';
    }
  }

  static List<int> get all => [businessPremises, customerLocation, online, custom];
}

/// Payment status conventions
class ServicePaymentStatus {
  static const int unpaid = 0;
  static const int partiallyPaid = 1;
  static const int fullyPaid = 2;

  static String getLabel(int status) {
    switch (status) {
      case unpaid:
        return 'Unpaid';
      case partiallyPaid:
        return 'Partially Paid';
      case fullyPaid:
        return 'Fully Paid';
      default:
        return 'Unpaid';
    }
  }

  static Color getColor(int status) {
    switch (status) {
      case unpaid:
        return Colors.red;
      case partiallyPaid:
        return Colors.orange;
      case fullyPaid:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}

/// Fulfilment / service status conventions
class ServiceFulfilmentStatus {
  static const int pending = 0;
  static const int scheduled = 1;
  static const int ongoing = 2;
  static const int completed = 3;
  static const int cancelled = 4;

  static String getLabel(int status) {
    switch (status) {
      case pending:
        return 'Pending';
      case scheduled:
        return 'Scheduled';
      case ongoing:
        return 'Ongoing';
      case completed:
        return 'Completed';
      case cancelled:
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  static Color getColor(int status) {
    switch (status) {
      case pending:
        return Colors.amber.shade700;
      case scheduled:
        return Colors.blue;
      case ongoing:
        return Colors.purple;
      case completed:
        return Colors.green;
      case cancelled:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  static List<int> get all => [pending, scheduled, ongoing, completed, cancelled];
}

