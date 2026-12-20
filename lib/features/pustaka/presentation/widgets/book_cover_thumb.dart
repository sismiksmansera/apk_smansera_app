import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/pustaka_repository.dart';

class BookCoverThumb extends StatelessWidget {
  const BookCoverThumb({
    super.key,
    required this.sampul,
    this.biblioId,
    this.width = 58,
    this.height = 82,
    this.borderRadius = 10,
    this.hasEbook = false,
  });

  final dynamic sampul;
  final int? biblioId;
  final double width;
  final double height;
  final double borderRadius;
  final bool hasEbook;

  @override
  Widget build(BuildContext context) {
    final url = PustakaRepository.coverUrl(sampul, biblioId: biblioId);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryDark.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: url != null
            ? Image.network(
                url,
                width: width,
                height: height,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return _fallbackCover(loading: true);
                },
                errorBuilder: (_, __, ___) => _fallbackCover(),
              )
            : _fallbackCover(),
      ),
    );
  }

  Widget _fallbackCover({bool loading = false}) {
    return Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        gradient: AppTheme.pustakaGradient,
      ),
      child: Center(
        child: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white70,
                ),
              )
            : Icon(
                hasEbook
                    ? Icons.picture_as_pdf_rounded
                    : Icons.menu_book_rounded,
                color: Colors.white.withValues(alpha: 0.9),
                size: width * 0.42,
              ),
      ),
    );
  }
}
