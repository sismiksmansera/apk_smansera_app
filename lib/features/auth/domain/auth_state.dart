import '../../../core/config/api_config.dart';

enum UserRole {
  siswa('siswa', 'Siswa', 'NISN'),
  guru('guru', 'Guru', 'NIP'),
  guruBk('guru_bk', 'Guru BK', 'NIP');

  const UserRole(this.apiValue, this.label, this.identifierLabel);

  final String apiValue;
  final String label;
  final String identifierLabel;

  bool get isTeacherGroup => this == UserRole.guru || this == UserRole.guruBk;

  static UserRole fromApi(String? value) {
    switch (value) {
      case 'guru':
        return UserRole.guru;
      case 'guru_bk':
        return UserRole.guruBk;
      case 'siswa':
      default:
        return UserRole.siswa;
    }
  }
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.nama,
    required this.role,
    this.nisn,
    this.nis,
    this.nip,
    this.foto,
    this.fotoUrl,
    this.sekolahNama,
    this.sekolahLogoUrl,
    this.agama,
    this.jk,
    this.isMuslim,
    this.isPutri,
    this.isPetugasSholat,
    this.sholatFiturAktif,
  });

  final int id;
  final String nama;
  final UserRole role;
  final String? nisn;
  final String? nis;
  final String? nip;
  final String? foto;
  final String? fotoUrl;
  final String? sekolahNama;
  final String? sekolahLogoUrl;
  final String? agama;
  final String? jk;
  final bool? isMuslim;
  final bool? isPutri;
  final bool? isPetugasSholat;
  final bool? sholatFiturAktif;

  String get identityNumber => nisn ?? nip ?? nis ?? id.toString();

  String get initials {
    final parts = nama.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return role.label.isNotEmpty ? role.label[0].toUpperCase() : 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String? _toCorsMediaUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final clean = rawUrl.trim();
    if (clean.contains('/api/media')) return clean;
    final storageMatch = RegExp(r'/storage/(.+)$').firstMatch(clean);
    if (storageMatch != null) {
      final path = Uri.encodeQueryComponent(storageMatch.group(1)!);
      return '${ApiConfig.sismikOrigin}/api/media?path=$path';
    }
    if (clean.endsWith('/assets/images/logo-sekolah.png')) {
      return '${ApiConfig.sismikOrigin}/api/media?path=assets%2Fimages%2Flogo-sekolah.png';
    }
    return clean;
  }

  String? get resolvedFotoUrl {
    final direct = _toCorsMediaUrl(fotoUrl);
    if (direct != null && direct.isNotEmpty) return direct;
    if (foto == null || foto!.trim().isEmpty) return null;
    final clean = foto!.trim();
    if (clean.startsWith('http')) return _toCorsMediaUrl(clean);
    final folder = switch (role) {
      UserRole.siswa => 'siswa',
      UserRole.guruBk => 'guru_bk',
      UserRole.guru => 'guru',
    };
    return '${ApiConfig.sismikOrigin}/api/media?path=${Uri.encodeQueryComponent('$folder/$clean')}';
  }

  String get resolvedSekolahLogoUrl {
    final direct = _toCorsMediaUrl(sekolahLogoUrl);
    if (direct != null && direct.isNotEmpty) return direct;
    return '${ApiConfig.sismikOrigin}/api/media?path=${Uri.encodeQueryComponent('assets/images/logo-sekolah.png')}';
  }

  UserProfile copyWith({
    String? nama,
    String? foto,
    String? fotoUrl,
    String? sekolahNama,
    String? sekolahLogoUrl,
    String? agama,
    String? jk,
    bool? isMuslim,
    bool? isPutri,
    bool? isPetugasSholat,
    bool? sholatFiturAktif,
  }) {
    return UserProfile(
      id: id,
      nama: nama ?? this.nama,
      role: role,
      nisn: nisn,
      nis: nis,
      nip: nip,
      foto: foto ?? this.foto,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      sekolahNama: sekolahNama ?? this.sekolahNama,
      sekolahLogoUrl: sekolahLogoUrl ?? this.sekolahLogoUrl,
      agama: agama ?? this.agama,
      jk: jk ?? this.jk,
      isMuslim: isMuslim ?? this.isMuslim,
      isPutri: isPutri ?? this.isPutri,
      isPetugasSholat: isPetugasSholat ?? this.isPetugasSholat,
      sholatFiturAktif: sholatFiturAktif ?? this.sholatFiturAktif,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      nama: (json['nama'] as String?) ?? '-',
      role: UserRole.fromApi(json['role'] as String?),
      nisn: json['nisn']?.toString(),
      nis: json['nis']?.toString(),
      nip: json['nip']?.toString(),
      foto: json['foto']?.toString(),
      fotoUrl: json['foto_url']?.toString(),
      sekolahNama: json['sekolah_nama']?.toString(),
      sekolahLogoUrl: json['sekolah_logo_url']?.toString(),
      agama: json['agama']?.toString(),
      jk: json['jk']?.toString(),
      isMuslim: json['is_muslim'] as bool?,
      isPutri: json['is_putri'] as bool?,
      isPetugasSholat: json['is_petugas_sholat'] as bool?,
      sholatFiturAktif: json['sholat_fitur_aktif'] as bool?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'role': role.apiValue,
        'nisn': nisn,
        'nis': nis,
        'nip': nip,
        'foto': foto,
        'foto_url': fotoUrl,
        'sekolah_nama': sekolahNama,
        'sekolah_logo_url': sekolahLogoUrl,
        if (agama != null) 'agama': agama,
        if (jk != null) 'jk': jk,
        if (isMuslim != null) 'is_muslim': isMuslim,
        if (isPutri != null) 'is_putri': isPutri,
        if (isPetugasSholat != null) 'is_petugas_sholat': isPetugasSholat,
        if (sholatFiturAktif != null) 'sholat_fitur_aktif': sholatFiturAktif,
      };
}

class AuthState {
  const AuthState({
    this.initialized = false,
    this.isLoading = false,
    this.user,
    this.periodik,
    this.pustakaMember,
    this.sismikConnected = false,
    this.deltaConnected = false,
    this.pustakaConnected = false,
    this.deltaTimeOffsetMs = 0,
    this.errorMessage,
  });

  final bool initialized;
  final bool isLoading;
  final UserProfile? user;
  final Map<String, dynamic>? periodik;
  final Map<String, dynamic>? pustakaMember;
  final bool sismikConnected;
  final bool deltaConnected;
  final bool pustakaConnected;
  final int deltaTimeOffsetMs;
  final String? errorMessage;

  bool get isAuthenticated => user != null && sismikConnected;

  bool get isPustakaStaff => pustakaMember?['is_staff'] == true;

  AuthState copyWith({
    bool? initialized,
    bool? isLoading,
    UserProfile? user,
    Map<String, dynamic>? periodik,
    Map<String, dynamic>? pustakaMember,
    bool? sismikConnected,
    bool? deltaConnected,
    bool? pustakaConnected,
    int? deltaTimeOffsetMs,
    String? errorMessage,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthState(
      initialized: initialized ?? this.initialized,
      isLoading: isLoading ?? this.isLoading,
      user: clearUser ? null : (user ?? this.user),
      periodik: clearUser ? null : (periodik ?? this.periodik),
      pustakaMember: clearUser ? null : (pustakaMember ?? this.pustakaMember),
      sismikConnected: clearUser ? false : (sismikConnected ?? this.sismikConnected),
      deltaConnected: clearUser ? false : (deltaConnected ?? this.deltaConnected),
      pustakaConnected: clearUser ? false : (pustakaConnected ?? this.pustakaConnected),
      deltaTimeOffsetMs: deltaTimeOffsetMs ?? this.deltaTimeOffsetMs,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
