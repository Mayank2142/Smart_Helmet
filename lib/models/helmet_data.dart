class HelmetData {
  final double ax;
  final double ay;
  final double az;
  final double impactForce;
  final bool helmetWorn;
  final SystemState systemState;
  final bool crashDetected;
  final bool esp32Online;
  final DateTime? lastUpdated;

  const HelmetData({
    required this.ax,
    required this.ay,
    required this.az,
    required this.impactForce,
    required this.helmetWorn,
    required this.systemState,
    required this.crashDetected,
    required this.esp32Online,
    this.lastUpdated,
  });

  factory HelmetData.empty() => HelmetData(
        ax: 0.0,
        ay: 0.0,
        az: 0.0,
        impactForce: 0.0,
        helmetWorn: false,
        systemState: SystemState.monitoring,
        crashDetected: false,
        esp32Online: false,
        lastUpdated: null,
      );

  factory HelmetData.fromMap(Map<dynamic, dynamic> map) {
    try {
      return HelmetData(
        ax: _toDouble(map['ax']),
        ay: _toDouble(map['ay']),
        az: _toDouble(map['az']),
        impactForce: _toDouble(map['magnitude']) > 0 ? _toDouble(map['magnitude']) : _toDouble(map['impact_force']),
        helmetWorn: map['helmet_worn'] == true,
        systemState: SystemState.fromString(map['system_state']?.toString() ?? ''),
        crashDetected: map['crash_detected'] == true,
        esp32Online: map['esp32_online'] == true,
        lastUpdated: map['last_updated'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
                (map['last_updated'] as num).toInt(),
              )
            : null,
      );
    } catch (e) {
      print('Error parsing HelmetData: $e');
      return HelmetData.empty();
    }
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  HelmetData copyWith({
    double? ax,
    double? ay,
    double? az,
    double? impactForce,
    bool? helmetWorn,
    SystemState? systemState,
    bool? crashDetected,
    bool? esp32Online,
    DateTime? lastUpdated,
  }) {
    return HelmetData(
      ax: ax ?? this.ax,
      ay: ay ?? this.ay,
      az: az ?? this.az,
      impactForce: impactForce ?? this.impactForce,
      helmetWorn: helmetWorn ?? this.helmetWorn,
      systemState: systemState ?? this.systemState,
      crashDetected: crashDetected ?? this.crashDetected,
      esp32Online: esp32Online ?? this.esp32Online,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  /// Total acceleration magnitude (G-force)
  double get totalAcceleration {
    return (ax * ax + ay * ay + az * az).abs();
  }

  /// Tilt angle in degrees from vertical
  double get tiltAngle {
    final mag = (ax * ax + ay * ay + az * az);
    if (mag == 0) return 0;
    return (az / mag).abs() * 90;
  }

  @override
  String toString() =>
      'HelmetData(ax: $ax, ay: $ay, az: $az, impact: $impactForce, '
      'worn: $helmetWorn, state: $systemState, crash: $crashDetected)';
}

enum SystemState {
  monitoring,
  impactDetected,
  crashConfirmed;

  factory SystemState.fromString(String value) {
    switch (value.toLowerCase()) {
      case 'impact_detected':
      case 'impact detected':
        return SystemState.impactDetected;
      case 'crash_confirmed':
      case 'crash confirmed':
      case 'crash':
        return SystemState.crashConfirmed;
      default:
        return SystemState.monitoring;
    }
  }

  String get displayName {
    switch (this) {
      case SystemState.monitoring:
        return 'Monitoring';
      case SystemState.impactDetected:
        return 'Impact Detected';
      case SystemState.crashConfirmed:
        return 'Crash Confirmed';
    }
  }

  String get emoji {
    switch (this) {
      case SystemState.monitoring:
        return '🛡️';
      case SystemState.impactDetected:
        return '⚡';
      case SystemState.crashConfirmed:
        return '🚨';
    }
  }
}
