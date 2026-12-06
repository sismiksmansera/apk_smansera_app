import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/modern_widgets.dart';
import '../domain/auth_state.dart';
import 'auth_controller.dart';

/// Badge logo sekolah yang dimuat langsung dari branding SISMIK.
class SchoolLogoBadge extends StatelessWidget {
  const SchoolLogoBadge({
    super.key,
    required this.logoUrl,
    this.size = 34,
    this.padding = 4,
    this.onDark = true,
  });

  final String logoUrl;
  final double size;
  final double padding;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.94)
            : Colors.white,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: onDark
              ? Colors.white.withValues(alpha: 0.5)
              : AppTheme.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.ink.withValues(alpha: onDark ? 0.14 : 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        logoUrl,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          Icons.school_rounded,
          size: size * 0.52,
          color: AppTheme.primary,
        ),
      ),
    );
  }
}

/// Avatar profil user (Guru/Guru BK/Siswa) dari SISMIK yang dapat diketuk
/// untuk melihat foto utuh dan mengganti foto profil.
class UserProfileAvatar extends StatelessWidget {
  const UserProfileAvatar({
    super.key,
    required this.user,
    this.size = 50,
    this.onTap,
    this.showEditBadge = true,
  });

  final UserProfile user;
  final double size;
  final VoidCallback? onTap;
  final bool showEditBadge;

  @override
  Widget build(BuildContext context) {
    final fotoUrl = user.resolvedFotoUrl;
    final badgeSize = (size * 0.34).clamp(15.0, 20.0);

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.55),
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: fotoUrl != null && fotoUrl.isNotEmpty
                  ? Image.network(
                      fotoUrl,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _InitialsFallback(
                        initials: user.initials,
                        fontSize: size * 0.36,
                      ),
                    )
                  : _InitialsFallback(
                      initials: user.initials,
                      fontSize: size * 0.36,
                    ),
            ),
            if (showEditBadge && onTap != null)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: badgeSize,
                  height: badgeSize,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.primary, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    size: badgeSize * 0.58,
                    color: AppTheme.primary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InitialsFallback extends StatelessWidget {
  const _InitialsFallback({
    required this.initials,
    required this.fontSize,
  });

  final String initials;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      initials,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    );
  }
}

/// Membuka modal terpusat yang menampilkan foto profil utuh (dapat di-zoom)
/// beserta tombol untuk mengganti foto profil ke server SISMIK.
Future<void> showUserPhotoProfileModal(BuildContext context, WidgetRef ref) {
  return showAuroraCenterModal<void>(
    context: context,
    maxWidth: 420,
    maxHeightFraction: 0.84,
    builder: (ctx) => _UserPhotoModalContent(parentContext: context),
  );
}

class _UserPhotoModalContent extends ConsumerStatefulWidget {
  const _UserPhotoModalContent({required this.parentContext});

  final BuildContext parentContext;

  @override
  ConsumerState<_UserPhotoModalContent> createState() =>
      _UserPhotoModalContentState();
}

class _UserPhotoModalContentState
    extends ConsumerState<_UserPhotoModalContent> {
  bool _uploading = false;
  String? _errorMsg;

  Future<void> _pickAndUpload(ImageSource source) async {
    final messenger = ScaffoldMessenger.of(widget.parentContext);
    setState(() => _errorMsg = null);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) setState(() => _errorMsg = 'File gambar kosong.');
        return;
      }

      if (!mounted) return;
      setState(() => _uploading = true);
      final filename = picked.name.trim().isNotEmpty
          ? picked.name.trim()
          : 'profil_${DateTime.now().millisecondsSinceEpoch}.jpg';

      await ref
          .read(authControllerProvider.notifier)
          .uploadProfilePhoto(bytes: bytes, filename: filename);

      if (!mounted) return;
      setState(() => _uploading = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Foto profil berhasil diperbarui di SISMIK'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _errorMsg = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return const SizedBox.shrink();
    final fotoUrl = user.resolvedFotoUrl;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SchoolLogoBadge(
                logoUrl: user.resolvedSekolahLogoUrl,
                size: 36,
                padding: 4,
                onDark: false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      '${user.role.label} • ${user.identityNumber}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _uploading ? null : () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: AppTheme.muted,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 300,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (fotoUrl != null && fotoUrl.isNotEmpty)
                  InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Image.network(
                      fotoUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) {
                        if (progress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.2,
                          ),
                        );
                      },
                      errorBuilder: (_, __, ___) => _EmptyFullPhoto(
                        initials: user.initials,
                      ),
                    ),
                  )
                else
                  _EmptyFullPhoto(initials: user.initials),
                if (_uploading)
                  Container(
                    color: Colors.black.withValues(alpha: 0.55),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 10),
                        Text(
                          'Mengunggah foto ke SISMIK...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (_errorMsg != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                _errorMsg!,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickAndUpload(ImageSource.gallery),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_rounded, size: 17),
                  label: const Text(
                    kIsWeb ? 'Ganti Foto Profil' : 'Pilih Galeri',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (!kIsWeb) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _uploading
                        ? null
                        : () => _pickAndUpload(ImageSource.camera),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.photo_camera_rounded, size: 17),
                    label: const Text(
                      'Kamera',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyFullPhoto extends StatelessWidget {
  const _EmptyFullPhoto({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.38),
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Belum ada foto profil di SISMIK',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
