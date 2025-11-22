
// lib/models/people_split.dart

class PeopleSplit {
  final int officeStaff;
  final int publicSangha;
  final int publicDharmshala;

  PeopleSplit({
    this.officeStaff = 0,
    this.publicSangha = 0,
    this.publicDharmshala = 0,
  });

  int get total => officeStaff + publicSangha + publicDharmshala;

  factory PeopleSplit.fromMap(Map<String, dynamic>? data) {
    if (data == null) {
      return PeopleSplit();
    }
    return PeopleSplit(
      officeStaff: data['officeStaff'] ?? 0,
      publicSangha: data['publicSangha'] ?? 0,
      publicDharmshala: data['publicDharmshala'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'officeStaff': officeStaff,
      'publicSangha': publicSangha,
      'publicDharmshala': publicDharmshala,
    };
  }

  PeopleSplit copyWith({
    int? officeStaff,
    int? publicSangha,
    int? publicDharmshala,
  }) {
    return PeopleSplit(
      officeStaff: officeStaff ?? this.officeStaff,
      publicSangha: publicSangha ?? this.publicSangha,
      publicDharmshala: publicDharmshala ?? this.publicDharmshala,
    );
  }

  PeopleSplit operator +(PeopleSplit other) {
    return PeopleSplit(
      officeStaff: officeStaff + other.officeStaff,
      publicSangha: publicSangha + other.publicSangha,
      publicDharmshala: publicDharmshala + other.publicDharmshala,
    );
  }
}