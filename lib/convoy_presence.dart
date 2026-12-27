/// Live membership is independent of GPS sharing. Identity identifies the
/// participant and connectionId identifies a particular server-side connection.
class RoadProOnlineDriver {
  final String connectionId;
  final String name;
  final String vehicleType;
  const RoadProOnlineDriver(this.connectionId, this.name,
      {this.vehicleType = 'car'});

  RoadProOnlineDriver withDetails(String name, String vehicleType) =>
      RoadProOnlineDriver(connectionId, name.isEmpty ? this.name : name,
          vehicleType: vehicleType);
}

/// Retain details only if both the identity and the current connection match.
Map<String, RoadProOnlineDriver> reconcileOnlineDrivers(
    Map<String, RoadProOnlineDriver> previous,
    Map<String, RoadProOnlineDriver> current) {
  return {
    for (final entry in current.entries)
      entry.key: previous[entry.key]?.connectionId == entry.value.connectionId
          ? previous[entry.key]!
          : entry.value,
  };
}

/// Drop positions immediately on departure or replacement of a connection.
Map<String, T> retainOnlineLocations<T>(
    Map<String, T> locations,
    Map<String, RoadProOnlineDriver> previous,
    Map<String, RoadProOnlineDriver> current) {
  return {
    for (final entry in locations.entries)
      if (current.containsKey(entry.key) &&
          previous[entry.key]?.connectionId == current[entry.key]?.connectionId)
        entry.key: entry.value,
  };
}
