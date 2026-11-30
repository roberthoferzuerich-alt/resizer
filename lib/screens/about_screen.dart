import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Über die App'),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Card(
            elevation: 4,
            margin: const EdgeInsets.all(32),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                    child: Icon(Icons.image, size: 50),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Web Image Resizer',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Eine moderne Web-App zur schnellen und sicheren Bildverarbeitung.',
                    style: Theme.of(context).textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 16),
                  const ListTile(
                    leading: CircleAvatar(child: Icon(Icons.person)),
                    title: Text('Entwickler & Initiator'),
                    subtitle: Text('Robert Hofer\nrobert.hofer.zuerich@bluewin.ch'),
                    isThreeLine: true,
                  ),
                  const SizedBox(height: 16),
                  const ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                      child: Icon(Icons.smart_toy),
                    ),
                    title: Text('KI-Assistent'),
                    subtitle: Text(
                      'Antigravity (by Google Deepmind)\nMit Herz und Code entwickelt.',
                    ),
                    isThreeLine: true,
                  ),
                  const SizedBox(height: 48),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Zurück zur App'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
