import 'package:ema_app/shared_manager_utility.dart';
import 'package:flutter/material.dart';

class LogoutWidget extends StatelessWidget {
  final String? customText;
  final IconData? customIcon;
  final bool showConfirmDialog;
  
  const LogoutWidget({
    super.key,
    this.customText,
    this.customIcon,
    this.showConfirmDialog = true,
  });
  
  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(customIcon ?? Icons.logout),
      tooltip: customText ?? 'Logout',
      onPressed: () => _handleLogout(context),
    );
  }
  
  void _handleLogout(BuildContext context) {
    if (showConfirmDialog) {
      _showLogoutDialog(context);
    } else {
      _performLogout(context);
    }
  }
  
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: const Text('Logout'),
              onPressed: () {
                Navigator.of(context).pop();
                _performLogout(context);
              },
            ),
          ],
        );
      },
    );
  }
  
  void _performLogout(BuildContext context) async {
    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return const Center(
          child: CircularProgressIndicator(),
        );
      },
    );
    
    try {
      await SessionManager.logout(context);
    } catch (e) {
      // Remove loading indicator
      Navigator.of(context).pop();
      
      // Show error message but continue with logout
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Logout completed (network error occurred)'),
        ),
      );
      
      // Force logout locally
      await SessionManager.clearSession();
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/login',
        (Route<dynamic> route) => false,
      );
    }
  }
}

// Alternative: TextButton version for menus
class LogoutTextButton extends StatelessWidget {
  final String? customText;
  final bool showConfirmDialog;
  
  const LogoutTextButton({
    super.key,
    this.customText,
    this.showConfirmDialog = true,
  });
  
  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      icon: const Icon(Icons.logout, color: Colors.red),
      label: Text(
        customText ?? 'Logout',
        style: const TextStyle(color: Colors.red),
      ),
      onPressed: () => _handleLogout(context),
    );
  }
  
  void _handleLogout(BuildContext context) {
    if (showConfirmDialog) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Logout'),
            content: const Text('Are you sure you want to logout?'),
            actions: [
              TextButton(
                child: const Text('Cancel'),
                onPressed: () => Navigator.of(context).pop(),
              ),
              TextButton(
                child: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.red),
                ),
                onPressed: () async {
                  Navigator.of(context).pop();
                  await SessionManager.logout(context);
                },
              ),
            ],
          );
        },
      );
    } else {
      SessionManager.logout(context);
    }
  }
}

// Example usage in AppBar
class AppBarWithLogout extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool automaticallyImplyLeading;
  
  const AppBarWithLogout({
    super.key,
    required this.title,
    this.automaticallyImplyLeading = true,
  });
  
  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title),
      backgroundColor: Colors.teal,
      automaticallyImplyLeading: automaticallyImplyLeading,
      actions: [
        const LogoutWidget(),
        const SizedBox(width: 8),
      ],
    );
  }
  
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

// Example usage in Drawer
class DrawerWithLogout extends StatelessWidget {
  final String userName;
  final String userEmail;
  final String? userImage;
  
  const DrawerWithLogout({
    super.key,
    required this.userName,
    required this.userEmail,
    this.userImage,
  });
  
  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          UserAccountsDrawerHeader(
            accountName: Text(userName),
            accountEmail: Text(userEmail),
            currentAccountPicture: CircleAvatar(
              backgroundImage: userImage != null && userImage!.isNotEmpty
                  ? NetworkImage(userImage!)
                  : null,
              child: userImage == null || userImage!.isEmpty
                  ? Text(userName.isNotEmpty ? userName[0].toUpperCase() : 'U')
                  : null,
            ),
            decoration: const BoxDecoration(
              color: Colors.teal,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home),
            title: const Text('Home'),
            onTap: () {
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('Settings'),
            onTap: () {
              Navigator.pop(context);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout', style: TextStyle(color: Colors.red)),
            onTap: () {
              Navigator.pop(context); // Close drawer first
              SessionManager.logout(context);
            },
          ),
        ],
      ),
    );
  }
}