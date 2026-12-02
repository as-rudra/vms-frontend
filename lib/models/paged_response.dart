/// Generic paginated response matching `vms_backend.vms_backend.dto.common.PagedResponse`.
class PagedResponse<T> {
  const PagedResponse({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.first,
    required this.last,
  });

  factory PagedResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> itemJson) fromItemJson,
  ) {
    final rawContent = json['content'];
    final items = rawContent is List
        ? rawContent
            .whereType<Map<String, dynamic>>()
            .map(fromItemJson)
            .toList()
        : <T>[];

    return PagedResponse<T>(
      content: items,
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? items.length,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? items.length,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? (items.isEmpty ? 0 : 1),
      first: (json['first'] as bool?) ?? true,
      last: (json['last'] as bool?) ?? true,
    );
  }

  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final bool first;
  final bool last;

  bool get isEmpty => content.isEmpty;
}

