/// Hiérarchie d'exceptions typées de l'application CIME.
sealed class CimeException implements Exception {
  const CimeException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() =>
      cause == null ? '$runtimeType: $message' : '$runtimeType: $message ($cause)';
}

final class TileDownloadException extends CimeException {
  const TileDownloadException(
    String message, {
    this.statusCode,
    Object? cause,
  }) : super(message, cause);

  final int? statusCode;
}

final class TileCancelledException extends CimeException {
  const TileCancelledException() : super('Tuile annulée hors écran');
}

final class GpxParseException extends CimeException {
  const GpxParseException(super.message, [super.cause]);
}

final class StorageException extends CimeException {
  const StorageException(super.message, [super.cause]);
}

final class GpsPermissionException extends CimeException {
  const GpsPermissionException(super.message, [super.cause]);
}

final class WeatherFetchException extends CimeException {
  const WeatherFetchException(super.message, [super.cause]);
}
