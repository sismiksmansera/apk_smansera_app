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
  });

  final int id;
  final String nama;
  final UserRole role;
  final String? nisn;
  final String? nis;
  final String? nip;
  final String? foto;

  String get identityNumber => nisn ?? nip ?? nis ?? id.toString();

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      nama: (json['nama'] as String?) ?? '-',
      role: UserRole.fromApi(json['role'] as String?),
      nisn: json['nisn']?.toString(),
      nis: json['nis']?.toString(),
      nip: json['nip']?.toString(),
      foto: json['foto']?.toString(),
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
