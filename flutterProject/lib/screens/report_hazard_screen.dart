import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

class ReportHazardScreen extends StatefulWidget {
  const ReportHazardScreen({super.key});

  @override
  _ReportHazardScreenState createState() => _ReportHazardScreenState();
}

class _ReportHazardScreenState extends State<ReportHazardScreen> {
  final ImagePicker _picker = ImagePicker();
  File? _selectedImage; // Mobile
  Uint8List? _selectedImageBytes; // Web
  String _hazardType = 'Flood';
  bool _isUploading = false;

  final TextEditingController _descriptionController = TextEditingController();

  // Replace with your Cloudinary credentials
  final String cloudName = 'ddu19xkrw';
  final String uploadPreset = 'preset';

  /// 📸 Pick Image
  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.camera);
    if (pickedFile != null) {
      if (kIsWeb) {
        _selectedImageBytes = await pickedFile.readAsBytes();
      } else {
        _selectedImage = File(pickedFile.path);
      }
      setState(() {});
    }
  }

  /// ☁ Upload to Cloudinary
  Future<String?> _uploadToCloudinary() async {
    String uploadUrl =
        'https://api.cloudinary.com/v1_1/$cloudName/image/upload';

    try {
      var request = http.MultipartRequest('POST', Uri.parse(uploadUrl));
      request.fields['upload_preset'] = uploadPreset;

      if (kIsWeb && _selectedImageBytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            _selectedImageBytes!,
            filename: 'hazard.jpg',
          ),
        );
      } else if (_selectedImage != null) {
        request.files.add(
          await http.MultipartFile.fromPath('file', _selectedImage!.path),
        );
      }

      var response = await request.send();
      var resData = await response.stream.bytesToString();
      var jsonData = json.decode(resData);

      if (response.statusCode == 200) {
        return jsonData['secure_url'];
      } else {
        print('Cloudinary upload failed: $jsonData');
        return null;
      }
    } catch (e) {
      print('Error uploading to Cloudinary: $e');
      return null;
    }
  }

  /// 📍 Get Current GPS Location
  Future<Position> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception("Location services are disabled.");
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception("Location permission denied.");
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception("Location permissions permanently denied.");
    }

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  /// 🚨 Submit Report
  Future<void> _submitReport() async {
    if (_selectedImage == null && _selectedImageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick an image before submitting')),
      );
      return;
    }

    setState(() {
      _isUploading = true;
    });

    try {
      String? imageUrl = await _uploadToCloudinary();
      if (imageUrl == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Image upload failed')));
        return;
      }

      Position position = await _getCurrentLocation();

      // ✅ Hazard data
      final hazardReport = {
        "hazardType": _hazardType,
        "imageUrl": imageUrl,
        "latitude": position.latitude,
        "longitude": position.longitude,
        "description": _descriptionController.text.isNotEmpty
            ? _descriptionController.text
            : null,
        "timestamp": FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance.collection("hazards").add(hazardReport);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hazard reported successfully!')),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() {
        _isUploading = false;
      });
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report Hazard')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            DropdownButton<String>(
              value: _hazardType,
              items: ['Flood', 'Pothole', 'Accident', 'Reckless Driving']
                  .map(
                    (type) => DropdownMenuItem(value: type, child: Text(type)),
                  )
                  .toList(),
              onChanged: (val) => setState(() {
                _hazardType = val!;
              }),
            ),
            const SizedBox(height: 20),

            // Image Preview
            if (kIsWeb && _selectedImageBytes != null)
              Image.memory(_selectedImageBytes!, height: 200)
            else if (!kIsWeb && _selectedImage != null)
              Image.file(_selectedImage!, height: 200)
            else
              const Placeholder(fallbackHeight: 200),
            const SizedBox(height: 20),

            // Optional Description
            TextField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
                hintText: 'Add a short description about the hazard',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.camera_alt),
              label: const Text('Pick Image'),
            ),
            const SizedBox(height: 20),

            _isUploading
                ? const CircularProgressIndicator()
                : ElevatedButton.icon(
                    onPressed: _submitReport,
                    icon: const Icon(Icons.send),
                    label: const Text('Submit Hazard'),
                  ),
          ],
        ),
      ),
    );
  }
}
