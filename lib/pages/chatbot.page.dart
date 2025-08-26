import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_view/photo_view.dart';


class ChatbotPage extends StatefulWidget {
  const ChatbotPage({super.key});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  var messages = [];
  bool isLoading = false;
  TextEditingController messageController = TextEditingController();
  ScrollController scrollController = ScrollController();
  XFile? selectedImage;
  final ImagePicker picker = ImagePicker();

  String get apiKey => dotenv.env['OPENAI_API_KEY'] ?? '';

  /// GPT-3.5 request (text)
  Future<String> sendMessageToGPT3_5(String prompt, [XFile? image]) async {
    const url = "https://api.openai.com/v1/chat/completions";

    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Bearer $apiKey",
    };

    final content = [
      {"type": "text", "text": prompt}
    ];

    if (image != null) {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      content.add({
        "type": "image",
        "image": base64Image
      });
    }

    final body = jsonEncode({
      "model": "gpt-3.5-turbo",
      "messages": [
        {
          "role": "system",
          "content": "You are a helpful assistant."
        },
        {
          "role": "user",
          "content": prompt
        }
      ],
      "max_tokens": 500,
    });

    final response = await http.post(Uri.parse(url), headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['choices'][0]['message']['content'];
    } else {
      throw Exception("Erreur GPT-3.5 : ${response.body}");
    }
  }

  /// DALL·E  request (image generation)
  Future<String> generateImageWithDalle(String prompt) async {
    const url = "https://api.openai.com/v1/images/generations";

    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Bearer $apiKey",
    };

    final body = jsonEncode({
      "model": "dall-e-3",
      "prompt": prompt,
      "size": "1024x1024"
    });

    final response = await http.post(Uri.parse(url), headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'][0]['url'];
    } else {
      throw Exception("Erreur DALL·E 3 : ${response.body}");
    }
  }

  /// scroll helper
  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// full image preview
  void showFullImage(String url, {bool isLocal = false}) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: Container(
          color: Colors.black,
          child: PhotoView(
            imageProvider: isLocal
                ? FileImage(File(url))
                : NetworkImage(url) as ImageProvider,
          ),
        ),
      ),
    );
  }

  /// send message (choose GPT-3.5 or DALL·E)
  void _sendMessage({bool isImageGen = false}) async {
    final text = messageController.text.trim();
    if (text.isEmpty && selectedImage == null) return;

    setState(() {
      messages.add({"role": "user", "content": text, "image": selectedImage?.path});
      isLoading = true;
    });

    try {
      if (isImageGen) {
        // DALL·E
        final imageUrl = await generateImageWithDalle(text);
        setState(() {
          messages.add({"role": "assistant", "imageUrl": imageUrl});
        });
      } else {
        // GPT-3.5 (texte)
        final response = await sendMessageToGPT3_5(text);
        setState(() {
          messages.add({"role": "assistant", "content": response});
        });
      }
    } catch (e) {
      setState(() {
        messages.add({"role": "assistant", "content": " $e"});
      });
    } finally {
      setState(() {
        isLoading = false;
        selectedImage = null;
      });
      scrollToBottom();
      messageController.clear();
    }
  }

  /// pick image for GPT-3.5 vision
  Future<void> _pickImage() async {
    final img = await picker.pickImage(source: ImageSource.gallery);
    if (img != null) {
      setState(() {
        selectedImage = img;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("ChatBot", style: TextStyle(color: Theme.of(context).indicatorColor)),
        backgroundColor: Theme.of(context).primaryColor,
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final msg = messages[index];
              final isUser = msg['role'] == 'user';

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment:
                isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
                children: [
                  if (!isUser)
                    const Padding(
                      padding: EdgeInsets.only(left: 8.0),
                      child: CircleAvatar(child: Text("🤖")),
                    ),
                  Flexible(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isUser ? Colors.lightGreen : Colors.grey[300],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (msg['image'] != null)
                            GestureDetector(
                              onTap: () => showFullImage(msg['image'], isLocal: true),
                              child: Image.file(File(msg['image']), height: 150),
                            ),
                          if (msg['imageUrl'] != null)
                            GestureDetector(
                              onTap: () => showFullImage(msg['imageUrl']),
                              child: Image.network(msg['imageUrl'], height: 150),
                            ),
                          if (msg['content'] != null)
                            Text(msg['content'], style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
                  if (isUser)
                    const Padding(
                      padding: EdgeInsets.only(right: 8.0),
                      child: CircleAvatar(child: Text("👤")),
                    ),
                ],
              );
            },
          ),
        ),
        if (selectedImage != null)
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Image.file(File(selectedImage!.path), height: 80),
          ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(children: [
            IconButton(icon: const Icon(Icons.image), onPressed: _pickImage),
            Expanded(
              child: TextFormField(
                controller: messageController,
                decoration: InputDecoration(
                  hintText: "Ask me anything...",
                  suffixIcon: const Icon(Icons.chat),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            isLoading
                ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.0),
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
                : Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () => _sendMessage(),
                ),
                IconButton(
                  icon: const Icon(Icons.brush),
                  onPressed: () => _sendMessage(isImageGen: true),
                ),
              ],
            ),
          ]),
        )
      ]),
    );
  }
}
