class LoginResponse {
  int? status;
  String? message;
  String? messageStatus;
  String? messageExtra;
  int? code;
  int? uid;
  String? username;
  String? token;
  dynamic data;

  LoginResponse({
    this.status,
    this.message,
    this.messageStatus,
    this.messageExtra,
    this.code,
    this.uid,
    this.username,
    this.token,
    this.data,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    return LoginResponse(
      status: (json['status'] as num?)?.toInt(),
      message: json['message'] as String?,
      messageStatus: json['messageStatus'] as String?,
      messageExtra: json['messageExtra'] as String?,
      code: (json['code'] as num?)?.toInt(),
      uid: (json['uid'] as num?)?.toInt(),
      username: json['username'] as String?,
      token: json['token'] as String?,
      data: json['data'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'message': message,
      'messageStatus': messageStatus,
      'messageExtra': messageExtra,
      'code': code,
      'uid': uid,
      'username': username,
      'token': token,
      'data': data,
    };
  }
}
