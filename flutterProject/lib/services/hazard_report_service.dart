import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HazardReportService {
  final picker = ImagePicker();

  // Pick image from camera or gallery
  Future<File?> pickImage() async {
    final pickedFile = await picker.pickImage(source: ImageSource.camera); // or ImageSource.gallery
    if (pickedFile != null) {
      return File(pickedFile.path);
    }
    return null;
  }

  // Upload image to Firebase Storage
  Future<String?> uploadImage(File imageFile) async {
    try {
      String fileName = DateTime.now().millisecondsSinceEpoch.toString();
      Reference ref = FirebaseStorage.instance.ref().child('hazard_photos/$fileName');
      UploadTask uploadTask = ref.putFile(imageFile);
      TaskSnapshot snapshot = await uploadTask;
      String downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      print("Error uploading image: $e");
      return null;
    }
  }

  // Save hazard report to Firestore
  Future<void> saveHazardReport({
    required String hazardType,
    required double latitude,
    required double longitude,
    String? imageUrl,
  }) async {
    await FirebaseFirestore.instance.collection('hazard_reports').add({
      'hazard_type': hazardType,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': FieldValue.serverTimestamp(),
      'image_url': imageUrl ?? '',
    });
  }
}
