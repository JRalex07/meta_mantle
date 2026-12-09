import '../cache/cache_store.dart';

/// Ensures tenant cache isolation, preventing cross-tenant data leaks.
class TenantCachePartitioner {
  const TenantCachePartitioner(this.cacheStore);

  final MetaMantleCacheStore cacheStore;

  /// Builds a fully isolated cache key partitioned by tenant, host, locale, and currency.
  String buildKey({
    required String tenantId,
    required String host,
    required String path,
    String locale = 'en',
    String currency = 'USD',
    Map<String, String> queryParameters = const {},
  }) {
    final cleanPath = path.isEmpty ? '/' : path;
    final sortedQuery = queryParameters.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final queryStr = sortedQuery
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
        )
        .join('&');

    return 'tenant:${Uri.encodeComponent(tenantId)}:host:${Uri.encodeComponent(host)}:loc:${Uri.encodeComponent(locale)}:cur:${Uri.encodeComponent(currency)}:path:$cleanPath?$queryStr';
  }

  /// Invalidates all cached pages belonging to a specific tenant.
  Future<void> invalidateTenant(String tenantId) async {
    await cacheStore.deleteByTag('tenant:$tenantId');
  }

  /// Generates tenant-specific cache tags to attach to [CacheEntry].
  Set<String> tenantTags(
    String tenantId, [
    List<String> additionalTags = const [],
  ]) {
    return {
      'tenant:$tenantId',
      for (final t in additionalTags) 'tenant:$tenantId:$t',
    };
  }
}
