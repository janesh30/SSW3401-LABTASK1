import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: GeoTagCameraScreen(),
  ));
}

class GeoTagCameraScreen extends StatefulWidget {
  const GeoTagCameraScreen({super.key});

  @override
  State<GeoTagCameraScreen> createState() => _GeoTagCameraScreenState();
}

class _GeoTagCameraScreenState extends State<GeoTagCameraScreen> {
  String? _imagePath;
  String _locationText = "No GPS coordinates recorded yet.";
  String _statusMessage = "Ready to capture.";
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCachedData(); // Automatically loads saved data on app restart
  }

  // 1. LOCAL CACHING: Load saved image path & GPS from SharedPreferences
  Future<void> _loadCachedData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _imagePath = prefs.getString('cached_image_path');
      _locationText =
          prefs.getString('cached_location') ?? "No GPS coordinates recorded yet.";
    });
  }

  // 2. SENSORS & PERMISSIONS: Request permissions, capture photo, get GPS
  Future<void> _captureAndGeoTag() async {
    setState(() {
      _isLoading = true;
      _statusMessage = "Checking permissions & capturing...";
    });

    try {
      // Check & request Location Permission gracefully
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _statusMessage =
                "Location permission denied. Cannot tag GPS coordinates.";
            _isLoading = false;
          });
          return; // Exits cleanly without crashing
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _statusMessage =
              "Location permission permanently denied. Enable it in Android Settings.";
          _isLoading = false;
        });
        return; // Exits cleanly without crashing
      }

      // Check if GPS service is enabled on the phone
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _statusMessage = "GPS/Location services are turned off on device.";
          _isLoading = false;
        });
        return;
      }

      // Capture image using Camera (image_picker handles Camera runtime permission)
      final ImagePicker picker = ImagePicker();
      final XFile? photo = await picker.pickImage(source: ImageSource.camera);

      if (photo == null) {
        setState(() {
          _statusMessage = "Camera cancelled by user.";
          _isLoading = false;
        });
        return;
      }

      // Fetch current GPS coordinates asynchronously (prevents UI freeze)
      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      String formattedCoords =
          "Lat: ${position.latitude.toStringAsFixed(5)}, Lng: ${position.longitude.toStringAsFixed(5)}";

      // Save to SharedPreferences locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_image_path', photo.path);
      await prefs.setString('cached_location', formattedCoords);

      setState(() {
        _imagePath = photo.path;
        _locationText = formattedCoords;
        _statusMessage = "Photo & GPS cached locally!";
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _statusMessage = "Handled error: ${e.toString()}";
        _isLoading = false;
      });
    }
  }

  // Optional helper button to clear cache during testing
  Future<void> _clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cached_image_path');
    await prefs.remove('cached_location');
    setState(() {
      _imagePath = null;
      _locationText = "No GPS coordinates recorded yet.";
      _statusMessage = "Local cache cleared.";
    });
  }

  // 3. UI: Uses Column, Row, Container, Image, Button with zero overflow
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("SSW3401 Geo-Tag Camera"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image Preview Container
            Container(
              height: 300,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.indigo.shade200, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: (_imagePath != null && File(_imagePath!).existsSync())
                    ? Image.file(
                        File(_imagePath!),
                        fit: BoxFit.cover,
                        width: double.infinity,
                      )
                    : const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt_outlined,
                              size: 64, color: Colors.grey),
                          SizedBox(height: 8),
                          Text("No photo captured yet",
                              style: TextStyle(color: Colors.grey)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),

            // GPS Coordinates Card Container
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.indigo, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Cached GPS Coordinates:",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _locationText,
                          style: const TextStyle(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Action Buttons in a Row
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _captureAndGeoTag,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.camera),
                    label: Text(_isLoading ? "Processing..." : "Capture & Tag"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _clearCache,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text("Clear"),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Status Feedback Container
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Text(
                "Status: $_statusMessage",
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
