import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/location_service.dart';
import 'scan_result_page.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  File? _imageFile;
  bool _loading = false;

  final picker = ImagePicker();
  final supabase = Supabase.instance.client;

  Future<void> _pickImage(ImageSource source) async {
    final picked = await picker.pickImage(source: source, imageQuality: 85);
    if (picked != null) {
      setState(() => _imageFile = File(picked.path));
    }
  }

  Future<void> _scanImage() async {
    if (_imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ Please select an image first")),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⏳ Analyzing image...")),
      );

      // 1️⃣ Send to API
      final request = http.MultipartRequest(
        "POST",
        Uri.parse("https://sap000-cattle-buffaloes.hf.space/predict"),
      );
      request.files.add(
          await http.MultipartFile.fromPath("file", _imageFile!.path));
      final res = await request.send();

      if (res.statusCode != 200) throw Exception("Prediction failed");
      final responseData = await res.stream.bytesToString();
      final jsonData = json.decode(responseData);

      final predictions = (jsonData as Map).entries.map((e) {
        return {"label": e.key, "confidence": e.value};
      }).toList();

      // 2️⃣ Upload to Supabase storage
      final fileName = "images/${DateTime.now().millisecondsSinceEpoch}.jpg";
      await supabase.storage.from("cnb").upload(fileName, _imageFile!);
      final publicUrl = supabase.storage.from("cnb").getPublicUrl(fileName);

      // 3️⃣ Get location (GPS → fallback to IP → fallback default)
      final location = await LocationService.getBestLocation();

      // 4️⃣ Save to DB
      final insertRes = await supabase.from("cattle_scans").insert({
        "image_url": publicUrl,
        "ai_prediction": predictions, // store as JSON array
        "location": location,
        "scanned_by_user_id": supabase.auth.currentUser?.id,
      }).select("id").single();

      final scanId = insertRes["id"].toString();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("✅ Scan uploaded successfully!"),
            backgroundColor: Colors.green),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ScanResultPage(
            scanId: scanId,
            imageUrl: publicUrl,
            predictions: predictions,
          ),
        ),
      );
    } catch (e) {
      final msg = (e is PostgrestException)
          ? e.message
          : (e is StorageException)
              ? e.message
              : e.toString();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("⚠️ Error: $msg"),
          backgroundColor: Colors.orange.shade700,
        ),
      );
    }

    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final extraBottomPad = MediaQuery.of(context).padding.bottom + 100.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text("📷 AI Cattle Scanner"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Image preview card
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: SizedBox(
              height: 280,
              child: _imageFile == null
                  ? Center(
                      child: Text(
                        "No image selected.\nCapture or pick from gallery",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 16,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        _imageFile!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 20),

          // Buttons
          if (_loading)
            Column(
              children: const [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text("Analyzing image, please wait..."),
              ],
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text("Camera"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text("Gallery"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _scanImage,
                icon: const Icon(Icons.auto_graph),
                label: const Text("Analyze Cattle"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],

          SizedBox(height: extraBottomPad),
        ],
      ),
    );
  }
}
