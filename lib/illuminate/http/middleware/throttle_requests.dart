part of '../http.dart';

/// Built-in middleware: ThrottleRequests (`Illuminate\Routing\Middleware\ThrottleRequests`).
class ThrottleRequests implements HttpMiddleware {
  final int maxAttempts;
  final Duration decayDuration;
  final Map<String, List<DateTime>> _hits = {};

  ThrottleRequests({
    this.maxAttempts = 60,
    this.decayDuration = const Duration(minutes: 1),
  });

  @override
  FutureOr<dynamic> handle(dynamic request, FutureOr<dynamic> Function(dynamic request) next) async {
    final req = request is Request ? request : null;
    final key = req != null ? '${req.ip}:${req.path}' : 'global';
    final now = DateTime.now().toUtc();
    final cutoff = now.subtract(decayDuration);
    final bucket = (_hits[key] ??= <DateTime>[])
      ..removeWhere((t) => t.isBefore(cutoff));

    if (bucket.length >= maxAttempts) {
      final retryAfter = bucket.first.add(decayDuration).difference(now).inSeconds.clamp(1, decayDuration.inSeconds);
      return JsonResponse(
        {'message': 'Too Many Attempts.'},
        429,
        {
          'retry-after': '$retryAfter',
          'x-ratelimit-limit': '$maxAttempts',
          'x-ratelimit-remaining': '0',
        },
      );
    }

    bucket.add(now);
    final remaining = (maxAttempts - bucket.length).clamp(0, maxAttempts);
    final response = await next(request);
    if (response is Response) {
      response.header('x-ratelimit-limit', '$maxAttempts');
      response.header('x-ratelimit-remaining', '$remaining');
    }
    return response;
  }
}
