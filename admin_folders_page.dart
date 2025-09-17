import 'package:ema_app/admin_folder_detail_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';

class FoldersPage extends StatefulWidget {
  const FoldersPage({super.key});

  @override
  _FoldersPageState createState() => _FoldersPageState();
}

class _FoldersPageState extends State<FoldersPage> {
  List<Map<String, dynamic>> folders = [];
  final TextEditingController folderController = TextEditingController();
  XFile? selectedImage;

  @override
  void initState() {
    super.initState();
    _fetchFolders();
  }

  Future<void> _fetchFolders() async {
    final response = await http.get(Uri.parse("https://theemaeducation.com/folders.php"));
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);
      if (responseData['status'] == 'success') {
        List<dynamic> jsonData = responseData['data'];
        setState(() {
          folders = jsonData.map<Map<String, dynamic>>((folder) {
            return {
              "id": int.tryParse(folder["id"].toString()) ?? 0,
              "name": folder["name"],
              "icon_url": folder["icon_url"], // Use full URL directly
            };
          }).toList();
        });
      }
    }
  }

  Future<void> _addFolder(String folderName, XFile? image) async {
    var request = http.MultipartRequest('POST', Uri.parse("https://theemaeducation.com/folders.php"));
    request.fields['action'] = 'add';
    request.fields['name'] = folderName;

    if (image != null) {
      if (kIsWeb) {
        final bytes = await image.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes('icon', bytes, filename: image.name));
      } else {
        request.files.add(await http.MultipartFile.fromPath('icon', image.path));
      }
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    if (streamedResponse.statusCode == 200) {
      final responseData = json.decode(response.body);
      if (responseData['status'] == 'success') {
        _fetchFolders();
      }
    }
  }

  Future<void> _editFolder(int id, String newName, XFile? image) async {
    var request = http.MultipartRequest('POST', Uri.parse("https://theemaeducation.com/folders.php"));
    request.fields['action'] = 'edit';
    request.fields['id'] = id.toString();
    request.fields['name'] = newName;

    if (image != null) {
      if (kIsWeb) {
        final bytes = await image.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes('icon', bytes, filename: image.name));
      } else {
        request.files.add(await http.MultipartFile.fromPath('icon', image.path));
      }
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    if (streamedResponse.statusCode == 200) {
      final responseData = json.decode(response.body);
      if (responseData['status'] == 'success') {
        _fetchFolders();
      }
    }
  }

  Future<void> _deleteFolder(int id) async {
    final response = await http.post(
      Uri.parse("https://theemaeducation.com/folders.php"),
      body: {'action': 'delete', 'id': id.toString()},
    );
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);
      if (responseData['status'] == 'success') {
        _fetchFolders();
      }
    }
  }

  Future<XFile?> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    return await picker.pickImage(source: ImageSource.gallery);
  }

  void _showFolderDialog(BuildContext context, {bool isEditing = false, int? id}) {
    folderController.clear();
    selectedImage = null;

    if (isEditing && id != null) {
      // Pre-fill the folder name and clear selectedImage (you can improve to show current icon preview if desired)
      final folder = folders.firstWhere((f) => f["id"] == id, orElse: () => {});
      folderController.text = folder["name"] ?? "";
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? "Edit Folder" : "Add New Folder"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: folderController,
                    decoration: const InputDecoration(labelText: 'Folder Name'),
                  ),
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: () async {
                      XFile? newImage = await _pickImage();
                      if (newImage != null) {
                        setDialogState(() {
                          selectedImage = newImage;
                        });
                      }
                    },
                    child: Column(
                      children: [
                        selectedImage != null
                            ? kIsWeb
                                ? FutureBuilder(
                                    future: selectedImage!.readAsBytes(),
                                    builder: (context, snapshot) {
                                      if (snapshot.hasData) {
                                        return Image.memory(
                                          snapshot.data!,
                                          width: 60,
                                          height: 60,
                                          fit: BoxFit.cover,
                                        );
                                      }
                                      return const CircularProgressIndicator();
                                    },
                                  )
                                : Image.file(
                                    File(selectedImage!.path),
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                  )
                            : const Icon(Icons.folder, size: 40),
                        const SizedBox(height: 10),
                        const Text("Select Icon", style: TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                TextButton(
                  onPressed: () async {
                    if (folderController.text.isNotEmpty) {
                      if (isEditing) {
                        await _editFolder(id!, folderController.text, selectedImage);
                      } else {
                        await _addFolder(folderController.text, selectedImage);
                      }
                      Navigator.pop(context);
                      _fetchFolders();
                    }
                  },
                  child: Text(isEditing ? "Update" : "Add"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDeleteFolder(int id) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Confirm Delete"),
          content: const Text("Are you sure you want to delete this folder?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _deleteFolder(id);
              },
              child: const Text("Delete", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFolderIcon(String? iconUrl) {
    if (iconUrl != null && iconUrl.isNotEmpty) {
      return Image.network(
        iconUrl,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Icon(Icons.folder, size: 40),
      );
    } else {
      return const Icon(Icons.folder, size: 40);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Manage Folders")),
      body: ListView.builder(
        itemCount: folders.length,
        itemBuilder: (context, index) {
          return ListTile(
            leading: SizedBox(
              width: 40,
              height: 40,
              child: _buildFolderIcon(folders[index]["icon_url"] as String?),
            ),
            title: Text(folders[index]["name"]),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  onPressed: () {
                    int folderId = folders[index]["id"] as int;
                    _showFolderDialog(context, isEditing: true, id: folderId);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () {
                    int folderId = folders[index]["id"] as int;
                    _confirmDeleteFolder(folderId);
                  },
                ),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => FolderDetailPage(
                    folderId: folders[index]["id"],
                    folderName: folders[index]["name"],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showFolderDialog(context, isEditing: false),
        child: const Icon(Icons.add),
      ),
    );
  }
}