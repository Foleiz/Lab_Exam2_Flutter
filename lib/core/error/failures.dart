abstract class Failure {
  final String message;
  const Failure({this.message = 'An error occurred'});
}

class ServerFailure extends Failure {
  const ServerFailure({super.message = 'Server Error'});
}

class CacheFailure extends Failure {
  const CacheFailure({super.message = 'Cache Error'});
}

class NetworkFailure extends Failure {
  const NetworkFailure({super.message = 'Network Error'});
}

class ValidationFailure extends Failure {
  const ValidationFailure({super.message = 'Validation Error'});
}

class DatabaseFailure extends Failure {
  const DatabaseFailure({super.message = 'Database Error'});
}

class GeneralFailure extends Failure {
  const GeneralFailure({super.message = 'Unexpected Error'});
}
