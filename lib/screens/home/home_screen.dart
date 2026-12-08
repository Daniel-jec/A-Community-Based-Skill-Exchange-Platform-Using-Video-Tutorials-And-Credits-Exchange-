import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService authService = AuthService();
  final UserService userService = UserService();

  UserModel? currentUser;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadUser();
  }

  Future<void> loadUser() async {
    final user = await userService.getCurrentUser();

    if (!mounted) return;

    setState(() {
      currentUser = user;
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Skill Exchange"),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authService.logout();
            },
          ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : currentUser == null
              ? const Center(
                  child: Text("User not found"),
                )
              : Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "👋 Welcome ${currentUser!.name}",
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 30),

                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.email),
                          title: const Text("Email"),
                          subtitle: Text(currentUser!.email),
                        ),
                      ),

                      const SizedBox(height: 15),

                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.person),
                          title: const Text("Role"),
                          subtitle: Text(currentUser!.role),
                        ),
                      ),

                      const SizedBox(height: 15),

                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.stars),
                          title: const Text("Credits"),
                          subtitle: Text(
                            currentUser!.credits.toString(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}