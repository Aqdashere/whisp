import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:whisp/features/session/bloc/session_bloc.dart';
import 'package:whisp/shared/widgets/glass_container.dart';
import 'package:whisp/shared/widgets/gradient_button.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _taglineController;
  late TextEditingController _hintController;

  @override
  void initState() {
    super.initState();
    final state = context.read<SessionBloc>().state;
    if (state is SessionActive) {
      _nameController = TextEditingController(text: state.profile.name);
      _taglineController = TextEditingController(text: state.profile.tagline);
      _hintController = TextEditingController(text: state.profile.hint);
    } else {
      _nameController = TextEditingController();
      _taglineController = TextEditingController();
      _hintController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _taglineController.dispose();
    _hintController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    final state = context.read<SessionBloc>().state;
    if (state is SessionActive) {
      final newProfile = state.profile.copyWith(
        name: _nameController.text,
        tagline: _taglineController.text,
        hint: _hintController.text,
      );
      context.read<SessionBloc>().add(UpdateProfile(newProfile));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Your Profile'),
        backgroundColor: Colors.transparent,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A0E21), Color(0xFF1D1E33)],
          ),
        ),
        child: BlocBuilder<SessionBloc, SessionState>(
          builder: (context, state) {
            if (state is SessionActive) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 100, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).primaryColor,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Theme.of(
                                  context,
                                ).primaryColor.withValues(alpha: 0.5),
                                blurRadius: 20,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: const CircleAvatar(
                            radius: 60,
                            backgroundImage: AssetImage(
                              'assets/avatars/default.png',
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).primaryColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.edit,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    GlassContainer(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          TextField(
                            controller: _nameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Display Name',
                              prefixIcon: Icon(
                                Icons.person,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _taglineController,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Tagline',
                              prefixIcon: Icon(
                                Icons.short_text,
                                color: Colors.white70,
                              ),
                              hintText: 'e.g., Just passing by...',
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _hintController,
                            style: const TextStyle(color: Colors.white),
                            maxLength: 30,
                            decoration: InputDecoration(
                              labelText: 'Discovery Hint',
                              prefixIcon: const Icon(
                                Icons.lightbulb_outline,
                                color: Colors.white70,
                              ),
                              hintText: 'e.g., Red hoodie',
                              helperText:
                                  'Others will see this when you\'re nearby',
                              helperStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    GlassContainer(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: SwitchListTile(
                        title: const Text(
                          'Public Mode',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          'Visible to everyone nearby',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                        value: state.isPublic,
                        onChanged: (value) {
                          context.read<SessionBloc>().add(
                            TogglePublicMode(value),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 40),
                    GradientButton(
                      text: 'Save Changes',
                      onPressed: _saveProfile,
                      icon: Icons.save,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Session ID: ${state.userId}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.3),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }
            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }
}
