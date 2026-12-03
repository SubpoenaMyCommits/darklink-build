import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../domain/contact.dart';
import 'contact_model.dart';
import 'radio_contacts.dart';

/// Receives an already-provisioned repository through its model.
class ContactScreen extends StatefulWidget {
  const ContactScreen({
    super.key,
    required this.model,
    this.onOpen,
    this.onRemove,
  });

  final ValueChanged<Contact>? onOpen;
  final ValueChanged<String>? onRemove;

  final ContactModel model;

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final _id = TextEditingController();
  final _name = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    widget.model.load();
  }

  @override
  void dispose() {
    _id.dispose();
    _name.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Contacts')),
    body: ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final model = widget.model;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS)
              const RadioContacts(),
            const Text('Contacts in this preview last for this session only.'),
            if (model.busy) const LinearProgressIndicator(),
            if (model.failed) const Text('Contact storage operation failed.'),
            if (!model.loaded)
              TextButton(
                onPressed: model.busy ? null : model.load,
                child: const Text('Load contacts'),
              ),
            if (model.loaded)
              Form(
                key: _form,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _id,
                      decoration: const InputDecoration(labelText: 'Local ID'),
                      validator: _required,
                      enabled: !model.busy,
                    ),
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Name'),
                      validator: _required,
                      enabled: !model.busy,
                    ),
                    ElevatedButton(
                      onPressed: model.busy
                          ? null
                          : () async {
                              if (!_form.currentState!.validate()) return;
                              await model.save(
                                Contact(id: _id.text, name: _name.text),
                              );
                              if (!mounted || model.failed) return;
                              _id.clear();
                              _name.clear();
                            },
                      child: const Text('Save contact'),
                    ),
                  ],
                ),
              ),
            for (final contact in model.contacts)
              ListTile(
                title: Text(contact.name),
                subtitle: Text(contact.id),
                onTap: model.busy
                    ? null
                    : () {
                        _id.text = contact.id;
                        _name.text = contact.name;
                      },
                leading: widget.onOpen == null
                    ? null
                    : IconButton(
                        tooltip: 'Open conversation with ${contact.name}',
                        onPressed: model.busy
                            ? null
                            : () => widget.onOpen!(contact),
                        icon: const Icon(Icons.chat_outlined),
                      ),
                trailing: IconButton(
                  tooltip: 'Remove contact',
                  onPressed: model.busy
                      ? null
                      : () async {
                          final onRemove = widget.onRemove;
                          await model.remove(contact.id);
                          if (!model.failed) onRemove?.call(contact.id);
                        },
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          ],
        );
      },
    ),
  );
}
