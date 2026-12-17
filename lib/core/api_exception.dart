sealed class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}

class NetworkException extends ApiException {
  const NetworkException([
    super.message = 'Tidak ada koneksi internet atau server tidak merespons.',
  ]);
}

class UnauthorizedException extends ApiException {
  const UnauthorizedException([
    super.message = 'Sesi tidak valid, silakan login kembali.',
  ]);
}

class ForbiddenException extends ApiException {
  const ForbiddenException([
    super.message = 'Anda tidak memiliki hak akses untuk tindakan ini.',
  ]);
}

class NotFoundException extends ApiException {
  const NotFoundException([super.message = 'Data tidak ditemukan.']);
}

class ValidationException extends ApiException {
  final Map<String, List<String>> errors;
  const ValidationException(super.message, {this.errors = const {}});
}

class ConflictException extends ValidationException {
  const ConflictException(super.message, {super.errors});
}

class RateLimitException extends ApiException {
  final int? retryAfterSeconds;
  const RateLimitException(super.message, {this.retryAfterSeconds});
}

class ServerException extends ApiException {
  const ServerException([
    super.message = 'Terjadi gangguan pada server, coba beberapa saat lagi.',
  ]);
}