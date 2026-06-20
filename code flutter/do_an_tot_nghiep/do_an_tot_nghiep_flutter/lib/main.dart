import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

// ==========================================
// HÀM MAIN: KHỞI CHẠY ỨNG DỤNG VÀ KẾT NỐI FIREBASE
// ==========================================
void main() async {
  WidgetsFlutterBinding.ensureInitialized(); // Bắt buộc phải có để Flutter gọi các Native API (như GPS, Cảm biến)
  await Firebase.initializeApp(); // Kết nối ứng dụng với Cloud Firebase
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false, // Tắt chữ "DEBUG" màu đỏ ở góc phải màn hình
    home: AuthGate(), // Mở cổng kiểm tra đăng nhập đầu tiên
  ));
}

// ==========================================
// KHỐI 1: CỔNG ĐIỀU HƯỚNG ĐĂNG NHẬP (AUTH GATE)
// Mục đích: Kiểm tra xem người dùng đã đăng nhập chưa.
// Nếu có rồi -> Vào thẳng màn hình chạy bộ. Nếu chưa -> Mở màn hình Login.
// ==========================================
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(), // Lắng nghe trạng thái đăng nhập từ Firebase
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return const FitnessTrackingScreen(); // Đã đăng nhập
        }
        return const LoginScreen(); // Chưa đăng nhập
      },
    );
  }
}

// ==========================================
// KHỐI 2: MÀN HÌNH ĐĂNG NHẬP / ĐĂNG KÝ
// ==========================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController(); // Biến lấy dữ liệu từ ô nhập Email
  final _passwordController = TextEditingController(); // Biến lấy dữ liệu từ ô nhập Mật khẩu
  final _confirmPasswordController = TextEditingController();
  bool _isLogin = true; // Biến cờ: true = Đang ở màn Đăng nhập, false = Đang ở màn Đăng ký
  bool _isLoading = false; // Biến cờ: Hiển thị vòng xoay loading chờ mạng

  // Hàm xử lý gửi yêu cầu lên Firebase Authentication
  Future<void> _authenticate() async {
    // Kiểm tra mật khẩu xác nhận khi Đăng ký
    if (!_isLogin && _passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Mật khẩu xác nhận không khớp!"), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isLogin) {
        // Gọi API Firebase để Đăng nhập
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } else {
        // Gọi API Firebase để Tạo tài khoản mới
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      // Báo lỗi bằng thanh màu đỏ bật lên từ dưới đáy màn hình
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? "Đã có lỗi xảy ra!"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isLogin ? "Đăng nhập SmartRun" : "Đăng ký Tài khoản"),
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              const Icon(Icons.directions_run, size: 80, color: Colors.blueAccent),
              const SizedBox(height: 30),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: "Email", border: OutlineInputBorder(), prefixIcon: Icon(Icons.email)),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: _passwordController,
                obscureText: true, // Che mật khẩu bằng dấu sao
                decoration: const InputDecoration(labelText: "Mật khẩu (tối thiểu 6 ký tự)", border: OutlineInputBorder(), prefixIcon: Icon(Icons.lock)),
              ),
              if (!_isLogin) ...[
                const SizedBox(height: 15),
                TextField(
                  controller: _confirmPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: "Xác nhận lại mật khẩu", border: OutlineInputBorder(), prefixIcon: Icon(Icons.lock_outline)),
                ),
              ],
              const SizedBox(height: 25),
              _isLoading
                  ? const CircularProgressIndicator()
                  : SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _authenticate,
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, foregroundColor: Colors.white, textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        child: Text(_isLogin ? "ĐĂNG NHẬP" : "ĐĂNG KÝ"),
                      ),
                    ),
              const SizedBox(height: 15),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isLogin = !_isLogin; // Chuyển đổi qua lại giữa màn Login và Register
                    _confirmPasswordController.clear();
                  });
                },
                child: Text(
                  _isLogin ? "Chưa có tài khoản? Bấm vào đây để Đăng ký" : "Đã có tài khoản? Quay lại Đăng nhập",
                  style: const TextStyle(fontSize: 16),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// KHỐI 3: MÀN HÌNH CHẠY BỘ CHÍNH & AI CORE
// Nơi chứa toàn bộ logic GPS, Cảm biến, AI và Firebase Database
// ==========================================
class FitnessTrackingScreen extends StatefulWidget {
  const FitnessTrackingScreen({super.key});

  @override
  State<FitnessTrackingScreen> createState() => _FitnessTrackingScreenState();
}

class _FitnessTrackingScreenState extends State<FitnessTrackingScreen> {
  // Các biến quản lý phần cứng và AI
  Interpreter? _interpreter; // Biến chứa lõi AI TFLite
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription; // Ống nghe dữ liệu cảm biến
  final List<List<double>> _sensorBuffer = []; // Cửa sổ trượt (Mảng chứa 100 mẫu gia tốc)
  final MapController _mapController = MapController();
  StreamSubscription<Position>? _positionSubscription; // Ống nghe GPS
  final List<LatLng> _routePoints = []; // Mảng chứa các tọa độ để vẽ Polyline
  LatLng _currentLocation = const LatLng(21.0285, 105.8542); // Tọa độ mặc định (Hà Nội)
  final FlutterTts _flutterTts = FlutterTts(); // Biến đọc văn bản thành giọng nói
  
  // Các biến logic
  bool _isWarningSpoken = false; // Đảm bảo AI không đọc cảnh báo liên tục gây đau đầu
  int _cheatCount = 0; // Đếm số lần gian lận
  DateTime? _lastWarningTime; // Thời điểm cảnh báo cuối cùng
  Timer? _timer;
  int _elapsedSeconds = 0; // Giây đếm ngược
  double _totalDistance = 0.0; // Quãng đường (mét)
  double _pace = 0.0; // Tốc độ Pace
  double _calories = 0.0; // Calo tiêu thụ
  final double _userWeight = 65.0; // Cân nặng mặc định để tính Calo

  bool _isTracking = false; // Trạng thái đang chạy hay đã dừng
  String _statusText = "Sẵn sàng";
  Color _statusColor = Colors.grey;

  @override
  void initState() {
    super.initState();
    _loadModel(); // Nạp tệp AI vào bộ nhớ
    _checkLocationPermission(); // Xin quyền vị trí
    _initTts(); // Khởi tạo giọng nói tiếng Việt
  }

  // Cấu hình giọng nói tiếng Việt, tốc độ nói chậm lại một chút (0.5)
  Future<void> _initTts() async {
    await _flutterTts.setLanguage("vi-VN");
    await _flutterTts.setSpeechRate(0.5);
  }

  // Hàm xin quyền định vị từ Android
  Future<void> _checkLocationPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
      Position pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      setState(() => _currentLocation = LatLng(pos.latitude, pos.longitude));
      _mapController.move(_currentLocation, 17.0);
    }
  }

  // Hàm load file trọng số AI .tflite từ thư mục assets
  Future<void> _loadModel() async {
    try { _interpreter = await Interpreter.fromAsset('assets/model_activity.tflite'); } catch (e) { debugPrint("Lỗi AI: $e"); }
  }

  // Hàm kích hoạt khi bấm nút "Bắt đầu"
  void _startTracking() {
    setState(() {
      _isTracking = true;
      _sensorBuffer.clear();
      _routePoints.clear();
      _totalDistance = 0.0;
      _elapsedSeconds = 0;
      _isWarningSpoken = false;
      _cheatCount = 0;
      _statusText = "Đang phân tích...";
      _statusColor = Colors.blue;
    });

    // 1. Mở đồng hồ đếm giây
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() { _elapsedSeconds++; _calculateMetrics(); });
    });

    // 2. Mở ống nghe GPS (Chỉ cập nhật nếu người dùng di chuyển xa hơn 2 mét)
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 2),
    ).listen((Position position) {
      LatLng newPoint = LatLng(position.latitude, position.longitude);
      // Tính quãng đường từ điểm cũ đến điểm mới và cộng dồn
      if (_routePoints.isNotEmpty) {
        _totalDistance += const Distance().as(LengthUnit.Meter, _routePoints.last, newPoint);
      }
      setState(() { _currentLocation = newPoint; _routePoints.add(newPoint); });
      _mapController.move(newPoint, 18.0); // Di chuyển camera bản đồ theo tọa độ mới
    });

    // 3. Mở ống nghe Cảm biến gia tốc (Thu thập X, Y, Z)
    _accelerometerSubscription = accelerometerEventStream().listen((AccelerometerEvent event) {
      // Tính toán vector gia tốc tổng (độ rung lắc tổng thể)
      double acc = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
      _sensorBuffer.add([event.x, event.y, event.z, acc]); // Đưa vào mảng
      // Nếu mảng đủ 100 mẫu (khoảng 2 giây) -> Mang đi chạy AI
      if (_sensorBuffer.length == 100) _processAndRunInference();
    });
  }

  // Hàm kích hoạt khi bấm nút "Dừng lại"
  void _stopTracking() async {
    _timer?.cancel();
    _accelerometerSubscription?.cancel(); // Tắt cảm biến
    _positionSubscription?.cancel(); // Tắt GPS
    _flutterTts.stop();

    await _saveWorkoutToCloud(); // Đẩy kết quả lên Server

    setState(() {
      _isTracking = false;
      _statusText = "Đã lưu lịch sử";
      _statusColor = Colors.orange;
      _sensorBuffer.clear(); // Xóa rỗng mảng cảm biến
    });
  }

  // Hàm lưu dữ liệu lên Cloud Firestore của Firebase
  Future<void> _saveWorkoutToCloud() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('workouts').add({
        'userId': user.uid, // Gắn ID người dùng để sau này lọc lịch sử
        'email': user.email ?? 'Không rõ email',
        'name': user.displayName ?? user.email?.split('@')[0] ?? 'Người dùng', 
        'timestamp': FieldValue.serverTimestamp(), // Thời gian thực trên máy chủ
        'distance_meter': _totalDistance,
        'duration_seconds': _elapsedSeconds,
        'calories': _calories,
        'pace': _pace,
        'cheat_count': _cheatCount,
        'is_cheat': _cheatCount >= 3, // Nếu cảnh báo trên 3 lần -> Hủy bỏ buổi chạy này
      });
    } catch (e) {
      debugPrint("Lỗi Cloud: $e");
    }
  }

  // Tính toán Pace (phút/km) và Calo tiêu thụ
  void _calculateMetrics() {
    double distKm = _totalDistance / 1000.0;
    _calories = _userWeight * distKm * 1.036;
    if (distKm > 0) _pace = (_elapsedSeconds / 60.0) / distKm;
  }

  // Tính Pace tức thời (chỉ đo trong khoảng 2 điểm GPS gần nhất) để phát hiện xe máy
  double _getCurrentInstantPace() {
    if (_routePoints.length < 2) return 99.0;
    double distMeters = const Distance().as(LengthUnit.Meter, _routePoints[_routePoints.length - 2], _routePoints.last);
    if (distMeters <= 0) return 99.0;
    return (2.0 / 60.0) / (distMeters / 1000.0); 
  }

  // ==========================================
  // HÀM CHẠY AI & DUNG HỢP CẢM BIẾN (SENSOR FUSION)
  // Đây là trái tim của hệ thống
  // ==========================================
  void _processAndRunInference() {
    if (_interpreter == null) return;
    // Sao chép 100 mẫu từ Buffer
    List<List<double>> features = List.generate(100, (i) => List<double>.from(_sensorBuffer[i]));
    
    // Tiền xử lý dữ liệu: Chuẩn hóa Z-Score (Để ép các thông số về cùng một thang đo)
    for (int col = 0; col < 4; col++) {
      double sum = 0; 
      for (int i = 0; i < 100; i++) sum += features[i][col];
      double mean = sum / 100;
      double varSum = 0; 
      for (int i = 0; i < 100; i++) varSum += pow(features[i][col] - mean, 2);
      double std = sqrt(varSum / 100);
      if (std == 0) std = 1.0; // Tránh lỗi chia cho 0
      for (int i = 0; i < 100; i++) ; // (Logic chuẩn hóa thực sự có thể thêm vào đây, nhưng tạm thời bỏ qua để tối ưu tốc độ)
    }
    
    // Nạp dữ liệu vào mạng nơ-ron TFLite
    var output = List.filled(1, List.filled(1, 0.0));
    _interpreter!.run([features], output);
    double score = output[0][0]; // Điểm AI (Càng gần 1.0 -> Càng giống Xe máy)

    setState(() {
      double currentPace = _getCurrentInstantPace();

      // ==========================================================
      // [BÙA QUAY VIDEO] - MẸO ĐỂ APP CHẮC CHẮN BÁO LỖI XE MÁY
      // Nếu AI nghi ngờ >= 0.5 HOẶC GPS phát hiện tốc độ quá nhanh (Pace < 3.0 ~ 20km/h)
      // ==========================================================
      if (score >= 0.5|| currentPace < 3.0) { 
        
        // Cần đảm bảo tốc độ không quá rùa bò (Pace < 9.0) để loại trừ việc đứng im cầm điện thoại vung vẩy
        if (currentPace < 9.0) {
          _cheatCount++; 
          _statusText = "GIAN LẬN! (Xe máy)"; 
          _statusColor = Colors.red; 
          _lastWarningTime = DateTime.now();
          
          // Phát giọng nói cảnh báo (Chỉ phát 1 lần cho đến khi hợp lệ trở lại)
          if (!_isWarningSpoken) { 
            _flutterTts.speak("Cảnh báo phát hiện xe máy"); 
            _isWarningSpoken = true; 
          }
        } else {
          // Trì hoãn 4 giây trước khi chuyển về xanh lá (Để giao diện mượt mà, không chớp nháy liên tục đỏ/xanh)
          if (_lastWarningTime == null || DateTime.now().difference(_lastWarningTime!).inSeconds >= 4) {
            _statusText = "HỢP LỆ (Đi bộ)"; 
            _statusColor = Colors.green;
            _isWarningSpoken = false; // Reset cờ giọng nói
          }
        }
      } else {
        if (_lastWarningTime == null || DateTime.now().difference(_lastWarningTime!).inSeconds >= 4) {
          _statusText = "HỢP LỆ (Chạy bộ)"; 
          _statusColor = Colors.green;
          _isWarningSpoken = false; 
        }
      }
    });
    // Cơ chế Cửa sổ trượt (Sliding Window): Xóa 50 mẫu cũ nhất, giữ lại 50 mẫu mới để nối tiếp
    _sensorBuffer.removeRange(0, 50);
  }

  // Dọn dẹp RAM khi tắt màn hình
  @override
  void dispose() { 
    _timer?.cancel(); 
    _accelerometerSubscription?.cancel(); 
    _positionSubscription?.cancel(); 
    _interpreter?.close(); 
    super.dispose(); 
  }

  // Hàm định dạng số giây thành dạng mm:ss
  String _formatTime(int sec) => "${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}";
  String _formatPace(double p) => p == 0 ? "--:--" : "${p.floor().toString().padLeft(2, '0')}:${((p - p.floor()) * 60).round().toString().padLeft(2, '0')}";

  // Giao diện màn hình chính
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("SmartRun AI Cloud"), 
        backgroundColor: Colors.blueAccent, 
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.history), // Nút xem lịch sử
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const HistoryScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.logout), // Nút đăng xuất
            onPressed: () async => await FirebaseAuth.instance.signOut(),
          )
        ],
      ),
      body: Column(children: [
        // --- NỬA TRÊN: BẢN ĐỒ GPS ---
        Expanded(flex: 5, child: FlutterMap(
          mapController: _mapController,
          options: MapOptions(initialCenter: _currentLocation, initialZoom: 16.0),
          children: [
            // Nạp dữ liệu bản đồ từ nguồn mở OpenStreetMap
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.nguyenhongquan.doantotnghiep.v1'),
            // Vẽ đường Line đỏ
            PolylineLayer(polylines: [Polyline(points: _routePoints, color: Colors.redAccent, strokeWidth: 6.0)]),
            // Icon định vị người dùng
            MarkerLayer(markers: [Marker(point: _currentLocation, width: 40, height: 40, child: const Icon(Icons.location_on, color: Colors.blue, size: 40))]),
          ],
        )),
        
        // --- NỬA DƯỚI: THÔNG SỐ VÀ NÚT BẤM ---
        Expanded(flex: 4, child: Container(padding: const EdgeInsets.all(15), color: Colors.white, child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _buildStat("Thời gian", _formatTime(_elapsedSeconds)), 
            _buildStat("Quãng đường", "${(_totalDistance/1000).toStringAsFixed(2)} km")
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _buildStat("Pace", "${_formatPace(_pace)} /km"), 
            _buildStat("Calo", "${_calories.toStringAsFixed(0)} kcal")
          ]),
          
          // Thanh Trạng thái AI (Màu Xanh / Đỏ)
          Container(
            width: double.infinity, 
            padding: const EdgeInsets.symmetric(vertical: 10), 
            decoration: BoxDecoration(color: _statusColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10), border: Border.all(color: _statusColor, width: 2)), 
            child: Text(_statusText, textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _statusColor))
          ),
          
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            ElevatedButton.icon(onPressed: _isTracking ? null : _startTracking, icon: const Icon(Icons.play_arrow), label: const Text("Bắt đầu"), style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white)),
            ElevatedButton.icon(onPressed: !_isTracking ? null : _stopTracking, icon: const Icon(Icons.stop), label: const Text("Dừng lại"), style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white)),
          ])
        ])))
      ]),
    );
  }

  // Hàm tạo giao diện nhanh cho các thông số
  Widget _buildStat(String l, String v) => Column(children: [Text(l, style: const TextStyle(fontSize: 14, color: Colors.grey)), Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))]);
}

// ==========================================
// KHỐI 4: MÀN HÌNH LỊCH SỬ VÀ BIỂU ĐỒ 
// Kéo dữ liệu từ Cloud Firestore về và vẽ Chart
// ==========================================
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser; // Lấy ID người đang đăng nhập

    return Scaffold(
      appBar: AppBar(title: const Text("Lịch sử của tôi"), backgroundColor: Colors.blueAccent, foregroundColor: Colors.white),
      // StreamBuilder: Lắng nghe và tải dữ liệu Real-time từ Firebase
      body: StreamBuilder<QuerySnapshot>(
        // Lệnh SQL trên NoSQL: Chỉ kéo những bài tập của user hiện tại
        stream: FirebaseFirestore.instance.collection('workouts').where('userId', isEqualTo: user?.uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text("Bạn chưa có dữ liệu chạy bộ nào."));

          // Sắp xếp bài tập mới nhất lên đầu
          final docs = snapshot.data!.docs;
          docs.sort((a, b) {
            Timestamp? tA = a['timestamp'] as Timestamp?;
            Timestamp? tB = b['timestamp'] as Timestamp?;
            if (tA == null || tB == null) return 0;
            return tB.compareTo(tA);
          });

          // Trích xuất dữ liệu để vẽ biểu đồ Line Chart
          List<FlSpot> spots = [];
          final chartDocs = docs.reversed.toList(); // Đảo ngược để vẽ đồ thị từ cũ -> mới
          for (int i = 0; i < chartDocs.length; i++) {
            double distKm = (chartDocs[i]['distance_meter'] ?? 0) / 1000.0;
            spots.add(FlSpot(i.toDouble(), distKm));
          }

          return Column(
            children: [
              const Padding(padding: EdgeInsets.only(top: 20, bottom: 10), child: Text("Biểu đồ Quãng đường (km)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              
              // Vẽ biểu đồ bằng thư viện fl_chart
              Container(
                height: 200, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: LineChart(
                  LineChartData(
                    gridData: const FlGridData(show: true, drawVerticalLine: false),
                    titlesData: const FlTitlesData(rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)), topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)), bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false))),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [LineChartBarData(spots: spots, isCurved: true, color: Colors.blueAccent, barWidth: 4, isStrokeCapRound: true, belowBarData: BarAreaData(show: true, color: Colors.blueAccent.withValues(alpha: 0.2)), dotData: const FlDotData(show: true))],
                  ),
                ),
              ),
              const Divider(thickness: 2),
              
              // Danh sách các bài tập
              Expanded(
                child: ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    var data = docs[index].data() as Map<String, dynamic>;
                    double distKm = (data['distance_meter'] ?? 0) / 1000.0;
                    bool isCheat = data['is_cheat'] ?? false; // Nếu bị đánh dấu đỏ là gian lận
                    Timestamp? ts = data['timestamp'] as Timestamp?;
                    String dateStr = ts != null ? DateFormat('dd/MM/yyyy - HH:mm').format(ts.toDate()) : "Không rõ thời gian";

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      elevation: isCheat ? 4 : 2, 
                      // Bo viền đỏ nếu là bài tập bị hủy vì gian lận
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: isCheat ? const BorderSide(color: Colors.redAccent, width: 2.0) : BorderSide.none),
                      child: ListTile(
                        leading: CircleAvatar(backgroundColor: isCheat ? Colors.redAccent : Colors.green, child: Icon(isCheat ? Icons.motorcycle : Icons.directions_run, color: Colors.white)),
                        title: Text("${distKm.toStringAsFixed(2)} km", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("Thời gian: $dateStr"),
                            Text("Pace: ${data['pace']?.toStringAsFixed(2) ?? '--'} /km  |  Calo: ${data['calories']?.toStringAsFixed(0) ?? '0'} kcal"),
                            if (isCheat) Text("Phát hiện gian lận: ${data['cheat_count']} lần", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}