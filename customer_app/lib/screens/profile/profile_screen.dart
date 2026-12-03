import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/custom_button.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(AppConstants.prefNotificationsEnabled);
      if (mounted && enabled != null) {
        setState(() => _notificationsEnabled = enabled);
      }
    } catch (_) {}
  }

  Future<void> _toggleNotifications(bool value) async {
    setState(() => _notificationsEnabled = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.prefNotificationsEnabled, value);
    } catch (_) {}

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value
              ? 'Order updates & neighborhood alerts enabled.'
              : 'Push notifications muted.',
        ),
      ),
    );
  }

  void _showHelpCenterSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Help Center & Delivery Policy',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.delivery_dining_rounded,
                color: AppColors.primaryGreen,
              ),
              title: Text('Rider-Only Direct Call'),
              subtitle: Text(
                'Once dispatched, call your assigned neighborhood rider directly from Track Order.',
              ),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.verified_user_outlined,
                color: AppColors.accentOrange,
              ),
              title: Text('Direct In-App Orders'),
              subtitle: Text(
                'Orders are sent directly to shops inside LocalDukan for faster packing and transparent pricing.',
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Got It'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out?'),
        content: const Text(
          'You will need to verify your phone number via OTP next time you sign in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.roleSelection,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final location = context.watch<LocationProvider>();
    final orders = context.watch<OrderProvider>();
    final cart = context.watch<CartProvider>();
    final user = auth.user;

    final displayName =
        (user != null && user.name.isNotEmpty) ? user.name : 'Neighborhood Guest';
    final displayPhone =
        (user != null && user.phone.isNotEmpty) ? user.phone : '+92 300 1234567';
    final displayArea =
        (user != null && user.area.isNotEmpty) ? user.area : location.currentArea;
    final displayAddress = (user != null && user.address.isNotEmpty)
        ? user.address
        : location.currentAddress;
    final initials = user?.initials ?? 'LD';
    final savedAddresses = user?.savedAddresses ?? const <SavedAddress>[];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            tooltip: 'Edit Profile',
            onPressed: () => Navigator.pushNamed(context, AppRoutes.editProfile),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gradient Customer Card with Hero Avatar
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryGreen.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Hero(
                    tag: 'profile_avatar',
                    child: _ProfileAvatar(
                      avatarUrl: user?.avatarUrl,
                      initials: initials,
                      radius: 36,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          displayPhone,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  displayArea,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 320.ms).slideY(begin: 0.08, end: 0),

            const SizedBox(height: 14),

            // Quick Stats Strip
            Row(
              children: [
                _StatTile(
                  label: 'Orders',
                  value: '${orders.orders.length}',
                  icon: Icons.receipt_long_rounded,
                  tint: AppColors.primaryGreen,
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.orderHistory),
                ),
                const SizedBox(width: 10),
                _StatTile(
                  label: 'Addresses',
                  value: '${savedAddresses.isEmpty ? 1 : savedAddresses.length}',
                  icon: Icons.home_work_outlined,
                  tint: AppColors.accentOrange,
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.editProfile),
                ),
                const SizedBox(width: 10),
                _StatTile(
                  label: 'In Basket',
                  value: '${cart.totalItemCount}',
                  icon: Icons.shopping_bag_outlined,
                  tint: AppColors.info,
                  onTap: () => Navigator.pushNamed(context, AppRoutes.cart),
                ),
              ],
            ).animate().fadeIn(delay: 90.ms, duration: 300.ms),

            const SizedBox(height: 18),

            // Default Address Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primaryGreenSurface,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.place_rounded,
                              color: AppColors.primaryGreen,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Primary Delivery Address',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () => Navigator.pushNamed(
                          context,
                          AppRoutes.editProfile,
                        ),
                        child: const Text('Update'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    displayAddress,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                  ),
                  if (user != null && user.email.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      user.email,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            )
                .animate()
                .fadeIn(delay: 140.ms, duration: 300.ms)
                .slideY(begin: 0.06, end: 0),

            const SizedBox(height: 18),

            // Account & Preferences Section
            Text(
              'Account & Settings',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _ProfileMenuTile(
                    icon: Icons.history_rounded,
                    iconColor: AppColors.primaryGreen,
                    title: 'Order History & Tracking',
                    subtitle: '${orders.activeOrders.length} active order(s)',
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.orderHistory,
                    ),
                  ),
                  const Divider(height: 1, indent: 60),
                  _ProfileMenuTile(
                    icon: Icons.account_balance_wallet_outlined,
                    iconColor: AppColors.accentOrange,
                    title: 'Payment Methods',
                    subtitle: orders.selectedPaymentMethod.title,
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.payment),
                  ),
                  const Divider(height: 1, indent: 60),
                  _ProfileMenuTile(
                    icon: Icons.manage_accounts_outlined,
                    iconColor: AppColors.info,
                    title: 'Edit Personal Info',
                    subtitle: 'Name, email, photo & home address',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.editProfile),
                  ),
                  const Divider(height: 1, indent: 60),
                  SwitchListTile.adaptive(
                    value: _notificationsEnabled,
                    onChanged: _toggleNotifications,
                    activeTrackColor: AppColors.primaryGreen,
                    secondary: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.primaryGreenSurface,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.notifications_active_outlined,
                        color: AppColors.primaryGreen,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Order & Deal Alerts',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                      ),
                    ),
                    subtitle: const Text(
                      'Live rider updates & morning mandi offers',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 190.ms, duration: 300.ms),

            const SizedBox(height: 18),

            // Support Section
            Text(
              'Help & Support',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _ProfileMenuTile(
                    icon: Icons.help_outline_rounded,
                    iconColor: AppColors.primaryGreen,
                    title: 'Help Center & Delivery Policy',
                    subtitle: 'Rider calls, order updates & FAQs',
                    onTap: _showHelpCenterSheet,
                  ),
                  const Divider(height: 1, indent: 60),
                  _ProfileMenuTile(
                    icon: Icons.swap_horiz_rounded,
                    iconColor: AppColors.accentOrange,
                    title: 'Switch App Role',
                    subtitle: 'Switch between Customer, Vendor & Admin',
                    onTap: _confirmLogout,
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 240.ms, duration: 300.ms),

            const SizedBox(height: 24),

            CustomButton(
              label: 'Log Out',
              icon: Icons.logout_rounded,
              isOutlined: true,
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.error,
              onPressed: _confirmLogout,
            ).animate().fadeIn(delay: 280.ms, duration: 300.ms),

            const SizedBox(height: 18),
            Center(
              child: Text(
                '${AppConstants.appName} v1.0.0 • ${AppConstants.defaultCity}, Pakistan',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String initials;
  final double radius;

  const _ProfileAvatar({
    required this.avatarUrl,
    required this.initials,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    Widget inner;

    final path = avatarUrl?.trim() ?? '';
    final dataUri =
        path.startsWith('data:image') ? Uri.tryParse(path)?.data : null;

    if (path.isNotEmpty && path.startsWith('http')) {
      inner = CachedNetworkImage(
        imageUrl: path,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => _initialsAvatar(size),
      );
    } else if (dataUri != null) {
      inner = Image.memory(
        dataUri.contentAsBytes(),
        width: size,
        height: size,
        fit: BoxFit.cover,
      );
    } else {
      inner = _initialsAvatar(size);
    }

    return Container(
      width: size + 6,
      height: size + 6,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.28),
      ),
      child: ClipOval(child: inner),
    );
  }

  Widget _initialsAvatar(double size) {
    return Container(
      width: size,
      height: size,
      color: AppColors.primaryGreenSurface,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.primaryGreenDark,
          fontSize: radius * 0.65,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Icon(icon, color: tint, size: 22),
              const SizedBox(height: 6),
              Text(
                value,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ProfileMenuTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textMuted,
      ),
    );
  }
}
