class CompanyInfo {
  final int? id;
  final String companyCode;
  final String name;

  CompanyInfo({
    this.id,
    required this.companyCode,
    required this.name,
  });

  factory CompanyInfo.fromJson(Map<String, dynamic> json) {
    return CompanyInfo(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      companyCode: (json['company_code'] ?? json['code'] ?? json['companyCode'] ?? '').toString(),
      name: (json['name'] ?? json['company_name'] ?? json['title'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'company_code': companyCode,
    'name': name,
  };
}

class WorkerUser {
  final int id;
  final String name;
  final String mobile;
  final String email;
  final String role;
  final String status;
  final int? companyId;
  final CompanyInfo? company;

  WorkerUser({
    required this.id,
    required this.name,
    required this.mobile,
    required this.email,
    required this.role,
    required this.status,
    this.companyId,
    this.company,
  });

  factory WorkerUser.fromJson(Map<String, dynamic> json) {
    CompanyInfo? parsedCompany;
    if (json['company'] != null && json['company'] is Map<String, dynamic>) {
      parsedCompany = CompanyInfo.fromJson(json['company'] as Map<String, dynamic>);
    } else if (json['company'] is String && json['company'].toString().isNotEmpty) {
      parsedCompany = CompanyInfo(
        companyCode: json['company'].toString(),
        name: json['company'].toString(),
      );
    } else if (json['company_code'] != null || json['companyCode'] != null || json['company_name'] != null) {
      parsedCompany = CompanyInfo(
        id: json['company_id'] is int ? json['company_id'] : int.tryParse(json['company_id']?.toString() ?? ''),
        companyCode: (json['company_code'] ?? json['companyCode'] ?? '').toString(),
        name: (json['company_name'] ?? json['companyName'] ?? json['company_code'] ?? 'Assigned Company').toString(),
      );
    }

    return WorkerUser(
      id: json['id'] is int ? json['id'] : (int.tryParse(json['id']?.toString() ?? '0') ?? 0),
      name: json['name']?.toString() ?? '',
      mobile: json['mobile']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'worker',
      status: json['status']?.toString() ?? 'active',
      companyId: json['company_id'] is int ? json['company_id'] : int.tryParse(json['company_id']?.toString() ?? ''),
      company: parsedCompany,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'mobile': mobile,
    'email': email,
    'role': role,
    'status': status,
    'company_id': companyId,
    'company': company?.toJson(),
  };
}
