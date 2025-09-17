import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:http_parser/http_parser.dart';

class FolderDetailPage extends StatefulWidget {
  final int folderId;
  final String folderName;

  const FolderDetailPage({super.key, required this.folderId, required this.folderName});

  @override
  _FolderDetailPageState createState() => _FolderDetailPageState();
}

class _FolderDetailPageState extends State<FolderDetailPage> {
  List<Map<String, dynamic>> files = [];
  List<Map<String, dynamic>> quizSets = [];
  bool isLoadingFiles = true;
  bool isLoadingQuizSets = true;
  File? selectedIcon; // Add state variable for selected icon

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        // Documents
        'pdf', 'doc', 'docx', 'txt', 'rtf', 'odt',
        // Audio
        'mp3', 'wav', 'aac', 'ogg', 'flac', 'm4a',
        // Video
        'mp4', 'mov', 'avi', 'mkv', 'wmv', 'flv',
        // Other common files
        'jpg', 'jpeg', 'png', 'gif', 'zip', 'rar', '7z',
        'xls', 'xlsx', 'ppt', 'pptx', 'csv', 'json', 'xml', 'html'
      ],
    );
    if (result != null) {
      TextEditingController nameController = TextEditingController(text: result.files.single.name);
      setState(() => selectedIcon = null); // Reset icon
      _showNameDialog(
        "Edit File Name",
        nameController,
        () async {
          await _addFileToServer(
            result.files.single.path,
            nameController.text,
            selectedIcon,
            kIsWeb ? result.files.single.bytes : null,
          );
        },
        onIconSelected: (File? icon) => setState(() => selectedIcon = icon),
      );
    }
  }

  void _addQuizSet() {
    TextEditingController nameController = TextEditingController();
    setState(() => selectedIcon = null); // Reset icon
    _showNameDialog(
      "Enter Quiz Set Name",
      nameController,
      () async {
        await _addQuizSetToServer(nameController.text, selectedIcon);
      },
      onIconSelected: (File? icon) => setState(() => selectedIcon = icon),
    );
  }

  Future<void> _pickIcon(Function(File?) onIconSelected) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.single.path != null) {
      onIconSelected(File(result.files.single.path!));
    }
  }

  Future<void> _addFileToServer(String? filePath, String fileName, File? icon, Uint8List? fileBytes) async {
    try {
      var uri = Uri.parse('https://theemaeducation.com/folder_details_page.php?action=add_file');
      var request = http.MultipartRequest('POST', uri)
        ..fields['folder_id'] = widget.folderId.toString()
        ..fields['name'] = fileName;

      if (widget.folderId <= 0) {
        throw Exception('Invalid folder_id: ${widget.folderId}');
      }

      if (kIsWeb && fileBytes != null) {
        String extension = fileName.split('.').last.toLowerCase();
        String mimeType = _getMimeType(extension);
        print('Web upload: fileName=$fileName, mimeType=$mimeType, bytesLength=${fileBytes.length}');
        request.files.add(http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName,
          contentType: MediaType.parse(mimeType),
        ));
      } else if (filePath != null && await File(filePath).exists()) {
        String extension = filePath.split('.').last.toLowerCase();
        String mimeType = _getMimeType(extension);
        print('Non-web upload: filePath=$filePath, fileName=$fileName, mimeType=$mimeType');
        request.files.add(await http.MultipartFile.fromPath(
          'file',
          filePath,
          filename: fileName,
          contentType: MediaType.parse(mimeType),
        ));
      } else {
        throw Exception('File path is null or file does not exist: $filePath');
      }

      if (icon != null && await icon.exists()) {
        print('Uploading icon: ${icon.path}');
        String mimeType = _getMimeType(icon.path.split('.').last.toLowerCase());
        request.files.add(await http.MultipartFile.fromPath(
          'icon',
          icon.path,
          contentType: MediaType.parse(mimeType),
        ));
      }

      print('Uploading file: $fileName, folder_id: ${widget.folderId}');
      var response = await request.send();
      var responseBody = await response.stream.bytesToString();
      print('Add file response: statusCode=${response.statusCode}, body=$responseBody');

      var decodedResponse;
      try {
        decodedResponse = jsonDecode(responseBody);
      } catch (e) {
        throw Exception('Failed to parse server response: $responseBody');
      }

      if (response.statusCode == 200 && decodedResponse['status'] == 'success') {
        await _fetchFiles();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File uploaded successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        throw Exception('Failed to upload file: ${decodedResponse['message'] ?? 'Unknown error'}');
      }
    } catch (e) {
      print('Error adding file: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error uploading file: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  String _getMimeType(String extension) {
    switch (extension.toLowerCase()) {
      // Audio
      case 'mp3':
        return 'audio/mpeg';
      case 'wav':
        return 'audio/wav';
      case 'aac':
        return 'audio/aac';
      case 'ogg':
        return 'audio/ogg';
      case 'flac':
        return 'audio/flac';
      case 'm4a':
        return 'audio/mp4';
      // Video
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'avi':
        return 'video/x-msvideo';
      case 'mkv':
        return 'video/x-matroska';
      case 'wmv':
        return 'video/x-ms-wmv';
      case 'flv':
        return 'video/x-flv';
      // Documents
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'txt':
        return 'text/plain';
      case 'rtf':
        return 'application/rtf';
      case 'odt':
        return 'application/vnd.oasis.opendocument.text';
      // Images
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      // Archives
      case 'zip':
        return 'application/zip';
      case 'rar':
        return 'application/x-rar-compressed';
      case '7z':
        return 'application/x-7z-compressed';
      // Spreadsheets
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      // Presentations
      case 'ppt':
        return 'application/vnd.ms-powerpoint';
      case 'pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      // Data
      case 'csv':
        return 'text/csv';
      case 'json':
        return 'application/json';
      case 'xml':
        return 'application/xml';
      case 'html':
        return 'text/html';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> _addQuizSetToServer(String quizSetName, File? icon) async {
    try {
      var uri = Uri.parse('https://theemaeducation.com/folder_details_page.php?action=add_quiz_set');
      var request = http.MultipartRequest('POST', uri)
        ..fields['folder_id'] = widget.folderId.toString()
        ..fields['name'] = quizSetName;

      if (icon != null && await icon.exists()) {
        String mimeType = _getMimeType(icon.path.split('.').last.toLowerCase());
        request.files.add(await http.MultipartFile.fromPath(
          'icon',
          icon.path,
          contentType: MediaType.parse(mimeType),
        ));
      }

      var response = await request.send();
      var responseBody = await response.stream.bytesToString();
      
      print('Add quiz set response: $responseBody');
      
      var decodedResponse = jsonDecode(responseBody);

      if (response.statusCode == 200 && decodedResponse['status'] == 'success') {
        await _fetchQuizSets();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Quiz set created successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to create quiz set: ${decodedResponse['message'] ?? 'Unknown error'}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print('Error adding quiz set: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error creating quiz set: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deleteFile(int fileId) async {
    try {
      var uri = Uri.parse('https://theemaeducation.com/folder_details_page.php?action=delete_file');
      var response = await http.post(uri, body: {'id': fileId.toString()});
      var decodedResponse = jsonDecode(response.body);

      if (response.statusCode == 200 && decodedResponse['status'] == 'success') {
        await _fetchFiles();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete file: ${decodedResponse['message'] ?? 'Unknown error'}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print('Error deleting file: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting file: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deleteQuizSet(int quizSetId) async {
    try {
      if (quizSetId <= 0) {
        throw Exception('Invalid quiz set ID: $quizSetId');
      }
      var uri = Uri.parse('https://theemaeducation.com/folder_details_page.php?action=delete_quiz_set');
      var response = await http.post(uri, body: {'id': quizSetId.toString()});
      print('Delete quiz set response status: ${response.statusCode}');
      print('Delete quiz set response body: "${response.body}"');

      if (response.body.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Error: Server returned empty response.'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      if (!response.body.trim().startsWith('{') && !response.body.trim().startsWith('[')) {
        throw FormatException('Response is not valid JSON: "${response.body}"');
      }

      var decodedResponse = jsonDecode(response.body);

      if (response.statusCode == 200 && decodedResponse['status'] == 'success') {
        await _fetchQuizSets();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete quiz set: ${decodedResponse['message'] ?? 'Unknown error'}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print('Error deleting quiz set: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting quiz set: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _editFileName(int fileId, String newFileName, {File? icon}) async {
    try {
      var uri = Uri.parse('https://theemaeducation.com/folder_details_page.php?action=edit_file');
      var request = http.MultipartRequest('POST', uri)
        ..fields['id'] = fileId.toString()
        ..fields['name'] = newFileName.trim();

      if (icon != null && await icon.exists()) {
        String mimeType = _getMimeType(icon.path.split('.').last.toLowerCase());
        request.files.add(await http.MultipartFile.fromPath(
          'icon',
          icon.path,
          contentType: MediaType.parse(mimeType),
        ));
      }

      var response = await request.send();
      var responseBody = await response.stream.bytesToString();
      var decodedResponse = jsonDecode(responseBody);

      if (response.statusCode == 200 && decodedResponse['status'] == 'success') {
        await _fetchFiles();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update file: ${decodedResponse['message'] ?? 'Unknown error'}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print('Error editing file: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating file: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _editQuizSetName(int quizSetId, String newName, {File? icon}) async {
    try {
      var uri = Uri.parse('https://theemaeducation.com/folder_details_page.php?action=edit_quiz_set');
      var request = http.MultipartRequest('POST', uri)
        ..fields['id'] = quizSetId.toString()
        ..fields['name'] = newName.trim();

      if (icon != null && await icon.exists()) {
        String mimeType = _getMimeType(icon.path.split('.').last.toLowerCase());
        request.files.add(await http.MultipartFile.fromPath(
          'icon',
          icon.path,
          contentType: MediaType.parse(mimeType),
        ));
      }

      var response = await request.send();
      var responseBody = await response.stream.bytesToString();
      var decodedResponse = jsonDecode(responseBody);

      if (response.statusCode == 200 && decodedResponse['status'] == 'success') {
        await _fetchQuizSets();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Quiz set updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update quiz set: ${decodedResponse['message'] ?? 'Unknown error'}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print('Error editing quiz set: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating quiz set: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _fetchFiles() async {
    setState(() {
      isLoadingFiles = true;
    });

    try {
      final url = Uri.parse(
          'https://theemaeducation.com/folder_details_page.php?action=get_files&folder_id=${widget.folderId}');
      print('Fetching files from: $url');
      var response = await http.get(url);
      
      print('Fetch files response status: ${response.statusCode}');
      print('Fetch files response body: "${response.body}"');

      if (response.body.isEmpty) {
        print('Fetch files response body is empty. Server might have returned no data or an error.');
        setState(() {
          files = [];
          isLoadingFiles = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No files found or server returned an empty response.'),
              backgroundColor: Colors.orangeAccent,
            ),
          );
        }
        return;
      }

      var decodedResponse;
      try {
        decodedResponse = jsonDecode(response.body);
      } catch (e) {
        print('Error decoding JSON for files: $e');
        print('Malformed JSON string for files: "${response.body}"');
        setState(() {
          files = [];
          isLoadingFiles = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error parsing file data: Invalid format from server. Body: "${response.body}"'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      if (response.statusCode == 200 && decodedResponse is Map && decodedResponse['status'] == 'success') {
        setState(() {
          files = List<Map<String, dynamic>>.from(decodedResponse['data'] ?? [])
              .map((file) => {...file, 'id': int.parse(file['id'].toString())})
              .toList();
          isLoadingFiles = false;
        });
      } else {
        setState(() {
          files = [];
          isLoadingFiles = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to fetch files: ${decodedResponse is Map ? decodedResponse['message'] : 'Unknown server error (status ${response.statusCode})'}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print('Error fetching files (network or other): $e');
      setState(() {
        files = [];
        isLoadingFiles = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching files: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _fetchQuizSets() async {
    setState(() {
      isLoadingQuizSets = true;
    });

    try {
      final url = Uri.parse(
          'https://theemaeducation.com/folder_details_page.php?action=get_quiz_sets&folder_id=${widget.folderId}');
      print('Fetching quiz sets from: $url');
      var response = await http.get(url);
      
      print('Fetch quiz sets response status: ${response.statusCode}');
      print('Fetch quiz sets response body: "${response.body}"');

      if (response.body.isEmpty) {
        print('Fetch quiz sets response body is empty. Server might have returned no data or an error.');
        setState(() {
          quizSets = [];
          isLoadingQuizSets = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No quiz sets found or server returned an empty response.'),
              backgroundColor: Colors.orangeAccent,
            ),
          );
        }
        return;
      }

      var decodedResponse;
      try {
        decodedResponse = jsonDecode(response.body);
      } catch (e) {
        print('Error decoding JSON for quiz sets: $e');
        print('Malformed JSON string for quiz sets: "${response.body}"');
        setState(() {
          quizSets = [];
          isLoadingQuizSets = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error parsing quiz set data: Invalid format from server. Body: "${response.body}"'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      if (response.statusCode == 200 && decodedResponse is Map && decodedResponse['status'] == 'success') {
        setState(() {
          quizSets = List<Map<String, dynamic>>.from(decodedResponse['data'] ?? [])
              .map((quizSet) => {...quizSet, 'id': int.parse(quizSet['id'].toString())})
              .toList();
          isLoadingQuizSets = false;
        });
      } else {
        setState(() {
          quizSets = [];
          isLoadingQuizSets = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to fetch quiz sets: ${decodedResponse is Map ? decodedResponse['message'] : 'Unknown server error (status ${response.statusCode})'}'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print('Error fetching quiz sets (network or other): $e');
      setState(() {
        quizSets = [];
        isLoadingQuizSets = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching quiz sets: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _showNameDialog(String title, TextEditingController controller, VoidCallback onSave,
      {Function(File?)? onIconSelected}) {
    File? tempIcon;
    showDialog(
      context: context,
      builder: (context) => AnimatedOpacity(
        opacity: 1.0,
        duration: const Duration(milliseconds: 300),
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: "Enter name",
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () async {
                    await _pickIcon((icon) => setDialogState(() => tempIcon = icon));
                    onIconSelected?.call(tempIcon);
                  },
                  child: Column(
                    children: [
                      tempIcon != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(tempIcon!, width: 60, height: 60, fit: BoxFit.cover))
                          : const Icon(Icons.image, size: 50, color: Colors.grey),
                      const SizedBox(height: 8),
                      const Text("Select Icon (Optional)", style: TextStyle(fontSize: 14, color: Colors.grey)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                onPressed: () {
                  if (controller.text.isNotEmpty) {
                    onIconSelected?.call(tempIcon);
                    onSave();
                    Navigator.pop(context);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text("Save"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemIcon(Map<String, dynamic> item, IconData defaultIcon) {
    if (item['icon_path'] != null && item['icon_path'].toString().isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          'https://theemaeducation.com/${item['icon_path']}',
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Icon(defaultIcon, size: 40, color: Colors.grey),
        ),
      );
    }
    return Icon(defaultIcon, size: 40, color: Colors.grey);
  }

  Future<void> _openFile(Map<String, dynamic> file) async {
    if (file['file_path'] == null || file['file_path'].isEmpty) {
      print("Error: file_path is invalid for file: ${file['name']}");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid file path for: ${file['name']}'), backgroundColor: Colors.red),
        );
      }
      return;
    }

    String relativePath = file['file_path'].toString().replaceFirst(RegExp(r'^\/+'), '');
    final String baseUrl = 'https://theemaeducation.com/';
    String encodedPath = Uri.encodeFull(relativePath);
    final String fileUrl = baseUrl + encodedPath;
    final Uri uri = Uri.parse(fileUrl);
    print("Attempting to open file: $uri");

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        print("Could not launch $uri");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not open file: ${file['name']}'), backgroundColor: Colors.redAccent),
          );
        }
      }
    } catch (e) {
      print("Error opening file: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening file: ${file['name']} - $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Widget _buildFilesList() {
    if (isLoadingFiles) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (files.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: Text("No files yet", style: TextStyle(color: Colors.grey, fontSize: 16)),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: files.length,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      itemBuilder: (context, index) {
        final file = files[index];
        return AnimatedOpacity(
          opacity: 1.0,
          duration: const Duration(milliseconds: 300),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.symmetric(vertical: 4.0),
            child: ListTile(
              leading: _buildItemIcon(file, Icons.insert_drive_file),
              title: Text(file['name'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w500)),
              onTap: () => _openFile(file),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blueAccent),
                    onPressed: () {
                      TextEditingController controller = TextEditingController(text: file['name'] ?? '');
                      setState(() => selectedIcon = null); // Reset icon
                      _showNameDialog(
                        "Edit File Name",
                        controller,
                        () async => await _editFileName(file['id'], controller.text, icon: selectedIcon),
                        onIconSelected: (File? icon) => setState(() => selectedIcon = icon),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.redAccent),
                    onPressed: () async {
                      bool? confirmDelete = await showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          title: const Text('Confirm Delete'),
                          content: const Text('Are you sure you want to delete this file?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('No', style: TextStyle(color: Colors.grey)),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.redAccent,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Text('Yes'),
                            ),
                          ],
                        ),
                      );
                      if (confirmDelete == true) await _deleteFile(file['id']);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuizSetsList() {
    if (isLoadingQuizSets) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (quizSets.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: Text("No quiz sets yet", style: TextStyle(color: Colors.grey, fontSize: 16)),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: quizSets.length,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      itemBuilder: (context, index) {
        final quizSet = quizSets[index];
        return AnimatedOpacity(
          opacity: 1.0,
          duration: const Duration(milliseconds: 300),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.symmetric(vertical: 4.0),
            child: ListTile(
              leading: _buildItemIcon(quizSet, Icons.quiz),
              title: Text(quizSet['name'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w500)),
              onTap: () {
                Navigator.pushNamed(
                  context,
                  '/quizSetDetail',
                  arguments: {'quizSetId': quizSet['id'], 'quizSetName': quizSet['name']},
                );
              },
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blueAccent),
                    onPressed: () {
                      TextEditingController controller = TextEditingController(text: quizSet['name'] ?? '');
                      setState(() => selectedIcon = null); // Reset icon
                      _showNameDialog(
                        "Edit Quiz Set Name",
                        controller,
                        () async => await _editQuizSetName(quizSet['id'], controller.text, icon: selectedIcon),
                        onIconSelected: (File? icon) => setState(() => selectedIcon = icon),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.redAccent),
                    onPressed: () async {
                      bool? confirmDelete = await showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          title: const Text('Confirm Delete'),
                          content: const Text('Are you sure you want to delete this quiz set?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('No', style: TextStyle(color: Colors.grey)),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.redAccent,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Text('Yes'),
                            ),
                          ],
                        ),
                      );
                      if (confirmDelete == true) await _deleteQuizSet(quizSet['id']);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _fetchFiles();
    _fetchQuizSets();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.folderName, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.blueAccent,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
            builder: (context) => Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.file_upload, color: Colors.blueAccent),
                    title: const Text("Add File", style: TextStyle(fontWeight: FontWeight.w500)),
                    onTap: () {
                      Navigator.pop(context);
                      _pickFile();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.quiz, color: Colors.blueAccent),
                    title: const Text("Add Quiz Set", style: TextStyle(fontWeight: FontWeight.w500)),
                    onTap: () {
                      Navigator.pop(context);
                      _addQuizSet();
                    },
                  ),
                ],
              ),
            ),
          );
        },
        backgroundColor: Colors.blueAccent,
        child: const Icon(Icons.add),
      ),
      body: Container(
        color: Colors.grey[100],
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text("Files", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              _buildFilesList(),
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text("Quiz Sets", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              _buildQuizSetsList(),
              const SizedBox(height: 80), // Space for FAB
            ],
          ),
        ),
      ),
    );
  }
}