import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class OpenAIService {
  static final String? _apiKey = dotenv.env['OPENAI_API_KEY'];

  /// Envoi un message au modèle GPT-3.5
  static Future<String?> sendMessage(String prompt) async {
    final url = Uri.parse("https://api.openai.com/v1/chat/completions");

    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Bearer $_apiKey",
    };

    final body = jsonEncode({
      "model": "gpt-3.5-turbo", // modèle GPT-3.5
      "messages": [
        {"role": "system", "content": "You are a helpful chatbot."},
        {"role": "user", "content": prompt}
      ],
      "max_tokens": 300,
    });

    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['choices'][0]['message']['content'];
    } else {
      throw Exception("OpenAI API error (Chat): ${response.body}");
    }
  }

  /// Génère une image avec DALL·E
  static Future<String?> generateImage(String prompt) async {
    final url = Uri.parse("https://api.openai.com/v1/images/generations");

    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Bearer $_apiKey",
    };

    final body = jsonEncode({
      "model": "dall-e-3", // modèle DALL·E
      "prompt": prompt,
      "size": "1024x1024"
    });

    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'][0]['url']; // retourne l'URL de l’image générée
    } else {
      throw Exception("OpenAI API error (Image): ${response.body}");
    }
  }
}
