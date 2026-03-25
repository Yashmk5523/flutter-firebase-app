import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final picker = ImagePicker();

  Uint8List? imageBytes;
  List<Color> colors = [];
  bool loading = false;

  Future<void> pickAndUploadImage() async {
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image == null) return;

    setState(() => loading = true);

    imageBytes = await image.readAsBytes();

    // 🎨 Extract colors
    final palette = await PaletteGenerator.fromImageProvider(
      MemoryImage(imageBytes!),
      size: const Size(200, 200),
      maximumColorCount: 8,
    );

    colors = palette.colors.toList();

    // ☁️ Upload image to Firebase Storage
    final storageRef = FirebaseStorage.instance.ref().child(
      "images/${DateTime.now().millisecondsSinceEpoch}.png",
    );

    await storageRef.putData(imageBytes!);

    final imageUrl = await storageRef.getDownloadURL();

    // 🧾 Save to Firestore
    await FirebaseFirestore.instance.collection("uploads").add({
      "imageUrl": imageUrl,
      "colors": colors
          .map((c) => "#${c.value.toRadixString(16).substring(2)}")
          .toList(),
      "time": DateTime.now(),
    });

    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("Color Extractor Pro 🎨"),
        centerTitle: true,
      ),

      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),

            // Upload button
            Padding(
              padding: const EdgeInsets.all(16),
              child: ElevatedButton.icon(
                onPressed: pickAndUploadImage,
                icon: const Icon(Icons.upload),
                label: const Text("Pick & Upload Image"),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
            ),

            if (loading) const CircularProgressIndicator(),

            const SizedBox(height: 20),

            // Image preview
            if (imageBytes != null)
              Card(
                margin: const EdgeInsets.all(16),
                elevation: 6,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(imageBytes!),
                ),
              ),

            const SizedBox(height: 10),

            // Color palette
            if (colors.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: colors.map((color) {
                    return Column(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          "#${color.value.toRadixString(16).substring(2).toUpperCase()}",
                          style: const TextStyle(fontSize: 10),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),

            const SizedBox(height: 20),

            // Firebase history
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                "Uploaded History",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),

            StreamBuilder(
              stream: FirebaseFirestore.instance
                  .collection("uploads")
                  .orderBy("time", descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const CircularProgressIndicator();
                }

                final docs = snapshot.data!.docs;

                return Column(
                  children: docs.map((doc) {
                    return Card(
                      margin: const EdgeInsets.all(10),
                      child: ListTile(
                        leading: Image.network(
                          doc["imageUrl"],
                          width: 50,
                          height: 50,
                          fit: BoxFit.cover,
                        ),
                        title: Text("Colors: ${doc["colors"].join(", ")}"),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
