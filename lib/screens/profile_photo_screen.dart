
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfilePhotoScreen extends StatefulWidget {
  final VoidCallback onSaved;

  const ProfilePhotoScreen({
    super.key,
    required this.onSaved,
  });

  @override
  State<ProfilePhotoScreen> createState() =>
      _ProfilePhotoScreenState();
}

class _ProfilePhotoScreenState extends State<ProfilePhotoScreen> {
  final supabase = Supabase.instance.client;
  final picker = ImagePicker();

  Uint8List? selectedImage;
  bool uploading = false;

  Future<void> pickImage() async {
    try {
      final image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1024,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        selectedImage = bytes;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ছবি নির্বাচন করা যায়নি'),
        ),
      );
    }
  }

  Future<void> uploadPhoto() async {
    if (selectedImage == null) return;

    final user = supabase.auth.currentUser;

    if (user == null) {
      showMessage('আপনি লগইন করেননি');
      return;
    }

    setState(() {
      uploading = true;
    });

    try {
      final filePath =
          '${user.id}/${DateTime.now().millisecondsSinceEpoch}.jpg';

      await supabase.storage
          .from('profile-photos')
          .uploadBinary(
            filePath,
            selectedImage!,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );

      final imageUrl = supabase.storage
          .from('profile-photos')
          .getPublicUrl(filePath);

      await supabase
          .from('profiles')
          .update({
            'avatar_url': imageUrl,
          })
          .eq('id', user.id);

      if (!mounted) return;

      widget.onSaved();
    } catch (e) {
      if (!mounted) return;

      showMessage('ছবি Upload করা যায়নি। আবার চেষ্টা করুন।');
    } finally {
      if (mounted) {
        setState(() {
          uploading = false;
        });
      }
    }
  }

  void skipPhoto() {
    widget.onSaved();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF27D66B);
    const background = Color(0xFF090D0B);
    const surface = Color(0xFF151D18);

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.account_circle_outlined,
                  size: 85,
                  color: green,
                ),

                const SizedBox(height: 25),

                const Text(
                  'Profile Photo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'আপনার Profile Photo যোগ করুন। '
                  'এই ছবি আপনার Profile ও Leaderboard-এ '
                  'দেখানো হবে।',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    height: 1.6,
                  ),
                ),

                const SizedBox(height: 35),

                Container(
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(
                    color: surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: green,
                      width: 3,
                    ),
                  ),
                  child: ClipOval(
                    child: selectedImage != null
                        ? Image.memory(
                            selectedImage!,
                            fit: BoxFit.cover,
                          )
                        : const Icon(
                            Icons.person,
                            size: 100,
                            color: Colors.white38,
                          ),
                  ),
                ),

                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: OutlinedButton.icon(
                    onPressed: uploading ? null : pickImage,
                    icon: const Icon(
                      Icons.photo_library,
                    ),
                    label: const Text(
                      'Gallery থেকে ছবি নির্বাচন',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: green,
                      side: const BorderSide(
                        color: green,
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: FilledButton(
                    onPressed: selectedImage == null || uploading
                        ? null
                        : uploadPhoto,
                    style: FilledButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.black,
                      disabledBackgroundColor:
                          green.withOpacity(0.35),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: uploading
                        ? const CircularProgressIndicator(
                            color: Colors.black,
                          )
                        : const Text(
                            'Upload & Continue',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: FilledButton(
                    onPressed: uploading ? null : skipPhoto,
                    style: FilledButton.styleFrom(
                      backgroundColor: surface,
                      foregroundColor: Colors.white,
                      side: const BorderSide(
                        color: Colors.white24,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'SKIP',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 15),

                const Text(
                  'আপনি চাইলে পরে Profile থেকে ছবি যোগ করতে পারবেন।',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
